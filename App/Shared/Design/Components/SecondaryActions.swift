import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Acciones secundarias y filas de navegación

/// Acción secundaria, a lo ancho, sobre `field`.
struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    /// La tinta encendida: `Theme.danger` para lo que borra (TA1).
    var ink: Color = Theme.ink
    let action: () -> Void
    /// Apagado se ve apagado (regla 7): en «Por revisar» seguía en tinta sin poderse tocar.
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
            }
            .font(.bodyMedium)
            .foregroundStyle(isEnabled ? ink : Theme.secondaryInk)
            .multilineTextAlignment(.center)
            // Su aire a los lados, como el principal: un texto largo llenaba el botón de orilla a orilla.
            .padding(.horizontal, Theme.Space.buttonX)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
            .background(isEnabled ? Theme.field : Theme.paper, in: Capsule())
            .overlay {
                if !isEnabled {
                    Capsule()
                        .strokeBorder(Theme.track, lineWidth: Theme.Size.hairline)
                }
            }
        }
        .buttonStyle(PressableStyle())
    }
}

/// Lo que se queda fijo abajo de una lista mientras eliges («Mantener los datos de N libros»):
/// sobre el papel, con su línea finísima arriba. Al final de una lista larga no se veía.
struct BottomBar<Content: View>: View {
    /// En una página junto a otra (la bienvenida acostada), la raya empieza en su columna: de la orilla
    /// de la página se leía como si empezara antes que el texto (ronda 5, A9). Sola, de orilla a orilla.
    var inPage = false
    /// Sobre la raya de inicio, sin teclado: ella ya deja su aire abajo. Con `l` encima, al esconder el
    /// teclado de Buscar en el libro quedaba una franja vacía bajo el campo (6 dic 2026).
    var overHomeBar = false
    @ViewBuilder let content: Content
    /// Sobre el papel de quien la pone: en Ajustes, el hondo (ronda 12, A6).
    @Environment(\.formPaper) private var paper

    var body: some View {
        content
            // Tope de letra, como lo que flota sobre el libro: con AX5 la barra llenaba media lista.
            .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
            .gutter()
            // Más aire abajo que arriba: con el mismo, el botón quedaba a 8 pt de las pestañas (ronda 6, A18).
            .padding(.top, Theme.Space.s)
            .padding(.bottom, overHomeBar ? Theme.Space.xs : Theme.Space.l)
            .frame(maxWidth: .infinity)
            .background(paper.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) {
                // En su página, de margen a margen, como el texto: llegaba a la orilla (ronda 6, A19).
                if inPage { Hairline().padding(.horizontal, Theme.Space.gutter) } else { Hairline() }
            }
    }
}

/// La acción de un formulario (Reglas, una conexión): su dibujo y su nombre en tinta, como toda acción
/// (regla 1; en verde volvía lo que la auditoría de medios quitó, ronda 5, C1). Apagada sigue
/// viéndose botón, con su dibujo en gris; sin él, «Agregar regla» apagado se leía igual que la pista
/// de un campo vacío (ronda 4, A28). Debajo, `ReasonLine` dice qué falta.
struct FormButton<Label: View>: View {
    let systemImage: String
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: systemImage)
                    .font(.iconMedium)
                    .symbolVariant(isEnabled ? .fill : .none)
                label
                    .font(.bodyStrong)
            }
            .foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        // La raya de abajo empieza donde las de las otras filas, no después del dibujo: iOS la alineaba
        // con el texto y quedaba una raya suelta con otra sangría (ronda 5, A19).
        #if os(iOS)
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        #endif
    }
}

extension FormButton where Label == Text {
    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.init(systemImage: systemImage, action: action) { Text(title) }
    }
}

