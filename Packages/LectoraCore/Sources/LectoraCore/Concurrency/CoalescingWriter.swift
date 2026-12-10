import Foundation

/// Escribe en segundo plano, de uno en uno y juntando ráfagas (AU-2, 9 dic 2026): cada
/// `setReview` o `setPending` leía, juntaba y reescribía el JSON entero en el hilo de la pantalla.
/// Ahora se anota el trabajo por archivo y, tras `delay` sin otro igual, se corre solo el último
/// (el que ya trae todo lo anterior). Una fila serial (no un `actor`) para que el orden en que se
/// pide sea el orden en que se escribe: dos tareas hacia un actor pueden llegar al revés.
public final class CoalescingWriter: @unchecked Sendable {
    private let queue: DispatchQueue
    private let delay: TimeInterval
    private let lock = NSLock()
    private var jobs: [String: @Sendable () -> Void] = [:]
    /// El orden en que llegaron los archivos: se escriben en ese orden.
    private var order: [String] = []
    private var armed = false

    public init(label: String, delay: TimeInterval) {
        queue = DispatchQueue(label: label, qos: .utility)
        self.delay = delay
    }

    /// Anota el trabajo de `name`; reemplaza el que esperaba para ese mismo archivo.
    public func schedule(_ name: String, _ job: @escaping @Sendable () -> Void) {
        lock.lock()
        if jobs.updateValue(job, forKey: name) == nil { order.append(name) }
        let arm = !armed
        armed = true
        lock.unlock()
        guard arm else { return }
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in self?.drain() }
    }

    /// Escribe ya todo lo que esperaba y vuelve cuando terminó (al irse la app al fondo o cerrarse,
    /// antes de mover el Gabinete). No se llama desde dentro de un trabajo.
    public func flush() {
        queue.sync { drain() }
    }

    /// Hay algo esperando su turno.
    public var hasPending: Bool {
        lock.lock()
        defer { lock.unlock() }
        return !jobs.isEmpty
    }

    private func drain() {
        lock.lock()
        let names = order, now = jobs
        jobs = [:]
        order = []
        armed = false
        lock.unlock()
        for name in names { now[name]?() }
    }
}
