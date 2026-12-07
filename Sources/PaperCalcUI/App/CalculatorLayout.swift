import Foundation

/// Width policy for the optional history sidebar.
public enum CalculatorLayout {
    public static func historySidebarWidth(availableWidth: Double, requested: Bool) -> Double {
        guard requested, availableWidth.isFinite, availableWidth >= 800 else { return 0 }
        return min(320, availableWidth * 0.35)
    }
}
