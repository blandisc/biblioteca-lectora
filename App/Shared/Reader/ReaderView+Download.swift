import LectoraCore
import SwiftUI

/// Bajar el libro de iCloud antes de abrirlo (P3, 7 dic 2026: antes eran seis `@State` sueltos en
/// `ReaderView`): cuánto pesa mientras baja, la pregunta de datos móviles (AL1) y la espera al Wi-Fi
/// con «Bajarlo ahora». Al cerrar el lector, `cancel()` suelta todo lo que esperaba (P1).
@MainActor @Observable
final class BookDownload {
    /// Lo que pesa el libro mientras baja de iCloud (nil si ya está aquí).
    private(set) var size: Int64?
    /// El archivo que baja, para leer en `DownloadCenter` cuánto lleva.
    private(set) var file: URL?
    /// AL1: libro pesado con datos móviles; la respuesta sigue la bajada.
    var heavyAsk: Int64?
    @ObservationIgnored private var heavyAnswer: CheckedContinuation<Bool, Never>?
    /// La espera al Wi-Fi: «Bajarlo ahora» la corta.
    @ObservationIgnored private var wifiWait: Task<Void, Never>?
    private(set) var waitingWiFi = false

    /// «Bajando el libro de iCloud · 12 MB · 42 %»: el porcentaje en cuanto iCloud lo dice.
    func text(_ size: Int64) -> String {
        let percent = file.map(DownloadCenter.percentSuffix) ?? ""
        return "Bajando el libro de iCloud · \(CloudFiles.sizeText(size))\(percent)…"
    }

    /// Antes de bajar: si no está en el aparato, cuánto pesa; si pesa mucho y hay datos móviles,
    /// pregunta y, si eliges esperar, espera al Wi-Fi. Devuelve `false` si se canceló.
    func prepare(_ file: URL) async -> Bool {
        if !CloudFiles.isDownloaded(file) {
            size = CloudFiles.size(of: file)
            self.file = file
        }
        if let size, size > CloudFiles.heavy, await CellularGate.isExpensive() {
            let now = await withCheckedContinuation { answer in
                heavyAnswer = answer
                heavyAsk = size
            }
            guard !Task.isCancelled else { return false }
            if !now {
                waitingWiFi = true
                let wait = Task { await CellularGate.waitForWiFi() }
                wifiWait = wait
                await wait.value
                wifiWait = nil
                waitingWiFi = false
            }
        }
        return !Task.isCancelled
    }

    /// Ya abrió (o no): nada que enseñar.
    func finish() {
        size = nil
        waitingWiFi = false
    }

    /// «Bajarlo ahora» mientras espera al Wi-Fi.
    func downloadNow() { wifiWait?.cancel() }

    /// La respuesta a «Este libro pesa…»; cerrar la pregunta sin elegir es esperar.
    func answerHeavy(_ now: Bool) {
        heavyAsk = nil
        heavyAnswer?.resume(returning: now)
        heavyAnswer = nil
    }

    /// Se cerró el lector: nadie va a contestar ni a esperar (P1).
    func cancel() {
        wifiWait?.cancel()
        answerHeavy(false)
    }
}
