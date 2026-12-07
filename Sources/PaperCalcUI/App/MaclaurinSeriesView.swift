#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct MaclaurinSeriesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = MaclaurinSeriesCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    @State private var order = 2
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot
    let degrees: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("零点级数展开") {
                    Text("支持有理多项式、e^(ax+b)、sin(ax) 和 cos(ax)；角度制三角函数还支持 90° 整数倍偏移。结果在 x=0 附近截断。当前角度模式：\(degrees ? "DEG" : "RAD")。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待展开公式")
                    Picker("最高次数", selection: Binding(get: { order }, set: { coordinator.cancel(); order = $0 })) {
                        ForEach(0...16, id: \.self) { Text("\($0) 次").tag($0) }
                    }
                    Button("展开") { coordinator.start(snapshot, order: order, degrees: degrees) }
                        .accessibilityIdentifier("series-calculate")
                    switch state {
                    case .idle: EmptyView()
                    case .working, .loading:
                        ProgressView("正在展开")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text(value).textSelection(.enabled).accessibilityIdentifier("series-result")
                    case .failure:
                        Text("无法展开此公式，请检查输入及支持范围。")
                            .foregroundStyle(.red).accessibilityIdentifier("series-error")
                    case .timedOut:
                        Text("展开超时，请简化公式。")
                            .foregroundStyle(.red).accessibilityIdentifier("series-timeout")
                    }
                }
            }
            .navigationTitle("零点级数")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear { coordinator.onStateChange = { state = $0 } }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
