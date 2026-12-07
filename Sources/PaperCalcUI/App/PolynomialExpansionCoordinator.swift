import Foundation
import MathEditorCore

/// Compiles and expands a snapshot off the main actor; stale results are discarded.
@MainActor
public final class PolynomialExpansionCoordinator {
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
            let request = try PolynomialExpansionRequest.compile(snapshot)
            try Task<Never, Never>.checkCancellation()
            return try await expand(request.expression)
        }
    }

    public func cancel() { scheduler.cancel() }
}
