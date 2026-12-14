import LectoraCore
import SwiftUI

// Avisos, preguntas y globos en su página: la plomería de `.pageAlert`, `.pageItemAlert` y
// `.pagePopover`, apartada de Layout.swift (P3, 7 dic 2026). Las pruebas la leen junto con Layout.swift.

// MARK: - PageCard: avisos, preguntas y globos en su página

extension View {
    /// Un aviso o una pregunta. Con pliegue (el Duo abierto, acostado o de pie) va al centro de la
    /// página de quien lo abre (o de su mitad), con lo demás a la vista y atenuado: el aviso del
    /// sistema caía justo sobre el pliegue (B7). En lo demás, el aviso del sistema. Lo usan
    /// `.question`, `.errorAlert`, `.noticeAlert` y los avisos de estantes; ninguna pantalla escribe `.alert`.
    func pageAlert<A: View, M: View>(_ title: String, isPresented: Binding<Bool>,
                                     @ViewBuilder actions: @escaping () -> A,
                                     @ViewBuilder message: @escaping () -> M) -> some View {
        modifier(PageAlert(title: title, isPresented: isPresented, actions: actions, message: message))
    }

    /// El aviso que solo pregunta, sin texto de apoyo.
    func pageAlert<A: View>(_ title: String, isPresented: Binding<Bool>,
                            @ViewBuilder actions: @escaping () -> A) -> some View {
        pageAlert(title, isPresented: isPresented, actions: actions) { EmptyView() }
    }

    /// El aviso sobre algo en particular que sale mientras haya algo («¿Borrar este lote?», la carpeta
    /// que elegiste, el pasaje que anotas): al cerrarse lo deja vacío. Es la forma de Apple
    /// (`alert(_:item:)`, iOS 27); ninguna pantalla arma a mano el «sí o no» de «hay algo».
    func pageAlert<T, A: View, M: View>(_ title: String, item: Binding<T?>,
                                        @ViewBuilder actions: @escaping (T) -> A,
                                        @ViewBuilder message: @escaping (T) -> M) -> some View {
        modifier(PageItemAlert(title: title, item: item, actions: actions, message: message))
    }

    /// Un globo colgado de lo que lo abre (el pie del libro). Con pliegue va al centro de la página de
    /// quien lo abre (tocar fuera lo cierra), nunca cruzando el pliegue.
    func pagePopover<C: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .top,
                              @ViewBuilder content: @escaping () -> C) -> some View {
        modifier(PagePopover(isPresented: isPresented, arrowEdge: arrowEdge, popover: content))
    }
}

/// Si lo que se abre al centro (un aviso, un globo) va en una página: con cualquier pliegue (de pie,
/// el del sistema quedaba partido por él, B7).
private func opensInPage(_ window: WindowLayout) -> Bool {
    #if os(iOS)
    window.fold != nil
    #else
    false
    #endif
}

private struct PageAlert<A: View, M: View>: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let actions: () -> A
    let message: () -> M
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        let inPage = opensInPage(window)
        content
            // Al doblar, iOS cierra su aviso y dice «ya no está»: eso no cierra la pregunta, que pasa a
            // la página (C19).
            // Sus botones en tinta, como toda acción: con el verde de la app, «Volver a mi biblioteca»
            // parecía decir «aquí estás» (ronda 7, A12). iOS pinta el aviso con el color de quien lo
            // presenta, no con el de sus botones (ronda 8, A7): lo presenta una vista vacía en tinta, y la
            // pantalla conserva su verde.
            .background {
                Color.clear
                    .alert(title, isPresented: Binding(get: { isPresented && !inPage }, set: { if $0 || !inPage { isPresented = $0 } })) {
                        actions()
                    } message: {
                        message()
                    }
                    .tint(Theme.ink)
            }
            .modifier(PageCard(isPresented: Binding(get: { isPresented && inPage }, set: { if !$0, inPage { isPresented = false } }),
                               closesOutside: false) {
                AlertCard(title: title, close: { isPresented = false }, actions: actions, message: message)
            })
    }
}

