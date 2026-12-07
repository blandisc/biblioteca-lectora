import Combine
import CryptoKit
import Foundation
import LectoraCore
import PDFKit
import UniformTypeIdentifiers

// Dónde vas en cada libro. Parte de `LibraryStore`: las propiedades viven en LibraryStore.swift.

extension LibraryStore {
    // MARK: Posición de lectura

    struct ReadingPosition {
        var cfi: String?
        var fraction: Double
        /// Las primeras palabras de la página, para «Donde lo dejaste».
        var excerpt: String?
        var updatedAt: Date? = nil
    }

    func position(for bookID: UUID) -> ReadingPosition? {
        guard let fields = state.fields(of: .progress, id: bookID) else { return nil }
        return ReadingPosition(
            cfi: fields["cfi"]?.stringValue,
            fraction: fields["fraction"]?.doubleValue?.readingFraction ?? 0,
            excerpt: fields["excerpt"]?.stringValue,
            updatedAt: fields["updated_at"]?.doubleValue.map(Date.init(timeIntervalSince1970:))
        )
    }

    /// Guarda dónde vas (en el mismo registro que se sincroniza).
    func savePosition(_ position: ReadingPosition, for bookID: UUID) {
        guard let fraction = position.fraction.readingFraction else { return }
        let values: [(String, JSONValue)] = [
            ("cfi", position.cfi.map(JSONValue.string) ?? .null),
            ("fraction", .number(fraction)),
            ("excerpt", position.excerpt.map(JSONValue.string) ?? .null),
            ("updated_at", .number(Date().timeIntervalSince1970)),
        ]
        let changes = values.map { Change(hlc: clock.tick(), entity: .progress, entityID: bookID, field: $0.0, value: $0.1) }
        // Si tu registro sigue en iCloud sin bajar, la posición espera en el dispositivo (auditoría 2).
        appendOrKeep(changes)
        state.apply(changes)
        // Solo cambia ese libro: avisar a toda la biblioteca rehacía el estante entero (~1000 libros)
        // en cada página que pasabas (revisión 4 dic 2026).
        positionSaved.send(bookID)
    }

}
