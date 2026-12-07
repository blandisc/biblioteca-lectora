import Foundation

/// Una espera con tope que de verdad se rinde (P1, 7 dic 2026). Con un grupo de tareas, el tope
/// «gana» pero el grupo igual espera a que termine lo atorado (un WebView que nunca contesta), y
/// la importación se quedaba colgada. Aquí la primera en llegar —la respuesta o el tope— contesta
/// una sola vez, y lo atorado se cancela y se suelta con `onExpire`.
public enum Deadline {
    /// Se acabó el tiempo.
    public struct Expired: Error, Equatable {
        public init() {}
    }

    public static func race<T: Sendable>(
        _ timeout: Duration,
        onExpire: @escaping @Sendable () async -> Void = {},
        _ operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        let once = Once<T>()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                once.set(continuation)
                let timer = Task {
                    try? await Task.sleep(for: timeout)
                    guard !Task.isCancelled else { return }
                    if once.resume(.failure(Expired())) {
                        once.cancelWork()
                        await onExpire()
                    }
                }
                once.setWork(Task {
                    let result: Result<T, Error>
                    do { result = .success(try await operation()) } catch { result = .failure(error) }
                    timer.cancel()
                    _ = once.resume(result)
                })
            }
        } onCancel: {
            if once.resume(.failure(CancellationError())) { once.cancelWork() }
        }
    }

    /// Contesta una sola vez, venga de donde venga.
    private final class Once<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<T, Error>?
        private var pending: Result<T, Error>?
        private var finished = false
        private var work: Task<Void, Never>?

        func set(_ continuation: CheckedContinuation<T, Error>) {
            lock.lock()
            if let pending {
                lock.unlock()
                continuation.resume(with: pending)
                return
            }
            self.continuation = continuation
            lock.unlock()
        }

        func setWork(_ task: Task<Void, Never>) {
            lock.lock()
            let cancelNow = finished
            work = task
            lock.unlock()
            if cancelNow { task.cancel() }
        }

        func cancelWork() {
            lock.lock()
            let task = work
            lock.unlock()
            task?.cancel()
        }

        /// Contesta si nadie lo ha hecho. Devuelve si fue esta la que contestó.
        func resume(_ result: Result<T, Error>) -> Bool {
            lock.lock()
            guard !finished else { lock.unlock(); return false }
            finished = true
            let continuation = continuation
            self.continuation = nil
            if continuation == nil { pending = result }
            lock.unlock()
            continuation?.resume(with: result)
            return true
        }
    }
}

extension Deadline {
    /// Un aviso de vuelta que llega una sola vez: el de verdad o, pasado `timeout`, `fallback`.
    /// Para lo que espera al lector web (pasar la hoja, quitar la foto de encima): si su proceso
    /// murió, el aviso nunca llegaba y la hoja se quedaba trabada (P1, 7 dic 2026).
    @MainActor
    public static func once<T>(after timeout: Duration, fallback: T,
                               _ done: @escaping @MainActor (T) -> Void) -> @MainActor (T) -> Void {
        let state = OnceState<T>(done)
        state.timer = Task { @MainActor [state] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            state.answer(fallback)
        }
        return { value in state.answer(value) }
    }

    @MainActor
    private final class OnceState<T> {
        private var done: (@MainActor (T) -> Void)?
        var timer: Task<Void, Never>?

        init(_ done: @escaping @MainActor (T) -> Void) { self.done = done }

        func answer(_ value: T) {
            guard let done else { return }
            self.done = nil
            timer?.cancel()
            done(value)
        }
    }
}
