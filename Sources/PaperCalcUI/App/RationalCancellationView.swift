#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct RationalCancellationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = RationalCancellationCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot

    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(.rationalCancellation, detail: "支持有理系数多项式分式的受限约分及一次分母分式加减；结果保留原分母非零条件。")
                Section("有理式化简") {
                    ToolFormulaPreview(snapshot: displaySnapshot, label: "待化简公式")
                    switch state {
                    case .idle: ToolPrimaryButton("化简") { coordinator.start(snapshot) }
                    case .working, .loading:
                        ProgressView("正在化简")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        ToolResultView(value, label: "结果").accessibilityIdentifier("rational-cancellation-result")
                    case .failure:
                        Text("无法在当前支持范围内化简，请检查分式及分母。")
                            .foregroundStyle(SemanticColors.error).accessibilityIdentifier("rational-cancellation-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(SemanticColors.error).accessibilityIdentifier("rational-cancellation-timeout")
                    }
                }
            }
            .navigationTitle("有理式化简")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 }; coordinator.start(snapshot) }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
