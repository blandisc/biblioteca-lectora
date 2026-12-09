import LectoraCore
import SwiftUI

/// «Esta sesión»: al tocar el contador del lector, una tarjeta de vidrio abajo
/// (no una hoja completa): los tres números, la barra de etapas con su leyenda y
/// «Escribir sobre ella». Todo a la vista, sin aire de sobra.
struct SessionCard: View {
    @ObservedObject var tracker: SessionTracker
    let bookTitle: String
    let close: () -> Void
    @State private var notice: String?
    @State private var writing: NoteRef?

    /// Las palabras, o «Acabas de empezar» mientras no haya ninguna.
    private func words(_ session: ReadingSession) -> String {
        session.words > 0 ? session.words.counted("palabra", "palabras", shown: ReadingFormat.words(session.words)) : "Acabas de empezar"
    }

    /// El tramo más largo, solo si dice algo que la leyenda no dice ya: con una
    /// sola etapa, su tiempo y el tramo son el mismo número.
    private func streak(_ session: ReadingSession) -> String? {
        let seconds = session.longestStreak
        let stages = ReadingStage.allCases.filter { session.seconds(in: $0) >= 30 }
        guard seconds >= 60, stages.count > 1 else { return nil }
        return "Tu tramo más largo sin interrupciones: \(ReadingFormat.duration(seconds))."
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let session = tracker.snapshot(at: context.date)
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                SectionHeader(title: "Esta sesión") {
                    CloseButton(label: "Cerrar la sesión", action: close)
                }
                // El botón conserva su área de toque, pero no empuja lo de abajo.
                .padding(.vertical, -Theme.Size.tapBleed)
                if let session {
                    // Editorial: el tiempo en grande y, en la misma línea, el ritmo.
                    HStack(alignment: .lastTextBaseline) {
                        Text(ReadingFormat.clock(session.elapsed))
                            .font(.bookTitle)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Spacer(minLength: Theme.Space.l)
                        VStack(alignment: .trailing, spacing: Theme.Space.xs) {
                            Text(words(session))
                            if let perMinute = session.wordsPerMinute, session.words > 0 {
                                Text("\(perMinute) por minuto")
                            }
                        }
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondaryInk)
                    }
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        StageBar(segments: session.segments, height: Theme.Size.stageBarThin)
                        StageLegend { session.seconds(in: $0) }
                        if let streak = streak(session) {
                            Text(streak)
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    // Escribir es lo menos frecuente: un renglón discreto, no un botón.
                    VStack(spacing: 0) {
                        Divider()
                        Button {
                            write(session)
                        } label: {
                            HStack(spacing: Theme.Space.s) {
                                Label("Escribir sobre ella", systemImage: "square.and.pencil")
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.captionStrong)
                                    .foregroundStyle(Theme.secondaryInk)
                            }
                            .font(.subheadlineMedium)
                            .frame(minHeight: Theme.Size.tapTarget)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.bottom, -Theme.Space.s)
                } else {
                    Text("Empieza al pasar la página: cuenta palabras, tiempo y ritmo. Nada sale de tus dispositivos.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(Theme.Space.l)
        .glassPanel(cornerRadius: Theme.Radius.panel)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.bottom, Theme.Reader.chromeInset)
        .noteSheet(item: $writing)
        .sessionNoteError($notice)
    }

    private func write(_ session: ReadingSession) {
        do { writing = try SessionNote.open(session, bookTitle: bookTitle) } catch { notice = error.localizedDescription }
    }
}

/// «Sesión terminada»: aparece sobre la Mesa al cerrar el libro.
struct SessionSummarySheet: View {
    let session: ReadingSession
    @EnvironmentObject private var model: AppModel
    /// Cierra la hoja o, en un pliego, su panel (`SidePanel`).
    private let dismiss = SheetDismiss()
    @State private var notice: String?
    @State private var writing: NoteRef?
    /// Lo que mide el resumen: la hoja abre a esa altura (`fitsSheet`; en la Mac, hasta `Mac.sheetMax`).
    @State private var contentHeight: CGFloat = Theme.Size.collapsed
    /// En su página (el Duo cerrado acostado, abierto): los botones van al pie, no a media página con el
    /// hueco debajo (ronda 8, A10).
    @Environment(\.closePanel) private var closePanel
    @Environment(\.windowLayout) private var window

