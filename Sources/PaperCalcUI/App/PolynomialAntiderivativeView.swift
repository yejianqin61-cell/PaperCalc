#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct PolynomialAntiderivativeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator = PolynomialAntiderivativeCoordinator()
    @State private var state: CalculationScheduler.State = .idle
    let snapshot: EditorSnapshot
    let displaySnapshot: EditorSnapshot
    let degrees: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("不定积分") {
                    Text("支持单独的 1/x、1/xⁿ（n 为 1 至 16 的整数）、√x、1/√x、分数形式 x^(m/2)（m 为 1 至 15 的奇数）、1/(x²+c) 和 x²/(x²+c)（c 为 1 至 81 的完全平方整数），x/(x²+c)、x³/(x²+c)（c 为 1 至 81 的整数），ln(ax)、xⁿ·ln(ax)（a、n 为 1 至 9 的整数），xⁿ·e^(ax)（n 为 1 至 3、a 为 ±1 至 ±5 的整数），sin²(ax)、cos²(ax)、sin³(ax)、cos³(ax)（a 为 1 至 5 的整数），x√(x²+c)、x/√(x²+c)（c 为 1 至 9 的整数），tanh(ax)（a 为 1 至 5 的整数），√(x+c)（c 为 1 至 9 的整数），1/√(a²−x²)（a 为 1 至 9 的整数），tan²(ax)、1/cos²(ax)，xⁿ·sin(ax)、xⁿ·cos(ax)（n 为 1 至 3、上述 a 为 1 至 5 的整数），1/(x²+a²)² 与 1/(x²−a²)（a 为 1 至 9 的整数），sin(ax)·cos(bx)（可交换顺序）、sin(ax)·sin(bx)、cos(ax)·cos(bx)，e^(ax)·sin(bx)、e^(ax)·cos(bx)（a、b 为 1 至 5 的整数），1/(x·ln(x))，(x+c)/(x²+a²)（a、c 为 1 至 9 的整数），分母可化为 (x+a)² 的倒数（a 为 1 至 9 的整数），分母可化为 (x+a)²+b² 的倒数（a、b 为 1 至 9 的整数），分母可化为 x(x+a) 的倒数（a 为 1 至 9 的整数），分子为分母导数、分母可化为 (x+a)(x+b) 的分式（a、b 为 1 至 5 的整数），以及 √(x²+a²)、√(a²−x²)（a 为 1 至 9 的整数）。另支持有理多项式、e^(ax+b)、sin(ax+b)、cos(ax+b)、sinh(ax+b)、cosh(ax+b) 及这些函数的有理常数乘除、括号分组与加减（a、b 为有理数，除数非零）。1/x 与 1/xⁿ 要求 x ≠ 0，正负区间的积分常数可分别取值；√x 和上述半整数幂的实数定义域为 x ≥ 0，1/√x 与上述含 ln(ax) 的形式要求 x > 0；√(x+c) 的实数定义域为 x ≥ −c。分母为 (x+a)(x+b) 的分式要求 x ≠ −a、−b，各连续区间的积分常数可分别取值；分母为 x(x+a) 的倒数要求 x ≠ 0、−a，各连续区间的积分常数可分别取值；分母为 (x+a)² 的倒数要求 x ≠ −a，两个区间的积分常数可分别取值；1/(x·ln(x)) 要求 x > 0 且 x ≠ 1，两个区间的积分常数可分别取值；√(a²−x²) 要求 −a ≤ x ≤ a，1/√(a²−x²) 要求 −a < x < a；1/(x²−a²) 要求 x ≠ ±a，各区间的积分常数可分别取值。tan²(ax) 和 1/cos²(ax) 要求 cos(ax) ≠ 0，各连续区间的积分常数可分别取值。原函数中 atan 和 asin 使用弧度，不随角度模式改变。C 为任意常数。当前角度模式：\(degrees ? "DEG" : "RAD")。")
                        .font(.caption).foregroundStyle(.secondary)
                    MathEditorView(snapshot: displaySnapshot, fontSize: 26)
                        .frame(height: 90).allowsHitTesting(false).accessibilityLabel("待积分公式")
                    switch state {
                    case .idle: Button("计算") { coordinator.start(snapshot, degrees: degrees) }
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
            .onAppear { coordinator.onStateChange = { state = $0 }; coordinator.start(snapshot, degrees: degrees) }
            .onDisappear { coordinator.cancel(); coordinator.onStateChange = nil }
        }
    }
}
#endif
