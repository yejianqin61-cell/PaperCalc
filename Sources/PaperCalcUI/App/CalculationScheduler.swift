import Foundation

/// Coordinates background requests. Cancellation is cooperative; generation checks
/// prevent an uncooperative or already-running operation from publishing stale data.
@MainActor
public final class CalculationScheduler {
    public enum State: Equatable, Sendable {
        case idle
        case working
        case loading
        case success(String)
        case failure
        case timedOut
    }

    public private(set) var state: State = .idle {
        didSet { onStateChange?(state) }
    }
    public var onStateChange: (@MainActor (State) -> Void)?
    public private(set) var failure: (any Error)?
    private let loadingDelay: Duration
    private let timeout: Duration
    private var generation: UInt64 = 0
    private var worker: Task<Void, Never>?
    private var loadingTimer: Task<Void, Never>?
    private var timeoutTimer: Task<Void, Never>?

    public init(loadingDelay: Duration = .milliseconds(300), timeout: Duration = .seconds(5)) {
        self.loadingDelay = loadingDelay
        self.timeout = timeout
    }

    public func start(_ operation: @escaping @Sendable () async throws -> String) {
        invalidate()
        failure = nil
        let request = generation
        state = .working
        guard generation == request else { return }
        worker = Task.detached { [weak self] in
            do {
                let value = try await operation()
                await self?.finish(request, result: .success(value))
            } catch {
                await self?.finish(request, result: .failure, error: error)
            }
        }
        loadingTimer = Task { [weak self, loadingDelay] in
            do { try await Task.sleep(for: loadingDelay) } catch { return }
            guard let self, self.generation == request, self.state == .working else { return }
            self.state = .loading
        }
        timeoutTimer = Task { [weak self, timeout] in
            do { try await Task.sleep(for: timeout) } catch { return }
            guard let self, self.generation == request else { return }
            self.invalidate()
            self.state = .timedOut
        }
    }

    public func cancel() {
        invalidate()
        failure = nil
        state = .idle
    }

    private func finish(_ request: UInt64, result: State, error: (any Error)? = nil) {
        guard generation == request else { return }
        // This worker has finished its operation; do not cancel the task that is
        // delivering the result before synchronous observers process it.
        worker = nil
        invalidate()
        failure = error
        state = result
    }

    private func invalidate() {
        generation &+= 1
        worker?.cancel()
        loadingTimer?.cancel()
        timeoutTimer?.cancel()
        worker = nil
        loadingTimer = nil
        timeoutTimer = nil
    }
}
