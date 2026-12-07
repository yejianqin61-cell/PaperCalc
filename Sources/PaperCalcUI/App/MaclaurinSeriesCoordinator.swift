import Foundation
import MathEditorCore

@MainActor
public final class MaclaurinSeriesCoordinator {
    private let scheduler: CalculationScheduler
    public var state: CalculationScheduler.State { scheduler.state }
    public var onStateChange: (@MainActor (CalculationScheduler.State) -> Void)? {
        get { scheduler.onStateChange }
        set { scheduler.onStateChange = newValue }
    }
    public init(timeout: Duration = .seconds(5)) { scheduler = CalculationScheduler(timeout: timeout) }
    public func start(_ snapshot: EditorSnapshot, order: Int, degrees: Bool) {
        scheduler.start { try MaclaurinSeries.expand(snapshot, order: order, degrees: degrees) }
    }
    public func cancel() { scheduler.cancel() }
}