/// Salida discreta: solo texto en tinta secundaria, centrado. Para «seguir sin
/// hacer nada» bajo opciones que sí importan, sin competir con ellas.
struct QuietButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(isEnabled ? Theme.secondaryInk : Theme.tertiaryInk)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Fila que lleva a otra pantalla o hace algo: título, valor y flecha, con una línea
/// finísima debajo (SD, 26 nov 2026). Con `marked`, un punto verde avisa que hay algo
/// pendiente; con `status`, un punto dice si está conectado (lleno) o no (hueco).
struct LinkRow: View {
    let title: String
    var value: String? = nil
    var marked = false
    /// Su dibujo antes del nombre: un estante guardado lleva el suyo (el mismo de la Mac), así no se
    /// ve igual que «Por revisar» (ronda 3 del Duo, A34).
    var symbol: String? = nil
    var status: Bool? = nil
    var chevron = true
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Una fila apagada se ve apagada (auditoría 5): en Ajustes «Mover…», «Traer de Calibre» y
    /// «Ordenar» seguían en tinta aunque no se podían tocar.
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var markSize = Theme.Size.statusDot
    @ScaledMetric(relativeTo: .body) private var markSlot = Theme.Size.rowMark

    var body: some View {
        // El punto va a la altura del primer renglón del nombre: con la letra más grande, centrado
        // en la fila, caía abajo a la izquierda, entre el nombre y su valor.
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            if marked {
                // Una «X» escondida da el alto del primer renglón: el punto va en su centro, no en
                // la línea de base, donde se leía como un punto final; y crece con la letra (auditoría 3).
                Text(verbatim: "X").hidden()
                    .frame(width: markSize)
                    .overlay { StatusDot(on: true, size: markSize) }
                    // En el lugar del dibujo de un estante: los nombres empiezan igual (ronda 12, A9).
                    .frame(width: typeSize.isAccessibilitySize ? nil : markSlot, alignment: .leading)
                    .accessibilityHidden(true)
            }
            // Con la letra más grande el dibujo se quita: le comía al nombre el ancho de una palabra y
            // «Cortázar» se partía en «Cortáz / ar» (ronda 5, B7). El nombre dice qué es.
            if let symbol, !typeSize.isAccessibilitySize {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.secondaryInk)
                    .frame(width: markSlot, alignment: .leading)
                    .accessibilityHidden(true)
            }
            // Con la letra más grande, un valor largo baja bajo el nombre (antes «Fuent / e  Open…»);
            // una cifra («4 ›») se queda junto al nombre, que usa dos renglones: abajo quedaba sola
            // en su renglón (ronda 3 del Duo, A31).
            AdaptiveStack(spacing: Theme.Space.s, stacks: !LinkRow.isFigure(value)) {
                Text(title).foregroundStyle(isEnabled ? Theme.ink : Theme.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Theme.Space.s) {
                    if let status { StatusDot(on: status) }
                    if let value {
                        Text(value).foregroundStyle(Theme.secondaryInk).monospacedDigit()
                            .lineLimit(typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1)
                    }
                    // Con un valor, la flecha va pegada a él: con la letra más grande el «3» de «Por
                    // revisar» bajaba a su renglón y la flecha se quedaba arriba, lejos (auditoría 4).
                    if chevron, value != nil || status != nil { chevronMark }
                }
            }
            if chevron, value == nil, status == nil { chevronMark }
        }
        .font(.body)
        .frame(minHeight: Theme.Size.row)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }
}

extension LinkRow {
    /// Un valor que es solo una cifra corta («4», «18»): nunca baja de renglón.
    static func isFigure(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        return value.count <= Theme.Size.figureLetters && value.allSatisfy(\.isNumber)
    }

    fileprivate var chevronMark: some View {
        Image(systemName: "chevron.right")
            .font(.footnoteStrong)
            .foregroundStyle(Theme.tertiaryInk)
    }
}

/// Por qué un botón está apagado, a la vista y entero (auditoría 7): en Ajustes de la Mac, dentro
/// del formulario, el porqué de «Traer mi biblioteca de Calibre» se cortaba en un renglón. Baja a
/// los renglones que haga falta, en el iPhone y en la Mac.
struct ReasonLine: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Theme.secondaryInk)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Punto de estado, una sola pieza. Con `on`: lleno en verde (conectado, pendiente) o hueco en gris.
/// Con `health`, el de una fuente: verde lleno, contestó; verde hueco, anda a medias (saturada, sin
/// cuenta, sin descargas); rojo, no contestó; gris hueco, todavía no se sabe. El color nunca va solo:
/// quien lo pone dice el estado en palabras (`words`) para quien lee con VoiceOver.
struct StatusDot: View {
    private let stroke: Color
    private let fill: Color
    private let size: CGFloat

