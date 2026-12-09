import Foundation

/// Por qué una fuente no responde (o que sí responde), dicho para una persona: la causa, qué puede hacer y un informe
/// que se copia sin datos personales. Lo arma cada fuente, que es la que sabe qué falló; la pantalla solo lo enseña.
public struct Diagnosis: Equatable, Sendable, Identifiable {
    public enum Cause: String, Sendable {
        case ok
        case offline
        /// Ninguna dirección contestó (cerradas, certificado vencido, tu red las bloquea).
        case unreachable
        /// El filtro anti-robots pide verificar a una persona. Gabinete no lo resuelve.
        case antiBot
        case busy
        case sessionExpired
        case badLogin
        case needsAccount
        case quotaSpent
        /// Contestó, pero no con lo que Gabinete espera: la fuente cambió su servicio.
        case formatChanged
        case other
    }

    public struct Step: Equatable, Sendable {
        public enum State: String, Sendable { case ok, failed, unknown }
        public let title: String
        public let state: State
        public init(_ title: String, _ state: State) { self.title = title; self.state = state }
    }

    public enum Health: Sendable { case ok, degraded, down }

    public let source: BookOffer.Source
    public let cause: Cause
    /// Una línea: lo que pasó.
    public let headline: String
    /// Qué puede hacer, en orden.
    public let advice: [String]
    public let steps: [Step]
    /// Una línea por dirección probada (los «detalles técnicos»).
    public let details: [String]
    /// Lo que se copia para mandar: direcciones, estados y horas; nunca correo, contraseña ni sesión.
    public let report: String
    public let date: Date

    public var id: String { source.id + "." + cause.rawValue }
    public var isProblem: Bool { cause != .ok }
    /// Se arregla volviendo a entrar.
    public var needsSignIn: Bool { cause == .sessionExpired || cause == .badLogin || cause == .needsAccount }
    public var health: Health {
        switch cause {
        case .ok: .ok
        case .busy, .quotaSpent, .sessionExpired, .needsAccount: .degraded
        default: .down
        }
    }
    /// La línea que va en un aviso corto: lo que pasó y lo primero que se puede hacer.
    public var summary: String { ([headline] + advice.prefix(1)).joined(separator: " ") }

    public init(source: BookOffer.Source, cause: Cause, headline: String, advice: [String] = [], steps: [Step] = [],
                details: [String] = [], report: String = "", date: Date = Date()) {
        self.source = source; self.cause = cause; self.headline = headline; self.advice = advice
        self.steps = steps; self.details = details; self.report = report; self.date = date
    }
}
