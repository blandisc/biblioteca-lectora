import SwiftUI

/// La barra de abajo para ir a otra hoja (PDF y cómic). Mientras arrastras, la bolita sigue tu dedo y
/// encima sale la miniatura de la hoja a la que vas, con su número; al soltar, vas. Guarda su propio
/// estado: arrastrar ya no rehace todo el lector en cada movimiento del dedo (antes se sentía trabado y
/// la bolita del cómic no se movía hasta soltar, 4 dic 2026).
struct PageScrubber: View {
    let page: Int
    let count: Int
    var label: String = "Avance"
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
            .overlay(alignment: .topLeading) {
                if let target {
                    GeometryReader { box in
                        bubble(target)
                            .offset(x: bubbleX(target, in: box.size.width), y: -Theme.Reader.scrubThumbLift)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .animation(Theme.Motion.select, value: target == nil)
            // Solo se dibuja la miniatura de la hoja donde está el dedo; si sigue moviéndose, la anterior se suelta.
            .task(id: target) {
                guard let target else { return }
                let drawn = await thumbnail(target)
                guard !Task.isCancelled, self.target == target else { return }
                thumb = drawn; thumbPage = target
            }
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue("Página \(page + 1) de \(count)")
            .accessibilityAdjustableAction { direction in
                jump(min(max(0, page + (direction == .increment ? 1 : -1)), count - 1))
            }
    }

    /// La miniatura va sobre el dedo, sin salirse por las orillas de la barra.
    private func bubbleX(_ index: Int, in total: CGFloat) -> CGFloat {
        let width = Theme.Reader.scrubThumb.width
        let center = total * Double(index) / Double(max(1, count - 1))
        return min(max(0, center - width / 2), total - width)
    }

    private func bubble(_ index: Int) -> some View {
        VStack(spacing: Theme.Space.xs) {
            ZStack {
                Theme.field
                if let thumb, thumbPage != nil {
                    Image(decorative: thumb, scale: 1).resizable().interpolation(.medium).scaledToFit()
                }
            }
            .frame(width: Theme.Reader.scrubThumb.width, height: Theme.Reader.scrubThumb.height)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.swatch, style: .continuous))
            Text("\(index + 1)")
                .font(.footnoteMedium.monospacedDigit())
                .foregroundStyle(Theme.ink)
        }
        .padding(Theme.Space.s)
        .glassPanel(cornerRadius: Theme.Radius.tile)
    }
}
