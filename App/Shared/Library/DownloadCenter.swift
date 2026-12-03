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

    /// Lo que va bajando: el archivo y cuánto lleva (0 a 1).
    private(set) var progress: [URL: Double] = [:]
    /// Los que pediste aquí, para que «Bajando» se vea antes de que iCloud diga el primer número.
    private(set) var requested: Set<URL> = []
    /// Sube al quitar un libro de este aparato: iCloud no avisa y el botón debe pasar a la nube al momento.
    private(set) var revision = 0

    private let query = NSMetadataQuery()
    private var observers: [NSObjectProtocol] = []

    private init() {
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K == YES", NSMetadataUbiquitousItemIsDownloadingKey)
        query.valueListAttributes = [NSMetadataUbiquitousItemPercentDownloadedKey]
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
        case inCloud
        case downloading(Double)
        case here
    }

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
        guard CloudFiles.isInCloud(file) else { return .local }
        if let done = progress[Self.key(file)] { return .downloading(done) }
        if CloudFiles.isDownloaded(file) { return .here }
        return requested.contains(Self.key(file)) ? .downloading(0) : .inCloud
    }

    func download(_ file: URL) {
        requested.insert(Self.key(file))
        CloudFiles.keepOnDevice(file)
    }

    /// Para la bajada: lo bajado se suelta y el libro sigue en iCloud.
    func stop(_ file: URL) {
        requested.remove(Self.key(file))
        progress[Self.key(file)] = nil
        try? CloudFiles.removeFromDevice(file)
    }

    func removed() { revision += 1 }

    /// Lo que está bajando ahora, para la lista de Ajustes.
    var active: [(file: URL, done: Double)] {
        let files = Set(progress.keys).union(requested)
        return files.filter { !CloudFiles.isDownloaded($0) }
            .map { ($0, progress[$0] ?? 0) }
            .sorted { $0.file.lastPathComponent < $1.file.lastPathComponent }
    }

    /// La misma ruta para el mismo archivo: iCloud a veces la da con «/private» delante y la app sin él,
    /// y así el anillo se quedaba en cero aunque bajara.
    private static func key(_ file: URL) -> URL { file.resolvingSymlinksInPath().standardizedFileURL }

    private func read() {
        query.disableUpdates()
        defer { query.enableUpdates() }
        var now: [URL: Double] = [:]
        for case let item as NSMetadataItem in query.results {
            guard let url = item.value(forAttribute: NSMetadataItemURLKey) as? URL else { continue }
            let percent = (item.value(forAttribute: NSMetadataUbiquitousItemPercentDownloadedKey) as? Double) ?? 0
            now[Self.key(url)] = percent / 100
        }
        progress = now
        // Lo que ya llegó deja de contarse como pedido.
        requested = requested.filter { !CloudFiles.isDownloaded($0) }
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

    var body: some View {
        switch center.state(of: file) {
        case .local:
            EmptyView()
        case .inCloud:
            RoundIconButton(systemImage: "icloud.and.arrow.down", label: downloadLabel) { start() }
                .question("Este libro pesa \(heavyAsk.map(CloudFiles.sizeText) ?? "")", item: $heavyAsk) { _ in
                    Button("Bajarlo ahora") { center.download(file) }
                    Button("Ahora no", role: .cancel) {}
                } message: { _ in
                    Text("Estás con datos móviles. Si prefieres, bájalo cuando tengas Wi-Fi.")
                }
        case .downloading(let done):
            Button { center.stop(file) } label: {
                ZStack {
                    Circle().stroke(Theme.track, lineWidth: Theme.Size.quoteRule)
                    Circle().trim(from: 0, to: max(done, Theme.Size.ringMinimum))
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: Theme.Size.quoteRule, lineCap: .round))
                        .rotationEffect(Theme.Size.ringStart)
                        .animation(Theme.Motion.standard, value: done)
                    Image(systemName: "stop.fill").font(.footnote).foregroundStyle(Theme.accent)
                }
                .frame(width: Theme.Size.playRing, height: Theme.Size.playRing)
                .sizeTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bajando, \(done.percentNumber) por ciento. Toca para parar")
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
            .buttonStyle(.plain)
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

/// DS1 · Cuánto lleva lo que baja, en palabras: «62 % · 231 de 372 MB».
struct DownloadStatusText: View {
    let file: URL
    @State private var center = DownloadCenter.shared

    var body: some View {
        if case .downloading(let done) = center.state(of: file) {
            let total = CloudFiles.size(of: file) ?? 0
            DotLine(parts: [done.percentText, "\(CloudFiles.sizeText(Int64(Double(total) * done))) de \(CloudFiles.sizeText(total))"])
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryInk)
        }
    }
}
