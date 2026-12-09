import LectoraCore
import SwiftUI

/// El estado de una fuente en un punto: verde lleno, contestó; verde hueco, anda a medias (saturada, sin cuenta, sin
/// descargas); rojo, no contestó; gris hueco, todavía no se sabe. El color nunca va solo: la fuente lleva su nombre
/// y su estado en palabras para quien lee con VoiceOver.
struct HealthDot: View {
    /// `nil`: todavía no se sabe.
    let health: Diagnosis.Health?

    var body: some View {
        Circle()
            .strokeBorder(stroke, lineWidth: Theme.Size.statusDotLine)
            .background(Circle().fill(fill))
            .frame(width: Theme.Size.statusDot, height: Theme.Size.statusDot)
            .accessibilityHidden(true)
    }

    private var stroke: Color {
        switch health {
        case .ok?, .degraded?: Theme.accent
        case .down?: Theme.danger
        case nil: Theme.secondaryInk
        }
    }

    private var fill: Color {
        switch health {
        case .ok?: Theme.accent
        case .down?: Theme.danger
        case .degraded?, nil: .clear
        }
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

/// Las fuentes donde se busca, en una fila: un punto de estado y su nombre. Las que explican su estado se tocan y abren
/// su hoja; si no caben en un renglón, una bajo otra, enteras.
struct SourceStrip: View {
    struct Item: Identifiable {
        let id: String
        let title: String
        let health: Diagnosis.Health?
        /// Lo que pasa al tocarla; `nil` si no tiene hoja de estado.
        var action: (() -> Void)?
    }

    let items: [Item]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.l) { chips }
            VStack(alignment: .leading, spacing: Theme.Space.xxs) { chips }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var chips: some View {
        ForEach(items) { item in
            if let action = item.action {
                Button(action: action) { label(item) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Abre el estado de \(item.title)")
            } else {
                label(item)
            }
        }
    }

    private func label(_ item: Item) -> some View {
        HStack(spacing: Theme.Space.xs) {
            // Sin buscar todavía no hay nada que decir: un punto gris hueco parecía un botón apagado.
            if item.health != nil { HealthDot(health: item.health) }
            Text(item.title).font(.footnote).foregroundStyle(Theme.secondaryInk).lineLimit(1)
            // El color nunca va solo: lo que no anda lo dice con palabras.
            if let health = item.health, health != .ok {
                Text("· " + HealthDot.words(health)).font(.footnote).foregroundStyle(health == .down ? Theme.danger : Theme.secondaryInk)
                    .lineLimit(1)
            }
        }
        .frame(minHeight: Theme.Size.tapTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(HealthDot.words(item.health))")
    }
}

/// Lo que pasó con una fuente que falló, en tres líneas: qué pasó, lo primero que puedes hacer y un enlace a lo demás.
/// Sin cajas rojas: el punto de la fila y las palabras bastan.
struct DiagnosisNote: View {
    let diagnosis: Diagnosis
    /// Abre la hoja de estado de esa fuente.
    var details: (() -> Void)?
    /// Se arregla volviendo a entrar.
    var signIn: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
                HealthDot(health: diagnosis.health)
                Text(diagnosis.headline).font(.subheadlineMedium).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let first = diagnosis.advice.first { ReasonLine(first) }
            HStack(spacing: Theme.Space.l) {
                if diagnosis.needsSignIn, let signIn { TextAction(title: "Volver a entrar", action: signIn) }
                if let details { TextAction(title: "Ver qué pasó", action: details) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