    init(on: Bool, size: CGFloat = Theme.Size.statusDot) {
        stroke = on ? Theme.accent : Theme.secondaryInk
        fill = on ? Theme.accent : .clear
        self.size = size
    }

    /// `nil`: todavía no se sabe.
    init(health: Diagnosis.Health?) {
        switch health {
        case .ok?: stroke = Theme.accent; fill = Theme.accent
        case .degraded?: stroke = Theme.accent; fill = .clear
        case .down?: stroke = Theme.danger; fill = Theme.danger
        case nil: stroke = Theme.secondaryInk; fill = .clear
        }
        size = Theme.Size.statusDot
    }

    var body: some View {
        Circle()
            .strokeBorder(stroke, lineWidth: Theme.Size.statusDotLine)
            .background(Circle().fill(fill))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    static func words(_ health: Diagnosis.Health?) -> String {
        switch health {
        case .ok?: "responde"
        case .degraded?: "responde a medias"
        case .down?: "no responde"
        case nil: "sin comprobar"
        }
    }
}

/// Campo de texto en una fila de libreta: el nombre a la izquierda y lo escrito a la derecha.
struct FieldRow: View {
    let title: String
    let prompt: String
    @Binding var text: String
    /// Una contraseña: lo escrito se oculta (en el mismo campo que los demás).
    var secret = false
    /// Un correo o usuario: iOS lo rellena con tus contraseñas guardadas.
    var username = false
    /// Con la contraseña, el ojo que la enseña un momento.
    @State private var revealed = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, el nombre arriba y el campo abajo (antes empujaba la hoja de lado).
        AdaptiveStack(spacing: Theme.Space.l) {
            Text(title).foregroundStyle(Theme.ink).layoutPriority(1)
            // La pista en el gris que se lee (`tertiaryInk`): la del sistema casi no se veía (A46).
            // Con su fondo de campo: sin él, la pista («Pega tu clave») se leía como el valor de la fila de
            // al lado («Open Library», ronda 6, A49). Lo escrito, en tinta, como en toda ficha.
            Group {
                if secret && !revealed {
                    SecureField(title, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk)).textContentType(.password)
                } else if secret {
                    TextField(title, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk)).textContentType(.password)
                } else if username {
                    TextField(title, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk)).textContentType(.username)
                } else {
                    TextField(title, text: $text, prompt: Text(prompt).foregroundStyle(Theme.tertiaryInk))
                }
            }
                .labelsHidden()
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .padding(.trailing, secret && !text.isEmpty ? Theme.Size.tapTarget : 0)
                .padding(.horizontal, Theme.Space.s)
                .padding(.vertical, Theme.Space.xs)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                .overlay(alignment: .trailing) {
                    if secret && !text.isEmpty {
                        Button { revealed.toggle() } label: {
                            Image(systemName: revealed ? "eye.slash" : "eye").foregroundStyle(Theme.secondaryInk)
                                .frame(width: Theme.Size.tapTarget, height: Theme.Size.tapTarget)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(revealed ? "Ocultar la contraseña" : "Mostrar la contraseña")
                    }
                }
        }
        .font(.body)
        .frame(minHeight: Theme.Size.row)
        // Sin raya propia: vive en un `Form`, que ya pone la suya (con las dos, se veían dos líneas entre filas).
    }
}

/// Un dato que se escribe en un formulario, con su nombre arriba aunque ya tenga valor
/// (UX-3a): en el iPhone el campo del sistema solo enseña la pista y, lleno, no decía qué era.
struct LabeledField: View {
    let label: String
    var prompt: String? = nil
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.secondaryInk)
            TextField(label, text: $text, prompt: Text(prompt ?? "").foregroundStyle(Theme.tertiaryInk))
                .labelsHidden()
                // Son nombres y títulos: el corrector cambiaba «clasico» por «Classico» al dar Intro (prueba del 8 dic).
                .autocorrectionDisabled()
                #if os(macOS)
                // En la Mac un campo sin borde se leía como texto fijo (Reglas).
                .textFieldStyle(.roundedBorder)
                #endif
                .foregroundStyle(Theme.ink)
        }
        .padding(.vertical, Theme.Space.xxs)
    }
}

