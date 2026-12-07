#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct TrigonometricIdentityView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = TrigonometricIdentityCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot

    var body: some View {
        NavigationStack {
            Form {
                Section("三角恒等式化简") {
                    Text("支持 sin²(u)+cos²(u) 和 cos(2u)+2sin²(u)，其中 u 是不含除法的一次式。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待化简公式")
                    switch state {
                    case .idle: Button("化简") { coordinator.start(snapshot) }
                    case .working, .loading:
                        ProgressView("正在化简")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text(value).textSelection(.enabled).accessibilityIdentifier("trigonometric-identity-result")
                    case .failure:
                        Text("暂不支持此公式，请检查函数参数和括号。")
                            .foregroundStyle(.red).accessibilityIdentifier("trigonometric-identity-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(.red).accessibilityIdentifier("trigonometric-identity-timeout")
                    }
                }
            }
            .navigationTitle("三角恒等式")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 }; coordinator.start(snapshot) }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
