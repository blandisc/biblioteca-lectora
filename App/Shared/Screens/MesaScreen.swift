import LectoraCore
import SwiftUI

/// Mesa: el libro que estás leyendo y los siguientes en la pila.
struct MesaScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: AppModel
    @Environment(\.bookOpeningNamespace) private var opening
    @ObservedObject private var sessions = SessionStore.shared
    /// Lo empujado (el Diario, una sesión, un libro de la mesa). Capturas: `-screenshot.screen diary`
    /// abre el Diario (en la Mac, con `-screenshot.tab desk`), ya puesta la Mesa: empezar con él no
    /// empujaba nada en la Mac, y con `navigationDestination(isPresented:)` a veces no salía (ronda 1).
    @State private var path = NavigationPath()
    @Environment(\.windowLayout) private var window
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // La Mesa es una sola pantalla en todas las formas: con el Duo abierto, sus dos partes (el libro que
        // lees | tu semana y la mesa) van cada una en su página, y lo que abres (el Diario, un libro de la
        // mesa) se empuja encima, como en el iPhone. Antes, abierta y acostada, la página derecha era tu
        // Diario y la Mesa quedaba a medias (decisión M-1, 1 dic 2026).
        NavigationStack(path: $path) {
            Group {
                if let book = model.currentBook {
                    // El libro que lees y, de acompañante, tu semana y la mesa: una bajo otra en un
                    // iPhone; lado a lado acostado; en el Duo abierto, cada una en su página.
                    Spread(measured: false, gap: Theme.Space.deskGap) {
                        DeskHeader(add: addBooks)
                            .padding(.bottom, window.isShort ? Theme.Space.l : Theme.Space.xl)
                        reading(book)
                    } trailing: {
                        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                            // A medio abrir sobre la mesa, «Empezar a leer» baja a lo primero de la mitad
                            // de abajo, al pulgar: arriba se ve, abajo se toca (R2-D7-B, ronda 8, B9).
                            if window.tabletop { actions(book) }
                            beside
                        }
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            DeskHeader(add: addBooks)
                                .padding(.bottom, Theme.Space.xl)
                            // Con tu biblioteca todavía en iCloud no ofrezco añadir: la Biblioteca dice
                            // «Bajando tu biblioteca» y aquí también (auditoría 4).
                            EmptyState(library: LibraryEmptyKind(waitingForCloud: model.library.waitingForCloud,
                                                                     cloudGaveUp: model.library.cloudGaveUp),
                                              add: { model.addBooks() }, welcome: { model.welcomeRequested = true })
                        }
                        // Sin portadas, el renglón cómodo: a todo lo ancho el vacío cruzaba el pliegue.
                        .screenContent()
                    }
                }
            }
            // Portadas nítidas: filo fino y sombra larga y tenue (ME-1).
            .environment(\.crispCovers, true)
            #if os(macOS)
            // En la Mac el nombre va en la barra (regla 8); la Mesa no tiene `ScreenHeading`.
            .navigationTitle("Mesa")
            #endif
            .screen()
            #if DEBUG
            .task {
                guard LaunchOptions.screen == "diary" else { return }
                // En la Mac la Mesa se arma dos veces al abrir: se espera a que se quede quieta.
                try? await Task.sleep(for: .seconds(1))
                if path.isEmpty { path.append(DiaryRef()) }
            }
            #endif
        }
    }

    /// El «+» de la Mesa (EN2): el mismo de la Biblioteca, apagado mientras no se puede.
    private var addBooks: (() -> Void)? {
        model.addBooksBlocked == nil ? { model.addBooks() } : nil
    }

    /// Tu semana y lo que espera en la mesa, con su aire entre las dos solo si van las dos.
    private var beside: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
            weekSection

            if !model.desk.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader("En la mesa")
                        .padding(.bottom, Theme.Space.l)
                    // Mantén apretada una portada y arrástrala para acomodar la Mesa a tu gusto.
                    CoverGrid {
                        ForEach(model.desk) { item in
                            let pinned = model.isPinnedOnDesk(item.id)
                            NavigationLink(value: item) {
                                CoverCell(book: item, caption: item.caption)
                                    .overlay(alignment: .topTrailing) {
                                        // El alfiler baja si el libro lleva la palomita de terminado: no se enciman.
                                        if pinned { DeskPin().padding(.top, item.isFinished ? Theme.Size.coverRing : 0) }
                                    }
                            }
                            .buttonStyle(PressableStyle())
                            // Mantén apretada una portada para fijarla: se queda aunque abras otros.
                            .contextMenu {
                                FinishedButton(book: item)
                                Button(pinned ? "Soltar de la Mesa" : "Fijar en la Mesa",
                                       systemImage: pinned ? "pin.slash" : "pin") {
                                    withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { model.togglePinOnDesk(item.id) }
                                }
                            }
                            .accessibilityValue(pinned ? "Fijado en la Mesa" : "")
                            .accessibilityActions {
                                if let index = model.desk.firstIndex(where: { $0.id == item.id }) {
                                    if index > 0 {
                                        Button("Mover un lugar hacia el inicio") { move(item, forward: false) }
                                    }
                                    if index + 1 < model.desk.count {
                                        Button("Mover un lugar hacia el final") { move(item, forward: true) }
                                    }
                                }
                            }
                        }
                        .reorderableItems()
                    }
                    .reorderingItems(of: ShelfBook.self) { ids, target in model.moveOnDesk(ids, before: target) }
                }
            }
        }
    }

    /// Recalcula el destino al ejecutar la acción por si la Mesa cambió mientras tenía el foco.
    private func move(_ item: ShelfBook, forward: Bool) {
        let books = model.desk
        guard let index = books.firstIndex(where: { $0.id == item.id }),
              books.indices.contains(index + (forward ? 1 : -1)) else { return }
        let target = index + (forward ? 2 : -1)
        model.moveOnDesk([item.id], before: books.indices.contains(target) ? books[target].id : nil)
    }

    /// El libro que lees en su forma corta (la portada junto a su título): en una ventana baja y con el
    /// Duo abierto de pie, donde tiene que caber entero arriba del pliegue para que tu semana vaya abajo
    /// (R2-D3-C); con la portada grande no cabía, todo iba una bajo otra y una línea caía en el pliegue
    /// (ronda 5, B8, B18).
    private var compact: Bool { window.isShort || window.tabletop }
    private var heroWidth: CGFloat {
        #if os(macOS)
        Theme.Mac.deskHero
        #else
        Theme.Size.coverHero
        #endif
    }

    private func reading(_ book: ShelfBook) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // En una ventana baja (el Duo cerrado o un iPhone acostado), la portada junto a su título y
            // la cita después del botón: «Empezar a leer» se ve sin desplazar, sobre las pestañas (ronda 4).
            if compact {
                HStack(alignment: .top, spacing: Theme.Space.l) {
                    cover(book)
                    titleBlock(book, top: Theme.Space.joined)
                }
                // Con la letra más grande, el botón antes del avance también aquí: acostado quedaba bajo las
                // pestañas y no se veía (ronda 8, A2).
                if typeSize.isAccessibilitySize && !window.tabletop { actions(book).padding(.top, Theme.Space.l) }
            } else if typeSize.isAccessibilitySize {
                // Con la letra más grande, el título y su botón primero, y la portada al final: antes de
                // ellos empujaba «Seguir leyendo» fuera de la vista (ronda 5, A5), y tras el avance el botón
                // aún quedaba bajo las pestañas (ronda 6, A2).
                titleBlock(book, top: Theme.Space.joined)
                actions(book).padding(.top, Theme.Space.l)
            } else {
                #if os(macOS)
                // En la Mac, una tarjeta: la portada a la izquierda y lo demás a su lado, como la ficha de un
                // libro. En una columna angosta todo quedaba apilado y crudo (10 dic 2026).
                HStack(alignment: .top, spacing: Theme.Space.xl) {
                    cover(book)
                    VStack(alignment: .leading, spacing: 0) {
                        titleBlock(book, top: 0)
                        quote(book)
                        progressAndActions(book)
                    }
                }
                #else
                cover(book)
                titleBlock(book, top: Theme.Space.xl)
                quote(book)
                #endif
            }

            if !macCard { progressAndActions(book) }

            if compact || typeSize.isAccessibilitySize { quote(book) }
            if largeAlone {
                // La portada sigue aquí, más chica: de ella sale el libro al abrirse.
                cover(book).padding(.top, Theme.Space.xl)
            }
        }
    }

    /// La tarjeta de la Mac: portada a un lado, todo lo demás al otro.
    private var macCard: Bool {
        #if os(macOS)
        !compact && !typeSize.isAccessibilitySize
        #else
        false
        #endif
    }

    /// El avance, su nota y el botón: bajo el libro, o en la tarjeta de la Mac a un lado de la portada.
    @ViewBuilder
    private func progressAndActions(_ book: ShelfBook) -> some View {
        ThinProgress(value: book.progress, height: Theme.Space.xs)
            .padding(.top, compact ? Theme.Space.l : Theme.Space.xl)
        // Con la letra más grande, el avance y la nota uno bajo otro.
        // Sin empezar y sin cálculo, no hay avance que decir: el renglón vacío se estiraba
        // y apretaba la nota en una columna de cuatro renglones.
        AdaptiveStack(spacing: Theme.Space.xs) {
            let line = progressLine(book)
            if !line.isEmpty {
                Text(line).font(.subheadlineMedium).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let note = book.note { Text(note) }
        }
        .font(.footnote)
        .foregroundStyle(Theme.secondaryInk)
        .padding(.top, Theme.Space.s)

        if !typeSize.isAccessibilitySize && !window.tabletop {
            actions(book).padding(.top, compact ? Theme.Space.l : Theme.Space.xl)
        }
    }

    /// Con la letra más grande y sin la forma corta: título, botón, avance, cita y al final la portada.
    private var largeAlone: Bool { !compact && typeSize.isAccessibilitySize }

    private func actions(_ book: ShelfBook) -> some View {
        HStack(spacing: Theme.Space.l) {
            PrimaryButton(title: book.state.openAction, action: model.continueReading)
            if let file = book.file { DownloadButton(file: file) }
            if Features.audiobook {
                RoundIconButton(systemImage: "headphones", label: "Escuchar como audiolibro") {
                    withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { model.listening = model.listening == nil ? book : nil }
                }
            }
        }
    }

    private func cover(_ book: ShelfBook) -> some View {
        Button(action: model.continueReading) {
            // En una ventana baja, más chica: la portada no empuja «Seguir leyendo» fuera de la vista.
            ShelfCover(book: book).frame(width: compact || largeAlone ? Theme.Size.coverHeroShort : heroWidth)
        }
        .buttonStyle(PressableStyle())
        .bookOpeningSource(in: opening)
    }

    private func titleBlock(_ book: ShelfBook, top: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WholeWordsText(book.title)
                .font(window.isShort ? .bookTitleShort : .bookTitle)
                // En la forma corta y con la letra más grande, a lo más `titleLinesShort` renglones, como en la ficha.
                .lineLimit(compact || typeSize.isAccessibilitySize ? Theme.Size.titleLinesShort : nil)
            Text(book.author)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryInk)
                .padding(.top, Theme.Space.xs)
        }
        .padding(.top, top)
    }

    @ViewBuilder
    private func quote(_ book: ShelfBook) -> some View {
        if let sentence = book.lastSentence {
            QuoteBlock(label: "Donde lo dejaste", text: sentence, hanging: true)
                .padding(.top, compact ? Theme.Space.xl : Theme.Space.l)
        }
    }

    /// «57 % leído · te faltan ~3 h»; sin empezar, solo lo que dura («~15 h de lectura»):
    /// «0 % leído» junto a «Listo para leer» y «Seguir leyendo» se contradecía.
    private func progressLine(_ book: ShelfBook) -> String {
        let remaining = book.bookID.flatMap { sessions.remaining(forBook: $0, progress: book.progress) }
        guard book.progress > 0 else { return remaining.map { "~\(ReadingFormat.duration($0)) de lectura" } ?? "" }
        let percent = "\(book.progress.percentText) leído"
        guard let remaining else { return percent }
        return "\(percent) · te faltan ~\(ReadingFormat.duration(remaining))"
    }

    /// La entrada a tu Diario, a la orilla de «Esta semana».
    private var diaryLink: some View {
        NavigationLink(value: DiaryRef()) {
            Label("Diario", systemImage: "chevron.right")
                .labelStyle(TrailingIconLabelStyle())
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
                .frame(minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// «Esta semana»: tu tiempo, tus días y la entrada al diario. Con el Duo abierto y acostado tu Diario va
    /// en la página derecha, con tu semana: aquí se repetía («No leíste esta semana» dos veces lado a lado;
    /// ronda 6, B11). Se lee adentro del pliego (`InsideFold`): afuera siempre era `false` (ronda 10, B11).
    @ViewBuilder
    private var weekSection: some View {
        InsideFold { inner, diaryBeside in week(diaryBeside: diaryBeside, short: inner.isShort) }
    }

    @ViewBuilder
    private func week(diaryBeside: Bool, short: Bool) -> some View {
        if !sessions.sessions.isEmpty && diaryBeside {
            // Con tu Diario en la página derecha, la semana no se repite aquí; su «Diario ›» sí se queda,
            // para volver a él después de abrir un libro de la mesa (ronda 7, C2).
            SectionHeader(title: "Esta semana") { diaryLink }
        } else if !sessions.sessions.isEmpty {
            let week = sessions.week()
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                SectionHeader(title: "Esta semana") { diaryLink }
                // Una semana sin lectura lo dice en un renglón: «0 min · 0 palabras · 0 días» sobre siete
                // rayitas dejaba un hueco de 130 pt (ronda 5, A10). Tus sesiones siguen en el Diario.
                if week.period.sessions.isEmpty {
                    Text("No leíste esta semana")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryInk)
                } else {
                    // Las palabras y los días con `DotLine`: en una columna angosta el «·» quedaba colgando al
                    // final del renglón, y con la letra más grande se partía «pala-/bras» (ronda 3, A7 y B11).
                    AdaptiveStack(rowAlignment: .firstTextBaseline, spacing: Theme.Space.l) {
                        // En una ventana baja, la cifra de la ventana baja, como `StatTrio` (ronda 11, C11).
                        Text(ReadingFormat.duration(week.period.readingSeconds))
                            .font(short ? .bookTitleShort : .bookTitle)
                        DotLine(parts: [week.period.words.counted("palabra", "palabras", shown: ReadingFormat.words(week.period.words)),
                                        week.period.days().counted("día", "días")])
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    WeekBars(days: week.days)
                }
                if let longest = week.period.longest, longest.readingSeconds >= Theme.Reader.longSession,
                   let book = model.shelfBook(id: longest.bookID.uuidString) {
                    Text("El \(longest.start.es(.dateTime.weekday(.wide))) leíste \(ReadingFormat.duration(longest.readingSeconds)) seguidos de \(book.title.isolated): tu sesión más larga de la semana.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryInk)
                }
            }
        }
    }
}

/// La marca de un libro fijado en la Mesa: un alfiler chico en la esquina de la portada.
private struct DeskPin: View {
    var body: some View {
        Image(systemName: "pin.fill")
            .font(.badge)
            .foregroundStyle(Theme.ink)
            .frame(width: Theme.Size.pullRing, height: Theme.Size.pullRing)
            .glassCircle()
            .padding(Theme.Space.xs)
            .accessibilityHidden(true)
    }
}
