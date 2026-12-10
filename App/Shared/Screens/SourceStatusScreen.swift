import LectoraCore
import SwiftUI

/// «Estado de Z-Library»: pregunta si la fuente funciona y lo cuenta paso por paso, con lo que puedes hacer y un informe
/// que se copia (sin correo, sin contraseña, sin sesión). Sirve igual para cualquier fuente de la edición personal.
struct SourceStatusScreen: View {
    let source: any PersonalSource
    @State private var diagnosis: Diagnosis?
    @State private var history: [SourceEvent] = []
    @State private var copied = false
    @State private var showsDetails = false
    @State private var checking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let diagnosis {
                    headline(diagnosis)
                    ForEach(Array(diagnosis.steps.enumerated()), id: \.offset) { _, step in stepRow(step) }
                        .padding(.top, Theme.Space.s)
                    if !diagnosis.advice.isEmpty { advice(diagnosis.advice) }
                }
                if checking { LoadingLine(text: "Preguntando a \(source.source.title)…").padding(.top, Theme.Space.l) }
                actions
                if let diagnosis, !diagnosis.details.isEmpty { technical(diagnosis) }
                if !history.isEmpty { past }
            }
            .screenContent()
        }
        .pushedScreen("Estado de \(source.source.title)", sheet: true)
        .task { await run() }
    }

    private func headline(_ diagnosis: Diagnosis) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            StatusDot(health: diagnosis.health)
            Text(diagnosis.headline).font(.rowTitle).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, Theme.Space.l)
        .accessibilityElement(children: .combine)
    }

    private func stepRow(_ step: Diagnosis.Step) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            Image(systemName: step.state == .ok ? "checkmark" : step.state == .failed ? "xmark" : "minus")
                .font(.footnote).foregroundStyle(step.state == .failed ? Theme.danger : Theme.secondaryInk)
                .frame(width: Theme.Size.statusMark)
            Text(step.title).font(.subheadline).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .combine)
    }

    private func advice(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            SectionHeader("Qué puedes hacer")
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                    Text("\(index + 1)").font(.subheadlineMedium).foregroundStyle(Theme.secondaryInk)
                        .frame(width: Theme.Size.statusMark)
                    Text(line).font(.subheadline).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, Theme.Space.xl)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextAction(title: diagnosis == nil ? "Comprobar" : "Reintentar", systemImage: "arrow.clockwise") { Task { await run() } }
                .disabled(checking)
            if let diagnosis, diagnosis.isProblem || !diagnosis.report.isEmpty {
                TextAction(title: copied ? "Informe copiado" : "Copiar informe", systemImage: copied ? "checkmark" : "doc.on.doc") {
                    copy(diagnosis.report)
                }
                HelpText(text: "El informe no lleva tu correo, tu contraseña ni tu sesión: solo direcciones, estados y horas.")
            }
        }
        .padding(.top, Theme.Space.l)
    }

    private func technical(_ diagnosis: Diagnosis) -> some View {
        DisclosureGroup("Detalles técnicos", isExpanded: $showsDetails) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                ForEach(diagnosis.details, id: \.self) { Text($0).font(.footnote).foregroundStyle(Theme.secondaryInk) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Theme.Space.xs)
        }
        .font(.subheadline)
        .tint(Theme.ink)
        .padding(.top, Theme.Space.l)
    }

    private var past: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            SectionHeader("Últimas comprobaciones")
            ForEach(history.reversed()) { event in
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                    Image(systemName: event.ok ? "checkmark" : "xmark").font(.footnote)
                        .foregroundStyle(event.ok ? Theme.secondaryInk : Theme.danger).frame(width: Theme.Size.statusMark)
                    DotLine(parts: [event.date.formatted(.relative(presentation: .named)), event.text])
                        .font(.footnote).foregroundStyle(Theme.secondaryInk)
                }
            }
            HelpText(text: "Guardo esto solo en este aparato.")
        }
        .padding(.top, Theme.Space.xl)
    }

    private func run() async {
        checking = true
        copied = false
        diagnosis = await source.check()
        history = source.history()
        checking = false
    }

    private func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
        copied = true
    }
}
