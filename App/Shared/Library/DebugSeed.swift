import Foundation
import LectoraCore

#if DEBUG
/// Lo de muestra para las capturas (`-screenshot.seed`): subrayados, notas y sesiones. Solo existe
/// en Debug (P1); escribe por los registros de siempre, nunca desde `AppModel` ni una pantalla.
@MainActor
enum DebugSeed {
    /// Siembra todo, en orden: los subrayados primero (una nota cita uno).
    static func plant(library: LibraryStore, annotations: AnnotationStore, notes: NotesStore,
                      sessions: SessionStore, bookID: UUID?) {
        highlights(annotations, library: library)
        self.notes(notes, annotations: annotations)
        self.sessions(sessions, library: library, bookID: bookID)
    }

    /// Sesiones de muestra de esta semana para las capturas de la Mesa y el diario.
    private static func sessions(_ sessions: SessionStore, library: LibraryStore, bookID: UUID?) {
        guard let book = bookID ?? library.books.first?.id else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        // (días atrás, hora, minutos, cada cuánto te interrumpes)
        let plan: [(Int, Int, Int, Int)] = [(6, 21, 22, 9), (4, 22, 41, 18), (3, 8, 12, 4), (1, 21, 58, 30), (0, 18, 20, 7)]
        var fraction = 0.12
        for (daysAgo, hour, minutes, every) in plan {
            guard let start = calendar.date(byAdding: .day, value: -daysAgo, to: today)
                .flatMap({ calendar.date(bySettingHour: hour, minute: 10, second: 0, of: $0) }) else { continue }
            var pages: [PageView] = []
            var cursor = start
            for index in 0..<(minutes * 60 / 65) {
                let end = cursor.addingTimeInterval(65)
                pages.append(PageView(start: cursor, end: end, words: 250, fraction: fraction))
                fraction += 0.0012
                cursor = index > 0 && index % (every * 60 / 65) == 0 ? end.addingTimeInterval(90) : end
            }
            if let session = SessionClassifier().session(bookID: book, device: AnnotationStore.deviceID, pages: pages) {
                sessions.add(session)
            }
        }
    }

    /// Notas de muestra (en Gabinete/Notas) para las capturas del Cuaderno.
    private static func notes(_ notes: NotesStore, annotations: AnnotationStore) {
        let quote = annotations.allAnnotations().first { $0.note != nil }
        let cervantes = quote.map {
            "\n\n" + NoteMarkdown.quote($0.quote, bookTitle: "Don Quijote de la Mancha", annotationID: $0.id)
        } ?? ""
        let samples = [
            "# Ideas sueltas\n\nEl cuento como máquina: Cortázar y Borges lo piensan igual, pero lo cierran distinto. Releer [[Ficciones]] con eso en mente.",
            "# Lecturas de noviembre\n\nTerminar [[Bestiario]] antes de empezar [[Rayuela]]. Releer «Casa tomada».",
            "# Cervantes y la ironía\n\nAsí presenta Cervantes a su héroe: sin épica. La distancia entre lo que Alonso Quijano cree y lo que ve el lector es todo el libro." + cervantes,
            "# El silencio en Rulfo\n\nComala no se describe: se oye. Los murmullos hacen el trabajo que en otra novela haría el narrador. En [[Pedro Páramo]] nadie explica nada.",
        ]
        // Una vez: si la biblioteca se vació y se siembra otra vez, las notas que ya están se
        // quedan (antes salía «El silencio en Rulfo» dos veces en el Cuaderno).
        _ = try? notes.folder.seed(samples)
        notes.reload()
    }

    /// Subrayados de muestra para que el Cuaderno no salga vacío en las capturas.
    private static func highlights(_ annotations: AnnotationStore, library: LibraryStore) {
        let samples: [(String, String, String?)] = [
            ("Don Quijote de la Mancha", "En un lugar de la Mancha, de cuyo nombre no quiero acordarme, no ha mucho tiempo que vivía un hidalgo de los de lanza en astillero.", nil),
            ("Don Quijote de la Mancha", "Frisaba la edad de nuestro hidalgo con los cincuenta años; era de complexión recia, seco de carnes, enjuto de rostro, gran madrugador y amigo de la caza.", "Así presenta Cervantes a su héroe: sin épica."),
            ("Rayuela", "Una olla de algo más vaca que carnero, salpicón las más noches.", nil),
        ]
        for (title, quote, note) in samples {
            guard let book = library.books.first(where: { $0.title == title }) else { continue }
            try? annotations.save(Annotation(bookID: book.id, cfi: nil, quote: quote, color: "pencil", note: note))
        }
    }
}
#endif