extension View {
    /// Un renglón que, si no cabe, termina en «…» en vez de cortarse en seco: los campos y
    /// valores de la ficha de la Mac (regla 9, UX-3b).
    /// Lo escrito va en tinta: en la ficha de la Mac los datos y sus pistas («2016 o 2016-05-01»)
    /// salían del mismo gris y una pista se leía como un dato (auditoría 3); la pista es `.fieldPrompt`.
    func oneLine() -> some View {
        lineLimit(1).truncationMode(.tail).foregroundStyle(Theme.ink)
    }
}

extension Text {
    /// La pista de un campo, más callada que lo escrito (ver `oneLine`).
    static func fieldPrompt(_ text: String) -> Text {
        Text(text).foregroundStyle(Theme.tertiaryInk)
    }
}

/// La acción de una pantalla en su barra («Editar», «Guardar la nota», compartir). En el Duo cerrado
/// de pie iOS pone la hora y la cámara en el mismo renglón que la barra, a la derecha: la acción quedaba
/// a media barra, pegada a la hora (ronda 5, A7). Ahí va junto al «atrás», a la izquierda; en los demás
/// iPhone, acostado y en la Mac, a la derecha como siempre.
struct ScreenAction<Label: View>: ToolbarContent {
    @Environment(\.windowLayout) private var window
    @Environment(\.bridgeBelow) private var bridgeBelow
    @Environment(\.panelCovers) private var covered
    /// Mientras escribes (la nota), arriba: abajo va el teclado y la tapaba (ronda 10, C3; como los
    /// paneles, ronda 9, C5).
    var typing = false
    @ViewBuilder var label: Label

    /// A medio abrir, en la franja bajo el pliegue (R2-D7-B), salvo mientras escribes.
    private var below: Bool { !typing && bridgeBelow != nil }

    var body: some ToolbarContent {
        #if os(iOS)
        // Tapada por un panel, la franja no la ofrece; con la hora en la barra, a la izquierda.
        if !(below && covered) {
            ToolbarItem(placement: below ? .bottomBar
                        : window.clockInBar(phoneWidth: Theme.Window.phoneWidth) ? .topBarLeading : .primaryAction) { label }
                .staysInBar()
        }
        #else
        ToolbarItem(placement: .primaryAction) { label }.staysInBar()
        #endif
    }
}

extension ToolbarContent {
    /// Lo que no se va al «…» cuando la barra no alcanza (iOS 27, la prioridad de Apple): la acción de
    /// la pantalla se queda a la vista aunque el nombre largo o el Duo cerrado le quiten lugar.
    @ToolbarContentBuilder
    func staysInBar() -> some ToolbarContent {
        // `visibilityPriority` es del SDK 27: la máquina de GitHub aún trae Xcode 26 y ahí solo compila.
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 26.1, *) {
            visibilityPriority(.high)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// Un botón de texto de la barra («Dejar como está», «Guardar cambios», «Guardar la nota»), en
/// tinta: iOS los pintaba con el verde de la app aunque la pantalla fuera en tinta (regla 1).
struct BarButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, action: action).tint(Theme.ink)
    }
}

/// Una salida de texto de una hoja: lo que dice, si se puede tocar y qué hace.
struct SheetAction {
    let title: String
    var disabled = false
    let action: () -> Void
}

