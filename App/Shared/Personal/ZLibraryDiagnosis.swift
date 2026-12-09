#if GABINETE_PERSONAL
import Foundation
import LectoraCore

/// De lo que pasó con cada dirección a lo que se le dice a la persona: la causa, qué hacer y un informe que se copia.
enum ZLibraryDiagnosis {
    enum Context { case search, login, file, check }

    /// La causa más probable. Contestar algo raro pesa más que no contestar: si alguien responde, el problema no es la red.
    static func cause(of attempts: [ZLibraryAttempt]) -> Diagnosis.Cause {
        let kinds = attempts.map(\.kind).filter { $0 != .cancelled }
        if kinds.contains(.ok) { return .ok }
        if kinds.isEmpty { return .unreachable }
        if kinds.allSatisfy({ $0 == .offline }) { return .offline }
        let outdated = kinds.contains { kind in
            if case .api(let text) = kind { return text.lowercased().contains("access denied") }
            return kind == .shape
        }
        if outdated { return .formatChanged }
        if kinds.contains(where: { if case .antiBot = $0 { true } else { false } }) { return .antiBot }
        if kinds.contains(where: { if case .busy = $0 { true } else { false } }) { return .busy }
        if kinds.contains(where: { if case .http = $0 { true } else { false } }) || kinds.contains(.notJSON) { return .formatChanged }
        return .unreachable
    }

    static func make(_ cause: Diagnosis.Cause, attempts: [ZLibraryAttempt], hasSession: Bool, quota: ZLibraryQuota? = nil,
                     serverText: String? = nil, now: Date = Date()) -> Diagnosis {
        let source = BookOffer.Source.zlibrary
        let tried = attempts.filter { $0.kind != .cancelled }
        let answered = tried.filter { !$0.wasUnreachable }
        let site = source.title
        let headline: String
        var advice: [String]
        switch cause {
        case .ok:
            let best = tried.first { $0.kind == .ok }
            headline = best.map { "\(site) responde (\($0.host), \(String(format: "%.1f", Double($0.ms) / 1000)) s)." } ?? "\(site) responde."
            advice = []
        case .offline:
            headline = "No hay internet."
            advice = ["Cuando vuelva, busca de nuevo."]
        case .unreachable:
            headline = "No pude llegar a \(site)."
            advice = ["Prueba con los datos del celular o con otro Wi-Fi: si ahí sí funciona, tu red la bloquea.",
                      "Apaga la VPN o el bloqueador de contenido, si usas uno.",
                      "Si nada funciona, sus direcciones cambiaron: busca una actualización de Gabinete."]
        case .antiBot:
            headline = "\(site) pide comprobar que eres una persona. Gabinete no puede hacerlo."
            advice = ["Espera unos 5 minutos y vuelve a intentar.", "Prueba con los datos del celular o sin VPN.",
                      "Mientras tanto, los libros libres siguen disponibles."]
        case .busy:
            headline = "\(site) está saturada."
            advice = ["Gabinete ya reintentó. Prueba de nuevo en un minuto."]
        case .formatChanged:
            headline = "\(site) cambió algo y Gabinete aún no lo entiende."
            advice = ["Copia el informe y mándalo: es lo que permite arreglarlo.", "Busca una actualización de Gabinete."]
        case .sessionExpired:
            headline = "Tu sesión de \(site) ya no sirve."
            advice = ["Vuelve a entrar con tu cuenta."]
        case .badLogin:
            headline = "\(site) no aceptó tu correo o tu contraseña."
            advice = ["Revísalos e intenta de nuevo. Si son correctos, algunas cuentas no pueden entrar desde una app."]
        case .needsAccount:
            headline = "Para bajar este libro necesitas tu cuenta de \(site)."
            advice = ["Conéctala y la descarga sigue sola."]
        case .quotaSpent:
            headline = quota.map { "Llegaste a tu límite de descargas de hoy (\($0.used) de \($0.limit))." } ?? "Ya no te quedan descargas de \(site) hoy."
            advice = ["Se renueva mañana. Lo que ya bajaste sigue en tu Gabinete."]
        case .other:
            headline = serverText.map { "\(site) respondió: «\($0.isolated)»." } ?? "\(site) no pudo con esto."
            advice = ["Intenta de nuevo más tarde."]
        }

        var steps: [Diagnosis.Step] = []
        if cause != .ok || !tried.isEmpty {
            let allOffline = !tried.isEmpty && tried.allSatisfy { $0.kind == .offline }
            steps.append(allOffline ? .init("No hay internet", .failed)
                         : answered.isEmpty && !tried.isEmpty ? .init("No pude confirmar tu conexión", .unknown)
                         : .init("Hay internet", .ok))
        }
        if !tried.isEmpty {
            let worked = tried.filter { $0.kind == .ok }.count
            steps.append(.init("Probé \(tried.count.counted("dirección", "direcciones")); contestaron \(answered.count)",
                               worked > 0 ? .ok : .failed))
        }
        switch cause {
        case .antiBot: steps.append(.init("Las que contestan piden verificar que eres una persona", .failed))
        case .formatChanged: steps.append(.init("Lo que contestan no es lo que Gabinete espera", .failed))
        case .busy: steps.append(.init("Contestan que están saturadas", .failed))
        case .sessionExpired, .badLogin: steps.append(.init("Tu sesión no se aceptó", .failed))
        case .quotaSpent: steps.append(.init("Tu límite de hoy se agotó", .failed))
        default: break
        }
        steps.append(.init(hasSession ? "Tu cuenta está conectada" : "Sin cuenta: se puede buscar, no bajar", hasSession ? .ok : .unknown))

        let details = tried.map(\.line)
        return Diagnosis(source: source, cause: cause, headline: headline, advice: advice, steps: steps, details: details,
                         report: report(cause: cause, attempts: tried, now: now), date: now)
    }

    /// Lo que se copia para mandar: sin correo, sin contraseña, sin sesión.
    static func report(cause: Diagnosis.Cause, attempts: [ZLibraryAttempt], now: Date) -> String {
        let info = Bundle.main.infoDictionary
        let version = (info?["CFBundleShortVersionString"] as? String) ?? "?"
        let build = (info?["CFBundleVersion"] as? String) ?? "?"
        var lines = ["Gabinete · informe de Z-Library",
                     "Fecha: \(now.formatted(.iso8601))",
                     "Causa: \(cause.rawValue)",
                     "Gabinete: \(version) (\(build))",
                     "Sistema: \(ProcessInfo.processInfo.operatingSystemVersionString)",
                     "Direcciones probadas:"]
        lines += attempts.isEmpty ? ["  (ninguna)"] : attempts.map { "  - \($0.line)" }
        return lines.joined(separator: "\n")
    }
}
#endif
