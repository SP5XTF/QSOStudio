import Foundation

/// Kolejka na wywołania systemu audio, które potrafią nie wrócić. Start silnika AVAudioEngine po zniknięciu urządzenia
/// bywa pętlą bez końca wewnątrz macOS (raport Pawła SP5DNA z 30.12): na wątku głównym zawieszał cały program.
/// Tu zadanie, które przekroczy limit, jest porzucane razem ze swoją kolejką, a następne idą na nową.
final class AudioLane: @unchecked Sendable {
    struct TimedOut: Error {}

    private let label: String
    private let lock = NSLock()
    private var queue: DispatchQueue
    private var stuck = 0

    init(label: String) {
        self.label = label
        queue = DispatchQueue(label: label, qos: .userInitiated)
    }

    /// Ile kolejek porzucono - każda może trzymać wątek zajęty do końca pracy programu.
    var stuckCount: Int {
        lock.lock(); defer { lock.unlock() }
        return stuck
    }

    private var current: DispatchQueue {
        lock.lock(); defer { lock.unlock() }
        return queue
    }

    /// Zadanie bez wyniku, w kolejności zgłoszeń.
    func post(after delay: Double = 0, _ work: @escaping @Sendable () -> Void) {
        if delay > 0 { current.asyncAfter(deadline: .now() + delay, execute: work) } else { current.async(execute: work) }
    }

    /// Zadanie z wynikiem. Po `timeout` sekundach rzuca `TimedOut`; zadanie, które jeszcze nie ruszyło, już nie ruszy.
    func run<T: Sendable>(timeout: Double, _ work: @escaping @Sendable () throws -> T) async throws -> T {
        let queue = current
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<T, Error>) in
            let once = Once()
            queue.async {
                guard !once.isDone else { return }
                let result = Result { try work() }
                if once.claim() { continuation.resume(with: result) }
            }
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout) { [self] in
                guard once.claim() else { return }
                abandon(queue)
                continuation.resume(throwing: TimedOut())
            }
        }
    }

    private func abandon(_ old: DispatchQueue) {
        lock.lock(); defer { lock.unlock() }
        guard queue === old else { return }                    // kilka zadań na tej samej kolejce - liczymy raz
        stuck += 1
        queue = DispatchQueue(label: label, qos: .userInitiated)
    }

    /// Wynik albo limit czasu - liczy się to, co przyszło pierwsze.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false

        var isDone: Bool {
            lock.lock(); defer { lock.unlock() }
            return done
        }

        func claim() -> Bool {
            lock.lock(); defer { lock.unlock() }
            if done { return false }
            done = true
            return true
        }
    }
}
