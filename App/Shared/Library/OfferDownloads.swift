import Foundation
import LectoraCore
import Network
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Las descargas de «Buscar libros». Viven aquí y no en la hoja: cerrar la búsqueda no las corta, se pueden cancelar,
/// y el aparato las deja terminar un rato aunque salgas de la app. Cada libro pasa por los mismos pasos: se prepara
/// (qué archivo es y cuánto pesa), se pregunta si pesa mucho o si estás con datos, se baja y entra al Gabinete por la
/// misma puerta de siempre.
@MainActor
final class OfferDownloads: ObservableObject {
    static let shared = OfferDownloads()

    /// Dónde va cada libro. Cambia con cada punto porcentual: solo la hoja de búsqueda y el detalle lo leen.
    @Published private(set) var states: [String: OfferState] = [:]
    /// Los que ya entraron, con su libro en el Gabinete (para ofrecer «Abrir»).
    @Published private(set) var bookIDs: [String: UUID] = [:]
    /// La pregunta que espera respuesta (pesa mucho, o estás con datos móviles).
    @Published var confirmation: Confirmation?
    /// Un libro de una fuente con cuenta que pidió entrar a la cuenta: la hoja abre la pantalla de la cuenta.
    @Published var needsAccount: BookOffer?
    /// Lo último que falló, para decirlo si la hoja está abierta.
    @Published var failure: String?
    /// Cuántas descargas hay en curso. Cambia poco: el resto de la app lo lee para decir «Bajando…» sin repintarse.
    @Published private(set) var active = 0

    struct Confirmation: Identifiable {
        let offer: BookOffer
        let library: LibraryStore
        let size: Int64?
        let onData: Bool
        var id: String { offer.id }

        var title: String { "«\(offer.title.isolated)»" }
        var message: String {
            let weight = size.map { Int64($0).formatted(.byteCount(style: .file)) }
            switch (weight, onData) {
            case let (weight?, true): return "Pesa \(weight) y estás con datos móviles. ¿Lo bajo ahora?"
            case let (weight?, false): return "Pesa \(weight) y tarda en bajar. ¿Lo bajo ahora?"
            case (nil, _): return "Estás con datos móviles. ¿Lo bajo ahora?"
            }
        }
    }

    /// Desde aquí un libro pesa «mucho» y se pregunta antes; con datos móviles, desde la mitad.
    static let bigBytes: Int64 = 50_000_000
    static let bigOnDataBytes: Int64 = 20_000_000

    private var tasks: [String: Task<Void, Never>] = [:]
    private let fetcher = BookFetcher.shared
    private let network = NetworkCost()

    var summaryLine: String? {
        active == 0 ? nil : "Bajando \(active.counted("libro", "libros"))…"
    }

    func state(of offer: BookOffer) -> OfferState? { states[offer.id] }
    func isBusy(_ offer: BookOffer) -> Bool { tasks[offer.id] != nil }

    // MARK: Empezar y cancelar

    /// Lo que pasa al tocar «Agregar» o «Bajar». `confirmed`: ya se preguntó y se dijo que sí.
    func start(_ offer: BookOffer, into library: LibraryStore, confirmed: Bool = false) {
        guard tasks[offer.id] == nil else { return }
        states[offer.id] = .preparing
        active += 1
        let background = BackgroundGrace()
        tasks[offer.id] = Task { [weak self] in
            await self?.run(offer, into: library, confirmed: confirmed)
            background.end()
        }
    }

    /// El usuario no lo quiere: se corta la descarga, se borra lo bajado y vuelve a «Agregar».
    func cancel(_ offer: BookOffer) {
        tasks[offer.id]?.cancel()
        fetcher.forget(offer)
    }

    /// Quita lo que se recuerda de un libro (al tocar de nuevo «Intentar de nuevo» arranca limpio).
    func reset(_ offer: BookOffer) {
        if tasks[offer.id] == nil { states[offer.id] = nil }
    }

    func answer(_ confirmation: Confirmation, proceed: Bool) {
        self.confirmation = nil
        if proceed { start(confirmation.offer, into: confirmation.library, confirmed: true) }
        else { states[confirmation.offer.id] = nil }
    }

    private func run(_ offer: BookOffer, into library: LibraryStore, confirmed: Bool) async {
        let id = offer.id
        defer {
            tasks[id] = nil
            active = max(active - 1, 0)
        }
        var file: URL?
        do {
            let ready = try await fetcher.prepare(offer)
            if !confirmed, let onData = costQuestion(for: ready) {
                states[id] = .asking
                confirmation = Confirmation(offer: ready, library: library, size: ready.sizeBytes, onData: onData)
                return
            }
            states[id] = .fetching(nil)
            file = try await fetcher.fetch(ready) { [weak self] done in
                // Un cancelar que llegó tarde no resucita la barra.
                if case .fetching = self?.states[id] { self?.states[id] = .fetching(done) }
            }
            try Task.checkCancellation()
            states[id] = .importing
            let results = await library.importFiles([file!], offers: [file!: ready])
            switch results.first {
            case .success(.added(let book)): states[id] = .added; bookIDs[id] = book.id
            case .success(.duplicate(let book)): states[id] = .had; bookIDs[id] = book.id
            case .failure(let error): throw error
            case nil: states[id] = nil
            }
        } catch is CancellationError {
            states[id] = nil
        } catch AcquireError.diagnosed(let diagnosis) where diagnosis.needsSignIn {
            states[id] = nil
            needsAccount = offer
        } catch {
            states[id] = .failed(error.localizedDescription)
            failure = "«\(offer.title.isolated)»: \(error.localizedDescription)"
        }
        if let file { fetcher.clean(file) }
    }

    /// ¿Hay que preguntar antes? Por peso (decenas de MB) o por datos móviles con un archivo de tamaño.
    private func costQuestion(for offer: BookOffer) -> Bool? {
        let onData = network.isCostly
        guard let size = offer.sizeBytes else { return nil }
        if size >= Self.bigBytes { return onData }
        if onData, size >= Self.bigOnDataBytes { return true }
        return nil
    }
}

/// ¿La red cuesta? Datos móviles, un punto de acceso compartido o el modo de pocos datos.
final class NetworkCost: @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let lock = NSLock()
    private var costly = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            lock.lock()
            costly = path.isExpensive || path.isConstrained
            lock.unlock()
        }
        monitor.start(queue: DispatchQueue(label: "gabinete.red"))
    }

    var isCostly: Bool {
        lock.lock()
        defer { lock.unlock() }
        return costly
    }
}

/// Pide al aparato unos minutos más si sales de la app a media descarga. Sin esto, la descarga moría al salir.
@MainActor
private final class BackgroundGrace {
    #if os(iOS)
    private var token = UIBackgroundTaskIdentifier.invalid

    init() {
        token = UIApplication.shared.beginBackgroundTask(withName: "Gabinete: bajar un libro") { [weak self] in self?.end() }
    }

    func end() {
        guard token != .invalid else { return }
        UIApplication.shared.endBackgroundTask(token)
        token = .invalid
    }
    #else
    func end() {}
    #endif
}
