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
                Section("有理式约分") {
                    Text("支持有理系数多项式除以一次多项式且可整除的分式；结果保留原分母的零点限制。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待约分公式")
                    switch state {
                    case .idle: Button("约分") { coordinator.start(snapshot) }
                    case .working, .loading:
                        ProgressView("正在约分")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text(value).textSelection(.enabled).accessibilityIdentifier("rational-cancellation-result")
                    case .failure:
                        Text("无法在当前支持范围内约分，请检查分式及分母。")
                            .foregroundStyle(.red).accessibilityIdentifier("rational-cancellation-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(.red).accessibilityIdentifier("rational-cancellation-timeout")
                    }
                }
            }
            .navigationTitle("有理式约分")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 }; coordinator.start(snapshot) }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
