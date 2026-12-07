import Foundation
import MathEditorCore

/// Calculates a finite polynomial limit in the background and discards stale results.
@MainActor
public final class PolynomialFiniteLimitCoordinator {
    private let scheduler: CalculationScheduler
    public var state: CalculationScheduler.State { scheduler.state }
    public var onStateChange: (@MainActor (CalculationScheduler.State) -> Void)? {
        get { scheduler.onStateChange }
        set { scheduler.onStateChange = newValue }
    }
    public init(timeout: Duration = .seconds(5)) { scheduler = CalculationScheduler(timeout: timeout) }
    public func start(_ snapshot: EditorSnapshot, approaching point: String) {
        scheduler.start { try PolynomialFiniteLimit.evaluate(snapshot, approaching: point) }
    }
    public func cancel() { scheduler.cancel() }
}
