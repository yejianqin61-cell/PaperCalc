#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct DiagnosticCard: View {
    let message: String
    let isBlocking: Bool
    let canLocate: Bool
    let canFillWithOne: Bool
    let onLocate: () -> Void
    let onFillWithOne: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(message)
                .font(.subheadline)
                .foregroundStyle(isBlocking ? SemanticColors.error : SemanticColors.warning)
                .accessibilityIdentifier("calculation-diagnostic")
            Spacer(minLength: 8)
            Button("定位", action: onLocate)
                .disabled(!canLocate)
                .accessibilityLabel("定位到算式提示位置")
                .accessibilityHint("将光标移动到提示所在位置")
                .accessibilityIdentifier("diagnostic-locate")
            if canFillWithOne {
                Button("填入 1", action: onFillWithOne)
                    .accessibilityHint("在缺少操作数的位置填入 1，可撤销")
                    .accessibilityIdentifier("diagnostic-fill-one")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .card()
    }
}
#endif
