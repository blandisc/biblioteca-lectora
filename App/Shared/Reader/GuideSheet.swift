import SwiftUI

// MARK: - Lectura guiada (HR1, 8 dic 2026)

/// La hoja de los lentes: antes un menú del sistema con tres nombres sueltos. Dice qué es la lectura
/// guiada, enseña cómo se ve cada modo con un pedazo de texto y recuerda el último. Al empezar, la hoja
/// se cierra y tocas en la página la palabra donde quieres empezar (`slitPickStart`).
enum GuideMode: String, CaseIterable, Identifiable {
    case line, phrase, word
    var id: String { rawValue }

    var title: String {
        switch self {
        case .line: "Renglón"
        case .phrase: "Por frase"
        case .word: "Por palabra"
        }
    }

    var detail: String {
        switch self {
        case .line: "Una raya verde marca el renglón que lees."
        case .phrase: "Una frase a la vez, sola en la pantalla."
        case .word: "Una palabra a la vez, para ir más rápido."
        }
    }

    var systemImage: String {
        switch self {
        case .line: "text.line.first.and.arrowtriangle.forward"
        case .phrase: "text.word.spacing"
        case .word: "character.cursor.ibeam"
        }
    }

    var choice: GuideChoice {
        switch self {
        case .line: .line
        case .phrase: .slit(.phrase)
        case .word: .slit(.word)
        }
    }
}

enum GuideKeys {
    static let mode = "reader.guideMode"
}

struct GuideSheet: View {
    let onStart: (GuideMode) -> Void
    /// Dentro de una `FloatingCard`: a su alto, sin estirarse ni el aire de arriba de una hoja.
    var floating = false
    @AppStorage(GuideKeys.mode) private var mode: GuideMode = .phrase
    private let dismiss = SheetDismiss()
    @State private var height: CGFloat = Theme.Size.collapsed

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Lectura guiada")
                    .font(.bookTitleShort)
                    .foregroundStyle(Theme.ink)
                Text("Te lleva por el texto para que no pierdas el hilo. Eliges el modo y luego tocas dónde empezar.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            GuideSample(mode: mode)
            VStack(spacing: Theme.Space.xs) {
                ForEach(GuideMode.allCases) { option in
                    row(option)
                }
            }
            ButtonPair {
                SecondaryButton(title: "Ahora no") { dismiss() }
                PrimaryButton(title: "Guiarme", fillsWidth: true) {
                    dismiss()
                    onStart(mode)
                }
            }
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.top, floating ? Theme.Space.l : Theme.Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .measuresSheet($height)
        .frame(maxHeight: floating ? nil : .infinity, alignment: .top)
        #if os(iOS)
        .presentationDetents(detents)
        .presentationCornerRadius(Theme.Radius.panel)
        #else
        .frame(width: Theme.Mac.sheet.width)
        #endif
        .presentationDragIndicator(.hidden)
        .presentationBackground(Theme.paper)
    }

    #if os(iOS)
    /// A su altura exacta, como `BottomCard`; antes de medirse, a media pantalla.
    private var detents: Set<PresentationDetent> {
        height > Theme.Size.collapsed ? [.height(height)] : [.medium]
    }
    #endif

    private func row(_ option: GuideMode) -> some View {
        let chosen = option == mode
        return Button {
            withAnimation(Theme.Motion.standard) { mode = option }
        } label: {
            HStack(spacing: Theme.Space.l) {
                Image(systemName: option.systemImage)
                    .foregroundStyle(chosen ? Theme.ink : Theme.secondaryInk)
                    .frame(width: Theme.Size.icon)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(option.title).font(.bodyMedium).foregroundStyle(Theme.ink)
                    Text(option.detail).font(.footnote).foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if chosen {
                    Image(systemName: "checkmark").font(.bodyMedium).foregroundStyle(Theme.action)
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .frame(minHeight: Theme.Size.row)
            .padding(.vertical, Theme.Space.s)
            .background(chosen ? Theme.field : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.inset)) // ds-exception: forma del lector
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// HR1: mientras esperas dónde empezar, una línea abajo lo dice y deja arrepentirse.
struct PickStartHint: View {
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.l) {
            Image(systemName: "hand.tap")
                .foregroundStyle(Theme.ink)
            Text("Toca la palabra donde quieres empezar")
                .font(.bodyMedium)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Mejor no", action: onCancel)
                .font(.bodyMedium)
                .foregroundStyle(Theme.secondaryInk)
                .frame(minHeight: Theme.Size.tapTarget)
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.vertical, Theme.Space.s)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.Radius.panel)) // ds-exception: forma del lector
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.panel) // ds-exception: forma del lector
                .strokeBorder(Theme.ink.opacity(Theme.Emphasis.edge), lineWidth: Theme.Size.hairline)
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.bottom, Theme.Space.l)
        .accessibilityElement(children: .combine)
    }
}

/// Cómo se ve cada modo, en chiquito y quieto: el renglón con su franja sobre la página, o la frase o
/// la palabra solas entre sus dos filos, sin la página. Antes era un mismo párrafo con partes
/// grises y no se entendía la diferencia (Fernando, 8 dic 2026).
private struct GuideSample: View {
    let mode: GuideMode
    private static let lines = ["Era el mejor de los tiempos,", "era el peor de los tiempos, la", "edad de la sabiduría y también"]

    var body: some View {
        ZStack {
            // Siempre mide lo mismo que los tres renglones: la hoja no brinca al cambiar de modo.
            page.opacity(mode == .line ? Theme.Emphasis.full : 0)
            if mode != .line {
                // Como en la lectura: la página se va y queda solo el pedazo, entre sus dos filos.
                VStack(spacing: Theme.Space.s) {
                    Rectangle().fill(Theme.track).frame(height: Theme.Size.hairline)
                    Text(mode == .phrase ? "era el peor de los tiempos," : "tiempos")
                        .font(.system(mode == .phrase ? .title3 : .title, design: .serif).weight(.medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Rectangle().fill(Theme.track).frame(height: Theme.Size.hairline)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Space.l)
        .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.inset)) // ds-exception: forma del lector
        .animation(Theme.Motion.standard, value: mode)
        .accessibilityHidden(true)
    }

    /// Tres renglones de página; en «Renglón», el de en medio con su franja.
    private var page: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ForEach(Self.lines.indices, id: \.self) { index in
                Text(Self.lines[index])
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(mode == .line && index != 1 ? Theme.secondaryInk : Theme.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.Space.xs)
                    .background {
                        if mode == .line && index == 1 {
                            RoundedRectangle(cornerRadius: Theme.Radius.control).fill(Theme.track) // ds-exception: forma del lector
                        }
                    }
            }
        }
    }
}