    private var book: ShelfBook? { model.shelfBook(id: session.bookID.uuidString) }

    var body: some View {
        // Se desplaza y crece a todo lo alto: con la letra más grande o en un iPhone SE, a media
        // pantalla «Escribir sobre ella» y «Cerrar el resumen» quedaban fuera, sin cómo llegar (auditoría 2).
        ScrollView {
            summary
                .screenContent(card: true)
                #if os(macOS)
                // Una hoja no tiene la barra de la ventana que deja su aire arriba.
                .padding(.top, Theme.Space.screenTopInSheet)
                #endif
                // La hoja mide lo que el resumen: a media pantalla fija quedaba un hueco bajo sus botones.
                .measuresSheet($contentHeight)
        }
        .safeAreaInset(edge: .bottom) {
            if closePanel != nil { BottomBar { buttons } }
        }
        .fitsSheet(content: contentHeight)
        .pushedScreen()
        #if os(macOS)
        // Mide lo que su contenido, sin pasar de la ventana más chica: a la altura fija quedaba medio vacía.
        .frame(width: Theme.Mac.sheet.width, height: min(contentHeight > Theme.Size.collapsed ? contentHeight : Theme.Mac.sheetMax, Theme.Mac.sheetMax))
        #endif
        .presentationDragIndicator(.visible)
        .noteSheet(item: $writing)
        .sessionNoteError($notice)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                SectionHeader(title: "Sesión terminada") {
                    ShareSessionButton(card: ShareCard(session: session, title: book?.title ?? "", author: book?.author ?? ""))
                        .foregroundStyle(Theme.ink)
                }
                Text("\(ReadingFormat.duration(session.readingSeconds)) de lectura")
                    .font(window.isShort ? .bookTitleShort : .bookTitle)
                // El libro y su avance como datos aparte: en un solo texto, acostado se cortaba en
                // «de 31 % a 36…» (ronda 6, A9).
                DotLine(parts: progressParts)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                StageBar(segments: session.segments)
                AdaptiveStack {
                    Text(session.start.es(.dateTime.hour().minute()))
                    Spacer(minLength: 0)
                    Text(session.end.es(.dateTime.hour().minute()))
                }
                .font(.caption)
                .foregroundStyle(Theme.tertiaryInk)
            }
            StatTrio(items: [
                .init(value: ReadingFormat.words(session.words), label: "palabras"),
                .init(value: ReadingFormat.duration(session.seconds(in: .immersed)), label: "inmersa"),
                .init(value: session.wordsPerMinute.map(String.init) ?? "—", label: "por minuto"),
            ])
            if closePanel == nil { buttons }
        }
    }

    private var buttons: some View {
        // Del mismo ancho y en un renglón, o uno bajo otro. «Cerrar resumen» y no «Cerrar el resumen»: no
        // cabía en medio ancho y con la letra de siempre iban uno bajo otro (auditoría 4). Cerrar no hace
        // nada: va en el botón claro, y escribir en el oscuro (ronda 6, A8).
        ButtonPair {
            PrimaryButton(title: "Escribir sobre ella", fillsWidth: true) {
                do { writing = try SessionNote.open(session, bookTitle: book?.title ?? MetadataCleaner.untitled) } catch {
                    notice = error.localizedDescription
                }
            }
            SecondaryButton(title: "Cerrar resumen") { dismiss() }
        }
    }

    private var progressParts: [String] {
        let title = book?.title ?? "Tu libro"
        let from = session.fromFraction.percentText
        let to = session.toFraction.percentText
        return [title.isolated, from == to ? to : "de \(from) a \(to)"]
    }
}

