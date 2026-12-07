#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct PolynomialAntiderivativeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = PolynomialAntiderivativeCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot

    var body: some View {
        NavigationStack {
            Form {
                Section("不定积分") {
                    Text("支持关于 x 的有理系数多项式（最多 16 次）及 e^(ax+b)（a、b 为有理数）。C 为任意常数。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待积分公式")
                    switch state {
                    case .idle: Button("计算") { coordinator.start(snapshot) }
                    case .working, .loading:
                        ProgressView("正在计算")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text(value).textSelection(.enabled).accessibilityIdentifier("antiderivative-result")
                    case .failure:
                        Text("无法积分，请检查输入及支持范围。")
                            .foregroundStyle(.red).accessibilityIdentifier("antiderivative-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(.red).accessibilityIdentifier("antiderivative-timeout")
                    }
                }
            }
            .navigationTitle("不定积分")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 }; coordinator.start(snapshot) }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
