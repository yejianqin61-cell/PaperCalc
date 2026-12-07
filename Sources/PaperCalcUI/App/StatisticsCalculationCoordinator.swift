import Foundation

/// Runs statistics off the main actor and rejects obsolete completions.
@MainActor
public final class StatisticsCalculationCoordinator {
    public enum State: Sendable { case idle, working, success(StatisticsModel), timedOut }
    public private(set) var state: State = .idle { didSet { onStateChange?(state) } }
    public var onStateChange: (@MainActor (State) -> Void)?
    private let timeout: Duration
    private var generation: UInt64 = 0
    private var worker: Task<Void, Never>?
    private var timer: Task<Void, Never>?

    public init(timeout: Duration = .seconds(5)) { self.timeout = timeout }
    public func start(_ snapshot: StatisticsModel, operation: @escaping @Sendable (StatisticsModel) async -> StatisticsModel = { snapshot in
        var result = snapshot
        result.calculate()
        return result
    }) {
        invalidate()
        let request = generation
        state = .working
        guard generation == request else { return }
        worker = Task.detached { [weak self] in
            let result = await operation(snapshot)
            await self?.finish(request, result: result)
        }
        timer = Task { [weak self, timeout] in
            do { try await Task.sleep(for: timeout) } catch { return }
            guard let self, self.generation == request else { return }
            self.invalidate()
            self.state = .timedOut
        }
    }
    public func cancel() { invalidate(); state = .idle }
    private func finish(_ request: UInt64, result: StatisticsModel) {
        guard generation == request else { return }
        worker = nil
        invalidate()
        state = .success(result)
    }
    private func invalidate() {
        generation &+= 1
        worker?.cancel(); timer?.cancel()
        worker = nil; timer = nil
    }
}
