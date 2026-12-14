import SwiftUI

// MARK: - Tarjeta desde abajo (TA1, 8 dic 2026)

/// Lo que antes era un aviso del sistema al centro («Ponle nombre al estante», «¿Borrar el estante?»):
/// una tarjeta del papel de Gabinete que sube desde abajo y mide lo que su contenido. Título en serif,
/// una línea de apoyo, el campo si hace falta y los dos botones al pie, de lado a lado.
/// El aire: título y apoyo juntos (`xs`, se leen como uno); entre bloques, siempre `l`; orillas `gutter`.
struct BottomCard<Field: View>: View {
    let title: String
    var message: String? = nil
    let leave: String
    let confirm: String
    var destructive = false
    var confirmDisabled = false
    @ViewBuilder var field: Field
    let onLeave: () -> Void
    let onConfirm: () -> Void
    @State private var height: CGFloat = Theme.Size.collapsed

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(title)
                    .font(.bookTitleShort)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    // VoiceOver empieza por lo que se pregunta, como en un aviso.
                    .accessibilityAddTraits(.isHeader)
                if let message {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            field
            AdaptiveStack(spacing: Theme.Space.s) {
                SecondaryButton(title: leave, action: onLeave)
                if destructive {
                    SecondaryButton(title: confirm, ink: Theme.danger, action: onConfirm)
                } else {
                    PrimaryButton(title: confirm, fillsWidth: true, action: onConfirm)
                        .disabled(confirmDisabled)
                }
            }
        }
        .padding(.horizontal, Theme.Space.gutter)
        // Abajo, el aire lo pone iOS (la barra de inicio o el teclado): con más, sobraba bajo los botones.
        .padding(.top, Theme.Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Mide solo lo suyo y se queda arriba: la tarjeta abre a esa altura, ni un punto más.
        .fixedSize(horizontal: false, vertical: true)
        .measuresSheet($height)
        .frame(maxHeight: .infinity, alignment: .top)
        #if os(iOS)
        .presentationDetents(detents)
        #endif
        .presentationDragIndicator(.hidden)
        .presentationBackground(Theme.paper)
        #if os(iOS)
        .presentationCornerRadius(Theme.Radius.panel)
        #else
        .frame(width: Theme.Mac.sheet.width)
        #endif
    }
}

#if os(iOS)
extension BottomCard {
    /// A su altura exacta: ni medio vacía ni cortada (antes de medirse, a media pantalla).
    private var detents: Set<PresentationDetent> {
        height > Theme.Size.collapsed ? [.height(height)] : [.medium]
    }
}
#endif

extension BottomCard where Field == EmptyView {
    init(title: String, message: String? = nil, leave: String, confirm: String, destructive: Bool = false,
         onLeave: @escaping () -> Void, onConfirm: @escaping () -> Void) {
        self.init(title: title, message: message, leave: leave, confirm: confirm, destructive: destructive,
                  field: { EmptyView() }, onLeave: onLeave, onConfirm: onConfirm)
    }
}

/// El campo de una tarjeta: el gris de los campos de Gabinete, en cápsula, del alto de un botón, con el
/// teclado ya abierto.
struct CardField: View {
    let prompt: String
    @Binding var text: String
    var onSubmit: () -> Void = {}
    /// Con dos campos en una tarjeta, solo el primero abre el teclado.
    var autofocus = true
    /// Solo cifras (un año): el teclado de números.
    var numeric = false
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk))
            .font(.body)
            .foregroundStyle(Theme.ink)
            .focused($focused)
            .submitLabel(.done)
            .onSubmit(onSubmit)
            .padding(.horizontal, Theme.Space.l)
            .frame(minHeight: Theme.Size.control)
            .background(Theme.field, in: Capsule())
            #if os(iOS)
            .keyboardType(numeric ? .numberPad : .default)
            #endif
            .onAppear { if autofocus { focused = true } }
    }
}

/// Un campo de entrada con su dibujo y su nombre adentro («✉ Correo», «🔒 Contraseña»): cápsula gris de Gabinete, del alto
/// de un botón. La contraseña trae el ojo para verla un momento. Es el campo de una pantalla de entrar (Z-Library).
struct IconField: View {
    enum Kind { case username, password }
    let prompt: String
    let systemImage: String
    @Binding var text: String
    var kind: Kind = .username
    var onSubmit: () -> Void = {}
    @State private var revealed = false

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(Theme.secondaryInk)
                .frame(width: Theme.Size.iconColumn)
                .accessibilityHidden(true)
            Group {
                if kind == .password && !revealed {
                    SecureField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk))
                } else {
                    TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk))
                }
            }
            .textContentType(kind == .password ? .password : .username)
            #if os(iOS)
            .keyboardType(kind == .username ? .emailAddress : .default)
            .textInputAutocapitalization(.never)
            #endif
            .autocorrectionDisabled()
            .submitLabel(kind == .password ? .go : .next)
            .onSubmit(onSubmit)
            .font(.body)
            .foregroundStyle(Theme.ink)
            if kind == .password && !text.isEmpty {
                Button { revealed.toggle() } label: {
                    Image(systemName: revealed ? "eye.slash" : "eye")
                        .foregroundStyle(Theme.secondaryInk)
                        .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(revealed ? "Ocultar la contraseña" : "Mostrar la contraseña")
            }
        }
        .padding(.leading, Theme.Space.l)
        .padding(.trailing, Theme.Space.xs)
        .frame(minHeight: Theme.Size.control)
        .background(Theme.field, in: Capsule())
    }
}
