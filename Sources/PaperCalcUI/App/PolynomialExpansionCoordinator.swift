import Foundation
import MathEditorCore

/// Compiles and expands a snapshot off the main actor; stale results are discarded.
@MainActor
public final class PolynomialExpansionCoordinator {
    public enum Failure: Error, Equatable { case invalidInput, engineFailure }
    private let scheduler: CalculationScheduler
    public var state: CalculationScheduler.State { scheduler.state }
    public var failure: (any Error)? { scheduler.failure }
    public var onStateChange: (@MainActor (CalculationScheduler.State) -> Void)? {
        get { scheduler.onStateChange }
        set { scheduler.onStateChange = newValue }
    }

    public init(loadingDelay: Duration = .milliseconds(300), timeout: Duration = .seconds(5)) {
        scheduler = CalculationScheduler(loadingDelay: loadingDelay, timeout: timeout)
    }

    public func start(_ snapshot: EditorSnapshot, expand: @escaping @Sendable (String) async throws -> String) {
        scheduler.start {
            let request: PolynomialExpansionRequest
            do { request = try PolynomialExpansionRequest.compile(snapshot) }
            catch is CancellationError { throw CancellationError() }
            catch { throw Failure.invalidInput }
            try Task<Never, Never>.checkCancellation()
            do { return try await expand(request.expression) }
            catch is CancellationError { throw CancellationError() }
            catch { throw Failure.engineFailure }
        }
    }

    public func cancel() { scheduler.cancel() }
}