/// Las dos salidas de texto de una hoja: descartar y confirmar («Dejar como está» y «Guardar
/// cambios»). Saltar o no hacer nada no va aquí, porque la segunda sale en la cápsula llena: va en
/// `QuietButton` (ronda 10, C10). Con la letra de siempre van en la barra; con la de
/// accesibilidad (AX1–AX5) iOS guardaba la segunda en su «•••» y la hoja quedaba sin cómo
/// guardar (auditoría 3): la de salir se queda arriba y la otra baja, entera, a `BottomBar`.
struct SheetActions: ViewModifier {
    let leave: SheetAction?
    let confirm: SheetAction?
    @Environment(\.dynamicTypeSize) private var typeSize
    /// El ancho de la hoja: en una angosta (el Duo cerrado, con su franja) no caben los dos.
    @State private var width: CGFloat = 0
    /// En un panel de una página o una hoja del Duo cerrado de pie, la hora va en el renglón de la barra.
    @Environment(\.closePanel) private var panel
    @Environment(\.windowLayout) private var window

    #if os(iOS)
    /// Si los dos botones caben en la barra con el aire que iOS les deja (`Window.barTextSlack`):
    /// si no, iOS escondía el segundo en su «•••» aun con la letra de siempre (en el Duo cerrado,
    /// ronda 0).
    private var fitsInBar: Bool {
        guard let leave, let confirm, width > 0 else { return true }
        let font = UIFont.preferredFont(forTextStyle: .body)
        let titles = [leave.title, confirm.title].map { ($0 as NSString).size(withAttributes: [.font: font]).width }
        var room = width - Theme.Window.barTextSlack
        if panel != nil || window.clockInBar(phoneWidth: Theme.Window.phoneWidth) {
            room -= Theme.Window.barClock
        }
        return titles.reduce(0, +) <= room
    }
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
        let below = typeSize.isAccessibilitySize || !fitsInBar
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .toolbar {
                if let leave {
                    ToolbarItem(placement: .cancellationAction) { BarButton(leave.title, action: leave.action) }
                }
                if let confirm, !below {
                    ToolbarItem(placement: .confirmationAction) {
                        // Lo que confirma pesa más que salir, como en iOS: «Guardar cambios» se leía igual
                        // que «Dejar como está» (ronda 6, A42).
                        if #available(iOS 26.0, *) {
                            // La cápsula llena del color de la acción, con la letra de `PrimaryButton`, como el
                            // «listo» de iOS 26: con la misma cápsula clara que «Dejar como está» solo la letra
                            // los distinguía (ronda 8, A20). Antes de iOS 26 no hay cápsula: va en negrita.
                            // Apagado, la cápsula se aclara: la letra va en gris de texto, que sí se lee
                            // sobre ella; en blanco casi no se veía (ronda 10, A3).
                            Button(action: confirm.action) {
                                Text(confirm.title).foregroundStyle(confirm.disabled ? Theme.secondaryInk : Theme.onAction)
                            }
                            .strongWeight(true)
                            .buttonStyle(.glassProminent)
                            .tint(Theme.action)
                            .disabled(confirm.disabled)
                        } else {
                            BarButton(confirm.title, action: confirm.action)
                                .strongWeight(true)
                                .foregroundStyle(Theme.ink)
                                .disabled(confirm.disabled)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let confirm, below {
                    BottomBar {
                        PrimaryButton(title: confirm.title, fillsWidth: true, action: confirm.action)
                    }
                    .disabled(confirm.disabled)
                }
            }
        #else
        content
            .toolbar {
                if let leave {
                    ToolbarItem(placement: .cancellationAction) { BarButton(leave.title, action: leave.action) }
                }
                if let confirm {
                    ToolbarItem(placement: .confirmationAction) {
                        BarButton(confirm.title, action: confirm.action).disabled(confirm.disabled)
                    }
                }
            }
        #endif
    }
}

extension View {
    /// Las dos salidas de una hoja, a la vista con cualquier letra (ver `SheetActions`).
    func sheetActions(leave: SheetAction?, confirm: SheetAction?) -> some View {
        modifier(SheetActions(leave: leave, confirm: confirm))
    }
}

/// El menú de la barra de una pantalla («Editar»), en tinta como los demás botones de la barra:
/// iOS lo pintaba con el verde de la app (regla 1).
struct BarMenu<Content: View>: View {
    let title: String
    /// Con ícono, la barra muestra el ícono y `title` queda para VoiceOver: una palabra suelta
    /// («Editar») flotaba sobre la portada de la ficha (3 dic 2026).
    var systemImage: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        Menu {
            content
        } label: {
            if let systemImage {
                Image(systemName: systemImage).foregroundStyle(Theme.ink).accessibilityLabel(title)
            } else {
                Text(title).foregroundStyle(Theme.ink)
            }
        }
        .tint(Theme.ink)
    }
}

