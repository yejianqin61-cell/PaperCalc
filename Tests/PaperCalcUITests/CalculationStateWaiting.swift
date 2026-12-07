import Foundation

@MainActor
func waitForCalculationState(_ condition: @MainActor @Sendable () -> Bool) async {
    let deadline = ContinuousClock.now + .seconds(2)
    while !condition() && ContinuousClock.now < deadline {
        do {
            try await Task.sleep(for: .milliseconds(5))
        } catch {
            return
        }
    }
}
