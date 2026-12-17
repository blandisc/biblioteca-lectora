import Foundation
import LectoraCore
import Observation
import SwiftUI

/// DS1 · Lo que está bajando de iCloud y cuánto lleva, para el botón de la ficha, la nube de la
/// portada y Ajustes › Espacio (EX6). Pedir la bajada a iCloud la deja corriendo aunque cierres la
/// ficha o la app; aquí solo se mira cómo va.
@MainActor @Observable
final class DownloadCenter {
    static let shared = DownloadCenter()

    /// Cuánto lleva un libro (0 a 1). Uno por libro: cada avance redibuja solo su portada y su botón,
    /// no la Biblioteca entera (se trababa al bajar, 3 dic 2026).
    @MainActor @Observable
    final class Progress {
        var done: Double
        init(_ done: Double) { self.done = done }
    }

    /// Lo que va bajando. La lista cambia solo cuando un libro empieza o termina.
    private(set) var progress: [URL: Progress] = [:]
    /// Los que pediste aquí, para que «Bajando» se vea antes de que iCloud diga el primer número.
    private(set) var requested: Set<URL> = []
    /// Sube al quitar un libro de este aparato: iCloud no avisa y el botón debe pasar a la nube al momento.
    private(set) var revision = 0

    private(set) var failures = Set<URL>()
    @ObservationIgnored private var watchers: [URL: Task<Void, Never>] = [:]

    static func fraction(_ percent: Double?) -> Double {
        guard let percent, percent.isFinite else { return 0 }
        return max(0, min(1, percent / 100))
    }

    private let query = NSMetadataQuery()
    private var observers: [NSObjectProtocol] = []

