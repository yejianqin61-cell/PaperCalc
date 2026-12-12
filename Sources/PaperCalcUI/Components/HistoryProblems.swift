#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct HistoryProblems: View {
    enum Placement {
        case calculator
        case sheet
        case sidebar
    }

    let placement: Placement
    let error: String?
    let needsReadRetry: Bool
    let pendingNotice: String?
    let onRetryRead: () -> Void
    let onRetrySave: () -> Void

    var body: some View {
        if let error {
            if placement == .calculator {
                warning(error).accessibilityIdentifier("history-error")
            } else {
                warning(error)
            }
            if needsReadRetry {
                Button("重试读取历史", action: onRetryRead)
                    .font(.caption)
                    .readRetryIdentifier(placement)
            }
            if let pendingNotice {
                if placement == .calculator {
                    warning(pendingNotice).accessibilityIdentifier("history-pending-notice")
                } else {
                    warning(pendingNotice)
                }
                Button("重试保存历史", action: onRetrySave)
                    .font(.caption)
                    .saveRetryIdentifier(placement)
            }
        }
    }

    private func warning(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SemanticColors.error)
    }
}

private extension View {
    @ViewBuilder
    func readRetryIdentifier(_ placement: HistoryProblems.Placement) -> some View {
        switch placement {
        case .calculator: accessibilityIdentifier("history-retry-read")
        case .sheet: accessibilityIdentifier("history-sheet-retry-read")
        case .sidebar: accessibilityIdentifier("history-sidebar-retry-read")
        }
    }

    @ViewBuilder
    func saveRetryIdentifier(_ placement: HistoryProblems.Placement) -> some View {
        switch placement {
        case .calculator: accessibilityIdentifier("history-retry-save")
        case .sheet: accessibilityIdentifier("history-sheet-retry-save")
        case .sidebar: accessibilityIdentifier("history-sidebar-retry-save")
        }
    }
}
#endif
