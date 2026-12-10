import Foundation

/// Trabajo pesado fuera del hilo de la pantalla que sí se detiene al cancelar a quien lo pidió
/// (AU-2, 9 dic 2026). `await Task.detached { … }.value` no pasa la cancelación: el `factsTask`
/// cancelado seguía leyendo el disco de cinco mil libros hasta el final.
public enum OffMain {
    /// Corre `work` aparte; si se cancela la tarea que espera, se cancela también `work`
    /// (que revisa `Task.isCancelled` o `Task.checkCancellation()` donde puede parar).
    public static func run<T: Sendable>(priority: TaskPriority? = nil,
                                        _ work: @escaping @Sendable () async -> T) async -> T {
        let task = Task.detached(priority: priority, operation: work)
        return await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }

    /// Como `run`, pero `work` puede fallar (y fallar con `CancellationError` al cancelarse).
    public static func run<T: Sendable>(priority: TaskPriority? = nil,
                                        _ work: @escaping @Sendable () async throws -> T) async throws -> T {
        let task = Task.detached(priority: priority, operation: work)
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }
}