/// Un interruptor prendido se ve en verde (lo tuyo) aunque la pantalla vaya en tinta: lo usan
/// `.formScreen()` y `.pushedScreen()`, así ningún interruptor elige su color a mano.
struct AccentSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration).tint(Theme.accent)
    }
}

/// Interruptor en una fila de libreta, con el verde del sistema.
struct ToggleRow: View {
    let title: String
    /// Qué hace, en una línea bajo el título: un interruptor no se prende a ciegas.
    var detail: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(title).font(.body).foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(Theme.secondaryInk)
                }
            }
            .padding(.vertical, detail == nil ? 0 : Theme.Space.s)
        }
            .tint(Theme.accent)
            // A la izquierda, como las demás filas: en la Mac la casilla quedaba al centro.
            .frame(maxWidth: .infinity, minHeight: Theme.Size.row, alignment: .leading)
            .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Ayuda bajo una sección: una línea. Lo largo va detrás de «Más» (AJ-2).
struct HelpText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    var more: String? = nil
    /// En letra de cuerpo: la ayuda que es lo primero que hay que entender de la pantalla (Por revisar en la
    /// Mac, revisión 10 dic: en letra chica se perdía).
    var prominent = false
    @State private var expanded = false

    var body: some View {
        Group {
            if let more {
                // «Más» va pegado al final de la línea; toda la ayuda se toca para abrirla.
                Button { withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { expanded.toggle() } } label: {
                    Text("\(Text(expanded ? "\(text) \(more)" : text))\(Text(expanded ? "" : "\u{00A0}Leer\u{00A0}más").foregroundStyle(Theme.ink))")
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.tapTarget, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(expanded ? "" : "Muestra más sobre esto")
            } else {
                Text(text)
            }
        }
        .font(prominent ? .body : .footnote)
        .foregroundStyle(Theme.secondaryInk)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Space.s)
    }
}

