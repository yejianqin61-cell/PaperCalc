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
                Section("有限点极限") {
                    Text("支持有理系数多项式、单个多项式分式，以及正弦线性参数与线性分母同时为零的分式。当前角度模式：\(degrees ? "DEG" : "RAD")。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待计算公式")
                    TextField("x 趋近值（整数、小数或分数）", text: Binding(get: { point }, set: {
                        coordinator.cancel(); point = $0
                    })).textFieldStyle(.roundedBorder).accessibilityIdentifier("polynomial-limit-point")
                    Button("计算极限") { coordinator.start(snapshot, approaching: point, degrees: degrees) }
                        .accessibilityIdentifier("polynomial-limit-calculate")
                    switch state {
                    case .idle: EmptyView()
                    case .working, .loading:
                        ProgressView("正在计算")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text("极限 = \(value)").textSelection(.enabled).accessibilityIdentifier("polynomial-limit-result")
                    case .failure:
                        Text(coordinator.failureMessage ?? "计算失败，请重试。")
                            .foregroundStyle(.red).accessibilityIdentifier("polynomial-limit-error")
                    case .timedOut:
                        Text("计算超时，请简化公式。")
                            .foregroundStyle(.red).accessibilityIdentifier("polynomial-limit-timeout")
                    }
                }
            }
            .navigationTitle("有限点极限")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 } }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
