import Foundation
import MathEditorCore

/// Calculates a finite polynomial limit in the background and discards stale results.
@MainActor
public final class PolynomialFiniteLimitCoordinator {
    private let scheduler: CalculationScheduler
    public var state: CalculationScheduler.State { scheduler.state }
    public var failureMessage: String? {
        guard state == .failure else { return nil }
        if scheduler.failure as? PolynomialFiniteLimit.Failure == .pole { return "该点不存在有限极限（极点）。" }
        if scheduler.failure as? ExactCalculation.Failure == .outOfRange { return "计算超出精确支持范围。" }
        return "无法计算，请检查公式、趋近值和支持范围。"
    }
    public var onStateChange: (@MainActor (CalculationScheduler.State) -> Void)? {
        get { scheduler.onStateChange }
        set { scheduler.onStateChange = newValue }
    }
    public init(timeout: Duration = .seconds(5)) { scheduler = CalculationScheduler(timeout: timeout) }
    public func start(_ snapshot: EditorSnapshot, approaching point: String, degrees: Bool = false) {
        scheduler.start { try PolynomialFiniteLimit.evaluate(snapshot, approaching: point, degrees: degrees) }
    }
    public func cancel() { scheduler.cancel() }
}
