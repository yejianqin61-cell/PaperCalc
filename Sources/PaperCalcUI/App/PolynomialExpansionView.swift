#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import Foundation
import MathEditorCore

struct PolynomialExpansionView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = PolynomialExpansionCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot
    let expand: @Sendable (String) async throws -> String

    var body: some View {
        NavigationStack {
            Form {
                Section("多项式展开") {
                    Text("展开打开此页面时计算器中的公式。支持有理系数、最多 16 次的单变量多项式。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false)
                        .accessibilityLabel("待展开公式")
                    switch state {
                    case .idle: Button("展开") { coordinator.start(snapshot, expand: expand) }
                    case .working, .loading:
                        ProgressView("正在展开")
                        Button("取消") { coordinator.cancel() }
                    case let .success(value):
                        Text(value.replacingOccurrences(of: "**", with: "^").replacingOccurrences(of: "*", with: "×"))
                            .textSelection(.enabled).accessibilityIdentifier("expansion-result")
                    case .failure:
                        if (coordinator.failure as? PolynomialExpansionCoordinator.Failure) == .invalidInput {
                            Text("无法展开此公式，请返回计算器检查输入及支持范围。")
                                .foregroundStyle(.red).accessibilityIdentifier("expansion-error")
                        } else {
                            Text("展开计算失败，请重试。")
                                .foregroundStyle(.red).accessibilityIdentifier("expansion-error")
                            Button("重试") { coordinator.start(snapshot, expand: expand) }
                        }
                    case .timedOut:
                        Text("展开超时，请简化公式后重试。")
                            .foregroundStyle(.red).accessibilityIdentifier("expansion-timeout")
                    }
                }
            }
            .navigationTitle("多项式展开")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear {
                coordinator.onStateChange = { state = $0 }
                coordinator.start(snapshot, expand: expand)
            }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
