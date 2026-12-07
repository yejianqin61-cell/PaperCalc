#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct QuadraticFactorizationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = QuadraticFactorizationCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot

    var body: some View {
        NavigationStack {
            Form {
                Section("多项式因式分解") {
                    Text("支持 2 至 16 次有理系数多项式，逐步提取有理根对应的一次因子；根约分后分子绝对值不超过 16、分母不超过 8。另支持 x⁴+4k⁴（k 为 1 至 16 的整数）；剩余因子可能仍可分解。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待分解公式")
                    switch state {
                    case .idle: Button("分解") { coordinator.start(snapshot) }
                    case .working, .loading:
                        ProgressView("正在分解")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text(value).textSelection(.enabled).accessibilityIdentifier("factorization-result")
                    case .failure:
                        Text("无法在当前支持范围内分解，请检查公式及支持范围。")
                            .foregroundStyle(.red).accessibilityIdentifier("factorization-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(.red).accessibilityIdentifier("factorization-timeout")
                    }
                }
            }
            .navigationTitle("因式分解")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 }; coordinator.start(snapshot) }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
