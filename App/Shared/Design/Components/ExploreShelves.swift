import LectoraCore
import SwiftUI

/// EX-B (Fer, 10 dic 2026): lo que se arma solo arriba de la Biblioteca para explorar lo que ya tienes.
/// «Para hoy» (un libro sin abrir, el mismo todo el día; «Otro» lo cambia) y las repisas del día (de un autor,
/// de una década, con más de cien años, en otro idioma). El motor es `Discovery`, en LectoraCore.
struct ExploreState: Equatable {
    var pick: ShelfBook?
    var shelves: [ShelfStrip] = []

    var isEmpty: Bool { pick == nil && shelves.isEmpty }
}

/// Cuántas veces tocaste «Otro» hoy, en este aparato. Al día siguiente vuelve a cero.
enum ExploreSkips {
    private static let dayKey = "explore.day"
    private static let countKey = "explore.skips"

    static func count(day: Int) -> Int {
        let defaults = UserDefaults.standard
        return defaults.integer(forKey: dayKey) == day ? defaults.integer(forKey: countKey) : 0
    }

    static func next(day: Int) -> Int {
        let value = count(day: day) &+ 1
        // En el estudio del Duo el libro de hoy no cambia de una captura a otra.
        guard !LaunchOptions.frozen else { return value }
        UserDefaults.standard.set(day, forKey: dayKey)
        UserDefaults.standard.set(value, forKey: countKey)
        return value
    }
}

/// «Para hoy»: la portada a la izquierda y, a la derecha, el título, quién lo escribió, su año e idioma, y «Otro».
/// Tocar la portada o el título abre su ficha, como cualquier libro de la Biblioteca.
struct TodayPick: View {
    let book: ShelfBook
    /// Hay más de uno que sugerir: si no, «Otro» no haría nada y no sale.
    let canSkip: Bool
    let skip: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader("Para hoy")
            HStack(alignment: .top, spacing: Theme.Space.l) {
                FoldLink(value: book) {
                    ShelfCover(book: book)
                        .frame(width: Theme.Size.todayCover)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(PressableStyle())
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    FoldLink(value: book) {
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            WholeWordsText(book.title)
                                .font(.bookTitleShort)
                                .foregroundStyle(Theme.ink)
                                .lineLimit(Theme.Size.todayTitleLines)
                                .multilineTextAlignment(.leading)
                            Text(book.author)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryInk)
                                .lineLimit(Theme.Size.labelLines)
                            DotLine(parts: facts)
                                .font(.footnote)
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // «Otro» siempre al pie de la portada: arriba de él el título cambia de largo, y al tocarlo
                    // seguido se movía bajo el dedo.
                    Spacer(minLength: Theme.Space.xs)
                    if canSkip {
                        TextAction(title: "Otro", systemImage: "shuffle") { skip() }
                            .accessibilityHint("Sugiere otro libro que no has abierto")
                    }
                }
                .frame(minHeight: Theme.Size.todayCoverHeight, alignment: .top)
            }
            .id(book.id)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(x: Theme.Space.l)),
                                                                  removal: .opacity))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("explore.today")
    }

    /// «1963 · Inglés · Saga de la Fundación». Lo que no se sabe no sale.
    private var facts: [String] {
        let language = book.language.flatMap(BookLanguage.code(for:)).map(BookLanguage.label(for:))
        return [book.year.map(String.init), language, book.series].compactMap { $0 }
    }
}