    private init() {
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K == YES", NSMetadataUbiquitousItemIsDownloadingKey)
        query.valueListAttributes = [NSMetadataUbiquitousItemPercentDownloadedKey]
        // iCloud avisa muchas veces por segundo: con agruparlo basta para que el anillo avance suave.
        query.notificationBatchingInterval = Self.batching
        let center = NotificationCenter.default
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            observers.append(center.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.read() }
            })
        }
        query.start()
    }

    enum State: Equatable {
        /// No vive en iCloud: no hay nada que bajar ni quitar.
        case local
        case failed
        case inCloud
        case downloading(Double)
        case here
    }

    /// Para la portada: solo lo que lleva si está bajando, sin preguntar nada al disco al dibujar.
    func downloading(_ file: URL) -> Double? {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "screenshot.download") == "downloading" { return 0.62 }
        #endif
        let key = Self.key(file)
        if let entry = progress[key] { return entry.done }
        return requested.contains(key) ? 0 : nil
    }

    /// « · 42 %» mientras baja, en cuanto iCloud da el primer número; nada antes.
    static func percentSuffix(_ file: URL?) -> String {
        guard let file, let done = shared.downloading(file), done > 0 else { return "" }
        return " · \(done.formatted(.percent.precision(.fractionLength(0))))"
    }

    /// « · 3,1 MB de 12 MB» mientras baja (lo que ya llegó, según iCloud); « · 12 MB» antes del primer
    /// número. La pantalla de «Bajando…» nunca se queda sin avance (14 dic 2026).
    static func arrivedText(_ file: URL?, size: Int64) -> String {
        guard let file, let done = shared.downloading(file), done > 0 else { return " · \(CloudFiles.sizeText(size))" }
        let arrived = Int64((Double(size) * min(done, 1)).rounded())
        return " · \(CloudFiles.sizeText(arrived)) de \(CloudFiles.sizeText(size))"
    }

    static let batching: TimeInterval = 0.25
    static let changed = Notification.Name("Gabinete.descargas")

    func state(of file: URL) -> State {
        #if DEBUG
        // Capturas: `-screenshot.download cloud|downloading|here` pone el botón en ese estado.
        switch UserDefaults.standard.string(forKey: "screenshot.download") {
        case "cloud": return .inCloud
        case "downloading": return .downloading(0.62)
        case "here": return .here
        default: break
        }
        #endif
        _ = revision
        if let entry = progress[Self.key(file)] { return .downloading(entry.done) }
        let status = CloudFiles.status(file)
        guard status.inCloud else { return .local }
        if status.downloaded { return .here }
        if failures.contains(Self.key(file)) { return .failed }
        return requested.contains(Self.key(file)) ? .downloading(0) : .inCloud
    }

    /// Si la ficha aparece antes que los metadatos del libro, actualizar solo
    /// este estado sin esperar a que se termine de recorrer toda la biblioteca.
    func waitForMetadata(_ file: URL) async {
        for _ in 0..<CloudFiles.waitAttempts {
            do { try await Task.sleep(for: CloudFiles.poll) }
            catch { return }
            let available = await OffMain.run(priority: .userInitiated) { CloudFiles.isInCloud(file) }
            guard !Task.isCancelled else { return }
            if available {
                revision += 1
                return
            }
        }
    }

    func download(_ file: URL) {
        let key = Self.key(file)
        failures.remove(key)
        requested.insert(key)
        watchers[key]?.cancel()
        watchers[key] = Task {
            let started = await OffMain.run(priority: .userInitiated) {
                do {
                    try FileManager.default.startDownloadingUbiquitousItem(at: file)
                    return true
                } catch { return false }
            }
            guard !Task.isCancelled else { return }
            var finished = false
            while started && requested.contains(key) {
                do { try await Task.sleep(for: CloudFiles.poll) } catch { return }
                let result = await OffMain.run(priority: .utility) {
                    let status = CloudFiles.status(file)
                    let error = CloudFiles.freshValues(file, keys: [.ubiquitousItemDownloadingErrorKey])?.ubiquitousItemDownloadingError
                    return (status.downloaded && FileManager.default.fileExists(atPath: file.path), error != nil)
                }
                guard !Task.isCancelled else { return }
                finished = result.0
                if finished || result.1 { break }
            }
            watchers[key] = nil
            guard requested.remove(key) != nil else { return }
            progress[key] = nil
            if !finished { failures.insert(key) }
            revision += 1
            NotificationCenter.default.post(name: Self.changed, object: nil)
        }
    }

    /// Para la bajada: lo bajado se suelta y el libro sigue en iCloud.
    func stop(_ file: URL) {
        watchers.removeValue(forKey: Self.key(file))?.cancel()
        requested.remove(Self.key(file))
        progress[Self.key(file)] = nil
        try? CloudFiles.removeFromDevice(file)
    }

    func removed() {
        revision += 1
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }

    /// Lo que está bajando ahora, para la lista de Ajustes.
    var active: [(file: URL, done: Double)] {
        let files = Set(progress.keys).union(requested)
        return files.filter { !CloudFiles.isDownloaded($0) }
            .map { ($0, progress[$0]?.done ?? 0) }
            .sorted { $0.file.lastPathComponent < $1.file.lastPathComponent }
    }

    /// La misma ruta para el mismo archivo: iCloud a veces la da con «/private» delante y la app sin él,
    /// y así el anillo se quedaba en cero aunque bajara.
    /// Portadas, fichas y registros también bajan, pero no tienen botón: no despiertan a nadie.
    private static func isBook(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        return !(name == "cover.jpg" || name == "metadata.opf" || ["json", "jsonl", "md"].contains(url.pathExtension))
    }

    private static func key(_ file: URL) -> URL { file.resolvingSymlinksInPath().standardizedFileURL }

    private func read() {
        query.disableUpdates()
        defer { query.enableUpdates() }
        var now: [URL: Double] = [:]
        for case let item as NSMetadataItem in query.results {
            guard let url = item.value(forAttribute: NSMetadataItemURLKey) as? URL, Self.isBook(url) else { continue }
            let percent = (item.value(forAttribute: NSMetadataUbiquitousItemPercentDownloadedKey) as? Double)
            now[Self.key(url)] = Self.fraction(percent)
        }
        // Cambia la lista solo si un libro empezó o terminó; si no, solo avanza el de cada uno.
        if Set(now.keys) != Set(progress.keys) {
            progress = now.mapValues { done in Progress(done) }
            // Un libro empezó o terminó: la Biblioteca vuelve a mirar cuáles están aquí (filtros, nubes).
            NotificationCenter.default.post(name: Self.changed, object: nil)
        } else {
            for (url, done) in now where progress[url]?.done != done { progress[url]?.done = done }
        }
        // Lo que ya llegó deja de contarse como pedido.
        let arrived = requested.filter { now[$0] == nil && CloudFiles.isDownloaded($0) }
        if !arrived.isEmpty { requested.subtract(arrived) }
    }
}

