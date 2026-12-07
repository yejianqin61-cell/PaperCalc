import Foundation

/// A bounded, foreground retry operation. The caller owns scheduling, error
/// classification, and persistence of any need to sync after process exit.
public struct HistorySyncRetryRunner: Sendable {
    public enum Failure: Error, Equatable { case invalidConfiguration }
    public struct Result: Equatable, Sendable {
        public let attempts: Int
        public let needsAnotherSync: Bool
    }

    private let coordinator: HistorySyncCoordinator
    private let maxAttempts: Int
    private let retryDelay: Duration
    private let isRetryable: @Sendable (any Error) -> Bool

    public init(coordinator: HistorySyncCoordinator, maxAttempts: Int = 3,
                retryDelay: Duration = .seconds(1),
                isRetryable: @escaping @Sendable (any Error) -> Bool) throws {
        guard (1...16).contains(maxAttempts), retryDelay >= .zero, retryDelay <= .seconds(60) else {
            throw Failure.invalidConfiguration
        }
        self.coordinator = coordinator
        self.maxAttempts = maxAttempts
        self.retryDelay = retryDelay
        self.isRetryable = isRetryable
    }

    public func synchronize() async throws -> Result {
        for attempt in 1...maxAttempts {
            try Task<Never, Never>.checkCancellation()
            do {
                let result = try await coordinator.synchronize()
                if !result.needsAnotherSync || attempt == maxAttempts {
                    return Result(attempts: attempt, needsAnotherSync: result.needsAnotherSync)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                try Task<Never, Never>.checkCancellation()
                guard attempt < maxAttempts, isRetryable(error) else { throw error }
            }
            try await Task.sleep(for: retryDelay)
        }
        // The configured attempt count is never zero.
        throw Failure.invalidConfiguration
    }
}