private struct PageItemAlert<T, A: View, M: View>: ViewModifier {
    let title: String
    @Binding var item: T?
    let actions: (T) -> A
    let message: (T) -> M
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        let inPage = opensInPage(window)
        // Como `PageAlert`: al doblar, iOS cierra su aviso, y eso no borra lo que se preguntaba (C19).
        let system = Binding<T?>(get: { inPage ? nil : item }, set: { if $0 != nil || !inPage { item = $0 } })
        content
            .background { systemAlert(system).tint(Theme.ink) }
            .modifier(PageCard(isPresented: Binding(get: { item != nil && inPage }, set: { if !$0, inPage { item = nil } }),
                               closesOutside: false) {
                if let value = item {
                    AlertCard(title: title, close: { item = nil }, actions: { actions(value) }, message: { message(value) })
                }
            })
    }

    @ViewBuilder
    private func systemAlert(_ binding: Binding<T?>) -> some View {
        // `alert(_:item:)` es del SDK 27: la máquina de GitHub aún trae Xcode 26 y ahí solo compila.
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            Color.clear.alert(title, item: binding) { actions($0) } message: { message($0) }
        } else {
            olderAlert(binding)
        }
        #else
        olderAlert(binding)
        #endif
    }

    /// La Mac con macOS 26 todavía no la tiene.
    private func olderAlert(_ binding: Binding<T?>) -> some View {
        Color.clear.alert(title, isPresented: Binding(get: { binding.wrappedValue != nil }, set: { if !$0 { binding.wrappedValue = nil } }),
                          presenting: binding.wrappedValue) { actions($0) } message: { message($0) }
    }
}

private struct PagePopover<C: View>: ViewModifier {
    @Binding var isPresented: Bool
    let arrowEdge: Edge
    let popover: () -> C
    @Environment(\.windowLayout) private var window

    func body(content: Content) -> some View {
        let inPage = opensInPage(window)
        content
            .popover(isPresented: Binding(get: { isPresented && !inPage }, set: { if $0 || !inPage { isPresented = $0 } }),
                     arrowEdge: arrowEdge) {
                popover().presentationCompactAdaptation(.popover)
            }
            .modifier(PageCard(isPresented: Binding(get: { isPresented && inPage }, set: { if !$0, inPage { isPresented = false } }),
                               closesOutside: true) {
                popover().clipShape(RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
            })
    }
}

/// Lo que se abre al centro de una página (`pageAlert`, `pagePopover`): subido a la raíz, encima de
/// todo (también de un panel) y en la página de quien lo abre (`WindowLayout.page(holding:)`). Sin
/// raíz a la que subir (dentro de una hoja de verdad), encima de quien lo abre pero igual en su página.
private struct PageCard<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    let closesOutside: Bool
    @ViewBuilder let card: () -> Card
    @Environment(\.windowLayout) private var window
    @Environment(\.cardHost) private var host
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @State private var frame: CGRect = .zero
    @State private var lifted = false

    private var lifts: Bool { host != nil }

    private var page: CGRect {
        window.page(holding: frame, minPage: Theme.Window.minPage) ?? CGRect(origin: .zero, size: window.size)
    }

    /// La página, en puntos de quien lo abre (sin subir): solo lo que de ella cae sobre él.
    private var localPage: CGRect {
        let shared = page.intersection(frame)
        guard !shared.isNull, shared.width > 0, shared.height > 0 else { return CGRect(origin: .zero, size: frame.size) }
        return shared.offsetBy(dx: -frame.minX, dy: -frame.minY)
    }