/// Los números y las etapas de una sesión (en curso o pasada).
struct SessionDetail: View {
    let session: ReadingSession
    let bookTitle: String
    let fraction: Double
    var live = false
    let onWrite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                WholeWordsText(bookTitle)
                    .font(.rowTitle)
                HStack(spacing: Theme.Space.s) {
                    ThinProgress(value: fraction)
                    Text((fraction).percentText)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
            StatTrio(items: [
                .init(value: ReadingFormat.words(session.words), label: "palabras"),
                .init(value: live ? ReadingFormat.clock(session.elapsed) : ReadingFormat.duration(session.readingSeconds),
                      label: live ? "minutos" : "leyendo"),
                .init(value: session.wordsPerMinute.map(String.init) ?? "—", label: "por minuto"),
            ])
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                SectionHeader(title: "Etapas") {
                    let immersed = session.seconds(in: .immersed)
                    if immersed >= 60 {
                        Text("\(ReadingFormat.duration(immersed)) inmersa")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryInk)
                    }
                }
                StageChart(segments: session.segments)
                Text(streakLine)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
            }
            SecondaryButton(title: "Escribir sobre ella", systemImage: "square.and.pencil", action: onWrite)
        }
        .foregroundStyle(Theme.ink)
    }

    private var streakLine: String {
        let streak = max(0, session.longestStreak.safeInt ?? 0)
        let text = streak >= 60 ? "\(streak / 60) min \(streak % 60) s" : "\(streak) s"
        return "Tu tramo más largo sin interrupciones fue de \(text). La etapa mide cuánto sostienes la atención, no qué tan rápido lees."
    }
}

/// «Escribir sobre ella»: abre en el editor la nota de esa sesión. La primera vez la crea con
/// el resumen; las siguientes abre la misma (RB-7a, 26 nov 2026: creaba una nota en silencio,
/// no dejaba escribir, y dos toques daban dos notas iguales).
enum SessionNote {
    /// Lo que recordaba cada dispositivo antes de la marca: solo para las notas de entonces.
    private static let key = "sesiones.notas"

    /// La nota se encuentra por su marca (`NoteMarkdown.sessionMarker`), que viaja en el archivo:
    /// abierta desde otro dispositivo es la misma nota, no una segunda.
    @MainActor
    static func open(_ session: ReadingSession, bookTitle: String) throws -> NoteRef {
        let notes = NotesStore.shared
        if let found = NoteMarkdown.note(forSession: session.id, in: notes.notes) {
            return NoteRef(fileName: found.fileName, writes: true)
        }
        let made = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        if let fileName = made[session.id.uuidString], notes.note(fileName: fileName) != nil {
            return NoteRef(fileName: fileName, writes: true)
        }
        let day = session.start.es(.dateTime.day().month(.wide))
        let text = """
        # \(bookTitle), \(day)
        \(NoteMarkdown.sessionMarker(session.id))

        Sesión de \(ReadingFormat.duration(session.readingSeconds)) en [[\(bookTitle)]]: \(session.words.counted("palabra", "palabras", shown: ReadingFormat.words(session.words))), \(ReadingFormat.duration(session.seconds(in: .immersed))) inmersa.


        """
        guard let note = try notes.save(text: text, fileName: nil) else { return .new(draft: text) }
        return NoteRef(fileName: note.fileName, writes: true)
    }
}

extension View {
    /// La nota de una sesión, en su propia hoja con el editor abierto; con el Duo abierto y acostado,
    /// en una página (`.sidePanel`), nunca sobre el pliegue.
    func noteSheet(item: Binding<NoteRef?>) -> some View {
        // Se abre escribiendo: arriba del pliegue, con el teclado abajo (ronda 9, C2).
        sidePanel(item: item, typing: true) { ref in
            NavigationStack {
                NoteScreen(ref: ref)
                    .toolbar {
                        // A la izquierda aunque solo cierra: la derecha es de la nota («Editar», «Guardar la nota»).
                        ToolbarItem(placement: .cancellationAction) {
                            CloseButton(label: "Cerrar la nota", style: .bar) { item.wrappedValue = nil }
                        }
                    }
            }
            // No es de la pila de quien la abrió: vaciar esa pila no la olvida (ronda 4, C11).
            .environment(\.foldKeep, nil)
        }
        // Al cerrarla se olvida lo que llevabas en ella; si no, se quedaba guardado para siempre (C11).
        .onChange(of: item.wrappedValue?.token) { old, _ in
            if let old { NotesStore.shared.closeNote(old) }
        }
    }

    /// Si no pude crear la nota, por qué.
    func sessionNoteError(_ message: Binding<String?>) -> some View {
        errorAlert("No pude crear la nota", message: message, back: "Volver a la sesión")
    }
}