/// Elegir entre hojas de muestra que se ven como el resultado (Apariencia, AJ-1):
/// papel claro, papel oscuro o las dos mitades. La elegida lleva un filo verde.
struct PageSwatchPicker<Option: Hashable & Identifiable>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    let tone: (Option) -> PageTone

    var body: some View {
        // Con la letra más grande, una hojita bajo otra: lado a lado se salían de la tarjeta.
        AdaptiveStack(rowAlignment: .top, spacing: Theme.Space.l) {
            ForEach(options) { option in
                let selected = option == selection
                Button { withAnimation(Theme.Motion.unlessReduced(Theme.Motion.select, reduceMotion)) { selection = option } } label: {
                    VStack(spacing: Theme.Space.s) {
                        page(tone(option))
                            .frame(height: Theme.Size.pageSwatch)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                                    .strokeBorder(selected ? Theme.accent : Theme.track,
                                                  lineWidth: selected ? Theme.Size.selection : Theme.Size.hairline)
                            }
                        Text(title(option))
                            .font(selected ? .subheadlineStrong : .subheadline)
                            .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                            // Entera: lado a lado, las hojitas cedían su ancho y salía «Sis-/tema» (Duo
                            // cerrado y acostado con AX5, ronda 1); si no caben enteras, van una bajo otra.
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func page(_ tone: PageTone) -> some View {
        ZStack {
            switch tone {
            case .light: PaperSample(dark: false)
            case .dark: PaperSample(dark: true)
            case .both:
                PaperSample(dark: false)
                PaperSample(dark: true).mask(DiagonalHalf())
            }
        }
    }
}

/// Qué papel enseña una hojita de muestra: el claro, el oscuro o las dos mitades.
enum PageTone { case light, dark, both }

/// Una hojita de papel con tres renglones, en el papel claro o el oscuro sin importar el modo.
private struct PaperSample: View {
    let dark: Bool

    var body: some View {
        let scheme: ColorScheme = dark ? .dark : .light
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ForEach(Theme.Size.swatchLines, id: \.self) { length in
                GeometryReader { proxy in
                    Capsule().fill(Theme.secondaryInk).frame(width: proxy.size.width * length)
                }
                .frame(height: Theme.Size.swatchLine)
            }
        }
        .padding(.horizontal, Theme.Space.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.paper)
        .environment(\.colorScheme, scheme)
    }
}

/// La mitad de abajo a la derecha, partida en diagonal.
private struct DiagonalHalf: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// ED (Fer, 10 dic 2026: «una combinación entre la sugerencia y el lado a lado»): bajo un campo de «Editar
/// datos», lo que traía antes («Antes: …», para volver) y lo que dice internet («Internet: …», para usarlo).
/// Sin cápsulas: renglones de texto con su flecha, como el resto de las acciones secundarias.
struct FieldSuggestions: View {
    /// Lo escrito ahora en el campo.
    let current: String
    /// Lo que tenía el libro al abrir la pantalla.
    let original: String
    /// Lo que dicen las opciones de internet, sin repetir.
    let suggestions: [String]
    let use: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func same(_ a: String, _ b: String) -> Bool {
        // Un acento o una mayúscula cuentan: «Dracula» no es «Drácula».
        a.trimmingCharacters(in: .whitespaces) == b.trimmingCharacters(in: .whitespaces)
    }

    private var offers: [String] {
        var seen: [String] = []
        for value in suggestions where !value.isEmpty && !same(value, current) && !seen.contains(where: { same($0, value) }) {
            seen.append(value)
        }
        return Array(seen.prefix(Theme.Size.fieldSuggestions))
    }

    var body: some View {
        let changed = !same(current, original)
        if changed || !offers.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if changed {
                    line(prefix: "Antes", value: original.isEmpty ? "vacío" : original, symbol: "arrow.uturn.backward") { use(original) }
                }
                ForEach(offers, id: \.self) { value in
                    line(prefix: "Internet", value: value, symbol: "globe") { use(value) }
                }
            }
        }
    }

    private func line(prefix: String, value: String, symbol: String, action: @escaping () -> Void) -> some View {
        FieldAction(prefix: prefix, value: value, symbol: symbol) {
            withAnimation(Theme.Motion.unlessReduced(Theme.Motion.standard, reduceMotion)) { action() }
        }
        .accessibilityLabel(prefix == "Antes" ? "Volver a \(value)" : "Usar \(value), de internet")
    }
}

/// Una acción chica bajo un dato de un formulario («Internet: …», «Antes: …», «Quitar la serie», «Volver a la
/// tuya»): todas con el mismo ícono verde, la misma letra y el mismo aire. Antes convivían dos estilos en un
/// mismo renglón (10 dic 2026).
struct FieldAction: View {
    var prefix: String? = nil
    let value: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                Image(systemName: symbol).foregroundStyle(Theme.accent)
                Group {
                    if let prefix {
                        Text("\(Text("\(prefix): ").foregroundStyle(Theme.secondaryInk))\(Text(value).foregroundStyle(Theme.ink))")
                    } else {
                        Text(value).foregroundStyle(Theme.ink)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .font(.footnote)
            .frame(minHeight: Theme.Size.tapTarget)
            .contentShape(Rectangle())
            // El dedo sigue teniendo `tapTarget`; el hueco de abajo ya no se veía más grande que el de cualquier
            // renglón (10 dic 2026).
            .padding(.vertical, -Theme.Space.fieldActionBleed)
        }
        .buttonStyle(.borderless)
    }
}

extension View {
    /// Un campo con sus sugerencias debajo, en el mismo renglón del formulario (sin raya entre los dos).
    func suggesting(current: String, original: String, suggestions: [String], use: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            self
            FieldSuggestions(current: current, original: original, suggestions: suggestions, use: use)
        }
        // La raya de abajo en la orilla del texto, como en los demás renglones (el ícono de la acción la corría).
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
    }
}
