import SwiftUI

/// La barra de abajo para ir a otra hoja (PDF y cómic). Mientras arrastras, la bolita sigue tu dedo y
/// encima sale la miniatura de la hoja a la que vas, con su número; al soltar, vas. Guarda su propio
/// estado: arrastrar ya no rehace todo el lector en cada movimiento del dedo (antes se sentía trabado y
/// la bolita del cómic no se movía hasta soltar, 4 dic 2026).
struct PageScrubber: View {
    let page: Int
    let count: Int
    var label: String = "Avance"
    var bookmarks: [Int] = []
    /// La miniatura de una hoja (ya hecha o dibujada fuera de la pantalla).
    let thumbnail: (Int) async -> CGImage?
    let jump: (Int) -> Void
    /// La hoja a la que vas mientras arrastras (nil sin arrastrar), para quien muestra su número.
    var dragging: Binding<Int?>? = nil

    @State private var target: Int?
    @State private var thumb: CGImage?
    @State private var thumbPage: Int?

    var body: some View {
        let shown = target ?? page
        ScrubberBar(value: Double(shown) / Double(max(1, count - 1)), enabled: count > 1,
                    marks: bookmarks.filter { (0..<count).contains($0) }.map { Double($0) / Double(max(1, count - 1)) },
                    onChange: { share in
                        let next = Int((share * Double(count - 1)).rounded())
                        if next != target { target = next; dragging?.wrappedValue = next }
                    },
                    onEnd: {
                        if let target { jump(target) }
                        target = nil; thumb = nil; thumbPage = nil
                        dragging?.wrappedValue = nil
                    })
            .frame(height: Theme.Size.tapTarget)
            // La miniatura no va aquí adentro: el panel de vidrio la recortaba. La pantalla la dibuja
            // encima de todo (`scrubBubbleHost`), sobre el lugar de la barra.
            .anchorPreference(key: ScrubBubbleKey.self, value: .bounds) { bar in
                target.map { ScrubBubble(bar: bar, x: bubbleXShare($0), view: AnyView(bubble($0))) }
            }
            .animation(Theme.Motion.select, value: target == nil)
            // Solo se dibuja la miniatura de la hoja donde está el dedo; si sigue moviéndose, la anterior se suelta.
            .task(id: target) {
                guard let target else { return }
                let drawn = await thumbnail(target)
                guard !Task.isCancelled, self.target == target else { return }
                thumb = drawn; thumbPage = target
            }
            .onChange(of: count, initial: true) { if let shot = LaunchOptions.scrub, count > 0 { target = min(shot, count - 1) } }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue("Página \(page + 1) de \(count)")
            .accessibilityAdjustableAction { direction in
                guard count > 1 else { return }
                jump(min(max(0, page + (direction == .increment ? 1 : -1)), count - 1))
            }
    }

    /// Dónde va el dedo sobre la barra, de 0 a 1.
    private func bubbleXShare(_ index: Int) -> CGFloat {
        CGFloat(index) / CGFloat(max(1, count - 1))
    }

    private func bubble(_ index: Int) -> some View {
        VStack(spacing: Theme.Space.xs) {
            ZStack {
                Theme.field
                if let thumb, thumbPage == index {
                    Image(decorative: thumb, scale: 1).resizable().interpolation(.medium).scaledToFit()
                }
            }
            .frame(width: Theme.Reader.scrubThumb.width, height: Theme.Reader.scrubThumb.height)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cover, style: .continuous)) // ds-exception: forma del lector
            Text("\(index + 1)")
                .font(.footnoteMedium.monospacedDigit())
                .foregroundStyle(Theme.ink)
        }
        .padding(Theme.Space.s)
        .glassPanel(cornerRadius: Theme.Radius.tile)
    }
}

/// La miniatura de la barra, para que la pantalla la dibuje fuera del panel que la recortaría.
struct ScrubBubble {
    let bar: Anchor<CGRect>
    let x: CGFloat
    let view: AnyView

    /// Su centro: sobre el dedo y arriba de la barra, sin salirse por las orillas.
    static func spot(over bar: CGRect, at share: CGFloat) -> CGPoint {
        let half = Theme.Reader.scrubThumb.width / 2
        let lift = Theme.Reader.scrubThumbLift
        let center = bar.minX + ScrubberBar.center(share, width: bar.width)
        return CGPoint(x: min(max(center, bar.minX + half), bar.maxX - half), y: bar.minY - lift)
    }
}

struct ScrubBubbleKey: PreferenceKey {
    static let defaultValue: ScrubBubble? = nil
    static func reduce(value: inout ScrubBubble?, nextValue: () -> ScrubBubble?) { value = value ?? nextValue() }
}

extension View {
    /// Dibuja la miniatura de `PageScrubber` encima de todo, sobre el dedo, sin salirse de la pantalla.
    func scrubBubbleHost() -> some View {
        overlayPreferenceValue(ScrubBubbleKey.self) { bubble in
            if let bubble {
                GeometryReader { screen in
                    bubble.view.position(ScrubBubble.spot(over: screen[bubble.bar], at: bubble.x))
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
    }
}


/// El mismo destino anunciado incluso cuando solo cabe la flecha.
struct ScrubReturn: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "arrow.uturn.backward")
                .font(.footnoteMedium)
                .lineLimit(1)
                .foregroundStyle(Theme.accent)
                .frame(minWidth: Theme.Size.tapTarget, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .transition(.opacity)
    }
}