/// DS1 · El botón redondo junto a «Empezar a leer»: dice dónde está el libro y lo baja o lo quita.
/// En iCloud: nube con flecha, y un toque lo baja (más de 50 MB con datos móviles pregunta antes).
/// Bajando: anillo con lo que lleva, y un toque lo para. Aquí: palomita, y su menú lo quita de este
/// aparato. Bajas, te sales y sigue bajando: iCloud lo termina aunque cierres la ficha o la app.
struct DownloadButton: View {
    let file: URL
    @State private var center = DownloadCenter.shared
    @State private var heavyAsk: Int64?
    @EnvironmentObject private var model: AppModel
    private var here: String { DeviceKind.current.thisOne }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let state = center.state(of: file)
        content(state)
            .animation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion), value: Phase(state))
            // Al tocar, un golpecito; al llegar, el de «listo».
            .sensoryFeedback(trigger: Phase(state)) { old, new in
                switch (old, new) {
                case (.downloading, .here): .success
                case (_, .downloading): .impact(weight: .light)
                default: nil
                }
            }
    }

    /// El estado sin el número: cambia de botón solo al empezar, terminar o quitar.
    private enum Phase: Equatable {
        case local, inCloud, downloading, here
        init(_ state: DownloadCenter.State) {
            switch state {
            case .local: self = .local
            case .inCloud, .failed: self = .inCloud
            case .downloading: self = .downloading
            case .here: self = .here
            }
        }
    }

    @ViewBuilder
    private func content(_ state: DownloadCenter.State) -> some View {
        switch state {
        case .local:
            if CabinetLocation.isAppCloud(file) {
                // Reserva el lugar desde el primer dibujo sin habilitar una acción no confirmada.
                Image(systemName: "ellipsis").foregroundStyle(Theme.secondaryInk)
                    .frame(width: Theme.Size.control, height: Theme.Size.control)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .task(id: file) { await center.waitForMetadata(file) }
            }
        case .inCloud, .failed:
            RoundIconButton(systemImage: state == .failed ? "arrow.clockwise" : "icloud.and.arrow.down", label: state == .failed ? "Reintentar descarga" : downloadLabel) { start() }
                .transition(.scale.combined(with: .opacity))
                .question("Este libro pesa \(heavyAsk.map(CloudFiles.sizeText) ?? "")", item: $heavyAsk) { _ in
                    Button("Bajarlo ahora") { center.download(file) }
                    Button("Ahora no", role: .cancel) {}
                } message: { _ in
                    Text("Estás con datos móviles. Si prefieres, bájalo cuando tengas Wi-Fi.")
                }
        case .downloading(let done):
            Button { center.stop(file) } label: {
                DownloadRing(done: done, lineWidth: Theme.Size.quoteRule)
                    .overlay { Image(systemName: "stop.fill").font(.footnote).foregroundStyle(Theme.accent) }
                    .frame(width: Theme.Size.playRing, height: Theme.Size.playRing)
                    .frame(width: Theme.Size.control, height: Theme.Size.control)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(done > 0 ? "Bajando, \(done.percentNumber) por ciento. Toca para parar" : "Esperando a iCloud. Toca para parar")
        case .here:
            Menu {
                Button(role: .destructive) { remove() } label: {
                    Label("Quitar de \(here)", systemImage: "icloud.and.arrow.up")
                }
            } label: {
                Image(systemName: "checkmark.icloud")
                    .font(.icon)
                    .foregroundStyle(Theme.accent)
                    .frame(width: Theme.Size.control, height: Theme.Size.control)
                    .background(Theme.field, in: Circle())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .frame(width: Theme.Size.control, height: Theme.Size.control)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel("En \(here). Opciones")
        }
    }

    private var downloadLabel: String {
        "Bajar a \(here)" + (CloudFiles.size(of: file).map { ", pesa \(CloudFiles.sizeText($0))" } ?? "")
    }

    private func start() {
        let size = CloudFiles.size(of: file) ?? 0
        Task {
            if size > CloudFiles.heavy, await CellularGate.isExpensive() { heavyAsk = size } else { center.download(file) }
        }
    }

    private func remove() {
        do {
            try CloudFiles.removeFromDevice(file)
            center.removed()
            model.library.objectWillChange.send()
        } catch {
            model.library.explain("No pude quitarlo de \(here)", error.localizedDescription)
        }
    }
}

/// Solo se rellena con la fracción comunicada por iCloud.
struct DownloadRing: View {
    let done: Double
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            if done > 0 {
                Circle().stroke(Theme.track, lineWidth: lineWidth)
                Circle().trim(from: 0, to: min(done, 1))
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(Theme.Size.ringStart)
            } else {
                Circle().stroke(Theme.secondaryInk, style: StrokeStyle(lineWidth: lineWidth, dash: [lineWidth, lineWidth]))
            }
        }
    }
}
