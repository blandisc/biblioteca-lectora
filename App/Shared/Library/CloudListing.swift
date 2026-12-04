import Foundation

/// Lo que iCloud dice que hay en la carpeta de registros, aunque el aparato todavía no tenga ni sus
/// marcadores: en un iPhone recién conectado la carpeta se ve vacía unos segundos y la biblioteca decía
/// «Todavía no hay libros» con cientos en iCloud (3 dic 2026).
enum CloudListing {
    /// Cuánto se le espera a iCloud para que diga qué hay.
    static let wait: Duration = .seconds(30)

    /// Los registros que iCloud conoce dentro de `folder` y todavía no están bajados.
    @MainActor static func pendingLogs(in folder: URL) async -> [URL] {
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K LIKE '*.jsonl'", NSMetadataItemFSNameKey)
        let prefix = folder.resolvingSymlinksInPath().standardizedFileURL.path
        return await withCheckedContinuation { continuation in
            var finished = false
            var token: NSObjectProtocol?
            let finish: @MainActor () -> Void = {
                guard !finished else { return }
                finished = true
                query.stop()
                token.map(NotificationCenter.default.removeObserver)
                let urls = query.results.compactMap { ($0 as? NSMetadataItem)?.value(forAttribute: NSMetadataItemURLKey) as? URL }
                let pending = urls.filter { url in
                    url.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(prefix) && !CloudFiles.isDownloaded(url)
                }
                continuation.resume(returning: pending)
            }
            token = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main) { _ in
                MainActor.assumeIsolated { finish() }
            }
            query.start()
            Task { @MainActor in
                try? await Task.sleep(for: wait)
                finish()
            }
        }
    }
}
