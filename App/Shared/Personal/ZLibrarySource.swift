#if GABINETE_PERSONAL
import LectoraCore
import SwiftUI

/// Z-Library como fuente de la edición personal: lo que `Edition` le pide a una fuente con cuenta.
@MainActor
struct ZLibrarySource: PersonalSource {
    var source: BookOffer.Source { .zlibrary }
    var searcher: any BookSearching { ZLibraryAccount.client() }
    var isConnected: Bool { ZLibraryAccount.isConnected }

    func fileSource(for offer: BookOffer) async throws -> RemoteFile {
        guard ZLibraryAccount.isConnected else {
            throw AcquireError.diagnosed(ZLibraryDiagnosis.make(.needsAccount, attempts: [], hasSession: false))
        }
        let client = ZLibraryAccount.client()
        // Antes de gastar nada: si el cupo de hoy ya se acabó, se dice con las cifras y no se pide el archivo.
        if let quota = await client.quota(), quota.left == 0 {
            throw AcquireError.diagnosed(ZLibraryDiagnosis.make(.quotaSpent, attempts: [], hasSession: true, quota: quota))
        }
        let link = try await client.fileLink(for: offer)
        return RemoteFile(url: link, headers: await client.downloadHeaders(for: link))
    }

    func check() async -> Diagnosis { await ZLibraryAccount.client().check() }

    func history() -> [SourceEvent] {
        ZLibraryMemoryStore.shared.snapshot.events.map { SourceEvent(date: $0.date, ok: $0.ok, text: $0.text) }
    }

    func quotaLine() async -> String? {
        guard let quota = await ZLibraryAccount.client().quota() else { return nil }
        return quota.left == 0 ? "Llegaste a tu límite de hoy en \(source.title) (\(quota.used) de \(quota.limit))."
            : "Te quedan \(quota.left.counted("descarga", "descargas")) de \(source.title) hoy."
    }

    func noteDownload(of offer: BookOffer, hashMatched: Bool?) {
        let text = hashMatched == false ? "Descarga: el archivo es un libro, pero su huella no coincidió (se aceptó)" : "Descarga: ok"
        ZLibraryMemoryStore.shared.update { $0.events.append(.init(date: Date(), ok: true, text: text)) }
    }

    func accountScreen(close: @escaping () -> Void) -> AnyView { AnyView(ZLibraryAccountScreen(close: close)) }
}
#endif
