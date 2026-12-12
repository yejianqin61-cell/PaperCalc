#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct PolynomialFiniteLimitView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = PolynomialFiniteLimitCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    @State private var point = ""
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot
    let degrees: Bool

    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(.limit, badge: degrees ? "DEG" : "RAD", detail: "支持有理系数多项式、单个多项式分式，以及部分正弦多项式分式。当前角度模式：\(degrees ? "DEG" : "RAD")。")
                Section("有限点极限") {
                    ToolFormulaPreview(snapshot: displaySnapshot, label: "待计算公式")
                    TextField("x 趋近值（整数、小数或分数）", text: Binding(get: { point }, set: {
                        coordinator.cancel(); point = $0
                    })).textFieldStyle(.roundedBorder).accessibilityIdentifier("polynomial-limit-point")
                    ToolPrimaryButton("计算极限") { coordinator.start(snapshot, approaching: point, degrees: degrees) }
                        .accessibilityIdentifier("polynomial-limit-calculate")
                    switch state {
                    case .idle: EmptyView()
                    case .working, .loading:
                        ProgressView("正在计算")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        ToolResultView(value, spoken: "极限 = \(value)", label: "极限").accessibilityIdentifier("polynomial-limit-result")
                    case .failure:
                        Text(coordinator.failureMessage ?? "计算失败，请重试。")
                            .foregroundStyle(SemanticColors.error).accessibilityIdentifier("polynomial-limit-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(SemanticColors.error).accessibilityIdentifier("polynomial-limit-timeout")
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("有限点极限")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 } }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
