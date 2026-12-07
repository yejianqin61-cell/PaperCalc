import Foundation
import MathEditorCore

@MainActor
public final class TrigonometricIdentityCoordinator {
    private let scheduler: CalculationScheduler
    public var state: CalculationScheduler.State { scheduler.state }
    public var onStateChange: (@MainActor (CalculationScheduler.State) -> Void)? {
        get { scheduler.onStateChange }
        set { scheduler.onStateChange = newValue }
    }
    public init(timeout: Duration = .seconds(5)) { scheduler = CalculationScheduler(timeout: timeout) }
    public func start(_ snapshot: EditorSnapshot) {
        scheduler.start {
            do { return try TrigonometricIdentitySimplifier.simplify(snapshot) }
            catch ExactCalculation.Failure.unsupported {
                do { return try ExponentialLogIdentitySimplifier.simplify(snapshot) }
                catch ExactCalculation.Failure.unsupported {
                    do { return try RadicalIdentitySimplifier.simplify(snapshot) }
                    catch ExactCalculation.Failure.unsupported { return try ConstantRadicalSimplifier.simplify(snapshot) }
                }
            }
        }
    }
    public func cancel() { scheduler.cancel() }
}