    private var liftedCard: AnyView {
        AnyView(card()
            .environment(\.panelHost, nil)
            .environment(\.cardHost, nil)
            .modifier(CarriesEnvironment(carried: CarriedEnvironment(typeSize: typeSize, locale: locale))))
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented && !lifts {
                    ZStack(alignment: .topLeading) {
                        CardShade(closesOutside: closesOutside, close: close)
                        card()
                            .padding(Theme.Space.gutter)
                            .frame(width: localPage.width, height: localPage.height)
                            .offset(x: localPage.minX, y: localPage.minY)
                    }
                    .transition(.opacity)
                }
            }
            .background { if lifted, let host { CardFeed(host: host, content: liftedCard) } }
            .animation(Theme.Motion.standard, value: isPresented)
            .onGeometryChange(for: CGRect.self) { $0.windowFrame } action: { frame = $0 }
            .onChange(of: isPresented && lifts, initial: true) { _, show in if show { lift() } else { drop() } }
            .onChange(of: frame) { _, _ in if lifted { host?.card?.page = page } }
            .onAppear { if isPresented && lifts && !lifted { lift() } }
            .onDisappear(perform: drop)
    }

    private func lift() {
        guard let host else { return }
        lifted = true
        host.card = PanelHost.Card(page: page, closesOutside: closesOutside, close: close, content: liftedCard)
    }

    private func drop() {
        guard lifted else { return }
        lifted = false
        host?.card = nil
    }

    private func close() { isPresented = false }
}

/// Como `PanelFeed`, para el aviso o el globo subido a la raíz.
private struct CardFeed: View {
    let host: PanelHost
    let content: AnyView

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .task(id: UUID()) { host.card?.content = content }
    }
}

/// Lo de atrás de un aviso o un globo, atenuado con la sombra de la app. Un globo se cierra tocándolo.
struct CardShade: View {
    let closesOutside: Bool
    let close: () -> Void

    var body: some View {
        Theme.shade.opacity(Theme.Emphasis.ghost)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { if closesOutside { close() } }
            .accessibilityHidden(!closesOutside)
            .accessibilityLabel("Cerrar el globo")
            .accessibilityAddTraits(.isButton)
    }
}

/// Lo que hace el botón para quedarse (`role: .cancel`) de un aviso: el gesto de escapar de VoiceOver
/// lo corre antes de cerrar (C8: cerraba sin hacer lo suyo).
private final class CancelAction {
    var run: (() -> Void)?
}

/// El aviso de una página: su título, por qué, y sus botones uno bajo otro, como el del sistema; el
/// que te deja como estabas (`role: .cancel`) en seminegrita. Tocar uno hace lo suyo y cierra. Sobre
/// la tarjeta de la app con su filo finísimo (en oscuro, papel sobre papel no se distinguía, C7); si
/// con la letra más grande no cabe, el texto se desplaza y los botones quedan a la vista (C5).
private struct AlertCard<A: View, M: View>: View {
    let title: String
    let close: () -> Void
    let actions: () -> A
    let message: () -> M
    @State private var cancel = CancelAction()
    @AccessibilityFocusState private var focused: Bool

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            ViewThatFits(in: .vertical) {
                words
                ScrollView { words }.scrollBounceBehavior(.basedOnSize)
            }
            VStack(spacing: 0) { actions() }
                .buttonStyle(AlertCardButtonStyle(close: close, cancel: cancel))
                .textFieldStyle(PaperFieldStyle())
        }
        .foregroundStyle(Theme.ink)
        .padding(Theme.Space.xl)
        .frame(maxWidth: Theme.Size.pageCard)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .continuous)
                .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) {
            cancel.run?()
            close()
        }
        .onAppear { focused = true }
    }

    private var words: some View {
        VStack(spacing: Theme.Space.s) {
            Text(title)
                .font(.bodyStrong)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused)
            message()
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// Un botón del aviso de una página: a lo ancho, en 44, con su línea finísima arriba.
private struct AlertCardButtonStyle: PrimitiveButtonStyle {
    let close: () -> Void
    let cancel: CancelAction

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            configuration.trigger()
            close()
        } label: {
            configuration.label
                .font(configuration.role == .cancel ? .bodyStrong : .body)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        // Lo que no tiene vuelta (borrar, desconectar) en el rojo de la app, como el aviso del sistema y
        // `BottomCard`: en tinta, en el Duo abierto «Borrar la nota» se leía igual que «Conservar la nota».
        .foregroundStyle(configuration.role == .destructive ? Theme.danger : Theme.ink)
        .overlay(alignment: .top) { Hairline() }
        .onAppear { if configuration.role == .cancel { cancel.run = configuration.trigger } }
    }
}
