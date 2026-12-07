#if canImport(SwiftUI) && canImport(Charts) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import Foundation
import Charts
import MathEditorCore

public struct GraphDemoSheet: View {
    private let onDismiss: () -> Void
    private let snapshot: EditorSnapshot?
    private let displaySnapshot: EditorSnapshot?
    private let degrees: Bool
    private let comparison: PolynomialGraph?
    private let comparisonFormula: String?
    private let onPin: ((PolynomialGraph, String) -> Void)?

    public init(snapshot: EditorSnapshot? = nil, displaySnapshot: EditorSnapshot? = nil, degrees: Bool = true, comparison: PolynomialGraph? = nil, comparisonFormula: String? = nil, onPin: ((PolynomialGraph, String) -> Void)? = nil, onDismiss: @escaping () -> Void) {
        self.snapshot = snapshot
        self.displaySnapshot = displaySnapshot ?? snapshot
        self.degrees = degrees
        self.comparison = comparison
        self.comparisonFormula = comparisonFormula
        self.onPin = onPin
        self.onDismiss = onDismiss
    }

    public var body: some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            GraphDemoContentView(snapshot: snapshot, displaySnapshot: displaySnapshot, degrees: degrees, comparison: comparison, comparisonFormula: comparisonFormula, onPin: onPin, onDismiss: onDismiss)
        } else {
            GraphUnavailableFallbackView(onDismiss: onDismiss)
        }
    }
}

@available(iOS 18.0, macOS 15.0, *)
private struct GraphDemoContentView: View {
    let onDismiss: () -> Void

    @State private var model: GraphDemoModel
    private let editorFormula: String?
    private let editorUnsupported: Bool
    private let angleLabel: String
    private let comparisonFormula: String?
    private let onPin: ((PolynomialGraph, String) -> Void)?
    @State private var pinnedMessage = false
    @State private var dragBaseViewport: GraphViewport?
    @State private var magnifyBaseViewport: GraphViewport?

    init(snapshot: EditorSnapshot?, displaySnapshot: EditorSnapshot?, degrees: Bool, comparison: PolynomialGraph?, comparisonFormula: String?, onPin: ((PolynomialGraph, String) -> Void)?, onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
        self.onPin = onPin
        self.angleLabel = degrees ? "DEG" : "RAD"
        self.comparisonFormula = comparisonFormula
        let polynomial = snapshot.flatMap { try? PolynomialGraph(snapshot: $0) }
        let trigonometric = snapshot.flatMap { TrigonometricGraph(snapshot: $0, degrees: degrees) }
        var initial = GraphDemoModel(editorPolynomial: polynomial, showingEditorPolynomial: polynomial != nil || trigonometric != nil, editorTrigonometric: trigonometric)
        initial.historyComparison = comparison
        self._model = State(initialValue: initial)
        self.editorFormula = polynomial == nil && trigonometric == nil ? nil : displaySnapshot.map { AbsorbTransition.plainText(for: $0.expression) }
        self.editorUnsupported = snapshot != nil && polynomial == nil && trigonometric == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar

            functionSelector

            formulaBanner

            chartCard

            viewportControlBar

            footnoteBar
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(SemanticColors.screenBg.ignoresSafeArea())
    }

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("函数图像")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(SemanticColors.ink)
                Text(editorUnsupported ? "当前算式暂不支持绘图，可选择示例" : "支持多项式、sin、cos 和有界有理常数或线性参数的 tan")
                    .font(.system(size: 12))
                    .foregroundStyle(SemanticColors.inkSecondary)
            }

            Spacer()

            Button {
                onDismiss()
            } label: {
                Text("返回")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SemanticColors.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(SemanticColors.cellActiveBg)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("close-graph-demo-button")
        }
    }

    private var functionSelector: some View {
        HStack(spacing: 8) {
            if model.editorPolynomial != nil || model.editorTrigonometric != nil {
                Button("当前算式") {
                    dragBaseViewport = nil
                    magnifyBaseViewport = nil
                    model.showingEditorPolynomial = true
                }
                .accessibilityAddTraits(model.showingEditorPolynomial ? .isSelected : [])
                .accessibilityIdentifier("func-editor-polynomial")
            }
            ForEach(DemoFunction.allCases) { fn in
                let isSelected = !model.showingEditorPolynomial && (model.selectedFunction == fn)
                Button {
                    dragBaseViewport = nil
                    magnifyBaseViewport = nil
                    model.selectedFunction = fn
                    model.showingEditorPolynomial = false
                } label: {
                    Text(fn.displayFormula)
                        .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? SemanticColors.accent : SemanticColors.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isSelected ? SemanticColors.cellActiveBg : SemanticColors.editorBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(
                                    isSelected ? SemanticColors.cellActiveLine : SemanticColors.keyBorder.opacity(0.6),
                                    lineWidth: isSelected ? 1.5 : 0.8
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("func-\(fn.rawValue)")
            }
        }
    }

    private var formulaBanner: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(model.showingEditorPolynomial ? "y = \(editorFormula ?? "")" : model.selectedFunction.subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(SemanticColors.ink)
                .accessibilityIdentifier("graph-function-subtitle")

            if model.showingEditorPolynomial && model.editorTrigonometric != nil {
                Text(model.editorTrigonometric?.isUndefinedConstantTangent == true ? "角度模式：\(angleLabel)；正切参数未定义或过近极点，无法绘制。" : model.editorTrigonometric?.isTangent == true ? "角度模式：\(angleLabel)；极点过密或范围过大时不绘制，根可能不全。" : model.editorTrigonometric?.hasNonlinearArgument == true ? "角度模式：\(angleLabel)；非线性参数仅标记部分可验证特征。" : "角度模式：\(angleLabel)；密集或超出范围的根和极值可能不标记。")
                    .font(.caption2)
                    .foregroundStyle(SemanticColors.inkSecondary)
            }

            if model.showingEditorPolynomial && model.editorPolynomial != nil {
                if model.editorPolynomial?.hasHighDegree == true {
                    Text("高次式可能有其他根或极值未标记。")
                        .font(.caption2)
                        .foregroundStyle(SemanticColors.inkSecondary)
                }
                if let polynomial = model.editorPolynomial, let onPin {
                    Button("固定当前曲线") {
                        onPin(polynomial, editorFormula ?? "")
                        pinnedMessage = true
                    }
                    .accessibilityIdentifier("graph-pin-current")
                    if pinnedMessage {
                        Text("已固定；返回编辑下一条算式后再次打开图像。")
                            .font(.caption2)
                            .foregroundStyle(SemanticColors.inkSecondary)
                    }
                }
            }
            if model.showingEditorPolynomial {
                Button(model.showingQuadraticComparison ? "隐藏对照 x²−1" : "叠加对照 x²−1") {
                    model.showingQuadraticComparison.toggle()
                    model.showingHistoryComparison = false
                }
                .accessibilityIdentifier("graph-compare-quadratic")
                if model.historyComparison != nil {
                    Button(model.showingHistoryComparison ? "隐藏对照曲线" : "叠加对照曲线") {
                        model.showingHistoryComparison.toggle()
                        model.showingQuadraticComparison = false
                    }
                    .accessibilityIdentifier("graph-compare-history")
                }
                if model.showingHistoryComparison {
                    Text("对照曲线：\(comparisonFormula ?? "")")
                        .font(.caption2)
                        .foregroundStyle(SemanticColors.inkSecondary)
                }
                if model.showingQuadraticComparison || model.showingHistoryComparison {
                    Text(model.editorTrigonometric != nil ? "三角曲线仅标记部分近似交点；相切或密集交点可能遗漏。" : "高次差式仅标记部分可验证交点；重合、超出范围或无法确认时不标记。")
                        .font(.caption2)
                        .foregroundStyle(SemanticColors.inkSecondary)
                }
            }

            Text(model.viewport.formattedSummary)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(SemanticColors.inkSecondary)
                .accessibilityIdentifier("graph-viewport-summary")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(SemanticColors.editorBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(SemanticColors.keyBorder.opacity(0.45), lineWidth: 0.8)
        )
    }

    private var chartCard: some View {
        let graphModel = model
        let vp = model.viewport
        let domains = model.continuousPlotDomains

        return Chart {
            if vp.xDomain.contains(0.0) {
                RuleMark(x: .value("x0", 0.0))
                    .foregroundStyle(SemanticColors.inkSecondary.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1.0))
            }
            if vp.yDomain.contains(0.0) {
                RuleMark(y: .value("y0", 0.0))
                    .foregroundStyle(SemanticColors.inkSecondary.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1.0))
            }

            if model.showingEditorPolynomial && model.showingQuadraticComparison {
                LinePlot(x: "x", y: "comparison", domain: vp.xDomain) { x in
                    DemoFunction.quadratic.value(at: x)
                }
                .foregroundStyle(SemanticColors.inkSecondary)
                .lineStyle(StrokeStyle(lineWidth: 1.8, dash: [5, 4]))
            }
            if model.showingEditorPolynomial && model.showingHistoryComparison, let history = model.historyComparison {
                LinePlot(x: "x", y: "history", domain: vp.xDomain) { x in
                    history.value(at: x) ?? .nan
                }
                .foregroundStyle(SemanticColors.inkSecondary)
                .lineStyle(StrokeStyle(lineWidth: 1.8, dash: [5, 4]))
            }
            ForEach(Array(model.comparisonIntersections.enumerated()), id: \.offset) { _, point in
                PointMark(x: .value("x", point.x), y: .value("y", point.y))
                    .foregroundStyle(SemanticColors.inkSecondary)
                    .annotation(position: .bottom) {
                        Text("交点 ≈ (\(point.x, specifier: "%.3g"), \(point.y, specifier: "%.3g"))")
                            .font(.caption2)
                    }
            }

            if let intercept = model.editorYIntercept {
                PointMark(x: .value("x", 0), y: .value("y", intercept))
                    .foregroundStyle(SemanticColors.accent)
                    .annotation(position: .bottom) {
                        Text("y 轴交点 ≈ (0, \(intercept, specifier: "%.3g"))")
                            .font(.caption2)
                    }
            }

            ForEach(Array(model.editorFeatures.enumerated()), id: \.offset) { _, feature in
                PointMark(x: .value("x", feature.x), y: .value("y", feature.y))
                    .foregroundStyle(SemanticColors.accent)
                    .annotation(position: .top) {
                        Text("\(feature.kind == .root ? "根" : feature.kind == .minimum ? "极小" : "极大") ≈ (\(feature.x, specifier: "%.3g"), \(feature.y, specifier: "%.3g"))")
                            .font(.caption2)
                    }
            }

            ForEach(Array(domains.enumerated()), id: \.offset) { index, domain in
                LinePlot(x: "x", y: "y\(index)", domain: domain) { [graphModel] x in
                    graphModel.evaluate(at: x)
                }
                .foregroundStyle(SemanticColors.accent)
                .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
            }
        }
        .chartXScale(domain: vp.xMin...vp.xMax)
        .chartYScale(domain: vp.yMin...vp.yMax)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(position: .bottom) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(SemanticColors.cellLine.opacity(0.35))
                AxisTick(stroke: StrokeStyle(lineWidth: 0.6))
                    .foregroundStyle(SemanticColors.inkSecondary)
                AxisValueLabel()
                    .foregroundStyle(SemanticColors.inkSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(SemanticColors.cellLine.opacity(0.35))
                AxisTick(stroke: StrokeStyle(lineWidth: 0.6))
                    .foregroundStyle(SemanticColors.inkSecondary)
                AxisValueLabel()
                    .foregroundStyle(SemanticColors.inkSecondary)
            }
        }
        .chartPlotStyle { plotArea in
            plotArea
                .background(SemanticColors.editorBg)
                .clipped()
        }
        .chartOverlay { proxy in
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("函数图像交互画布")
                .accessibilityIdentifier("graph-gesture-surface")
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            guard magnifyBaseViewport == nil else { return }
                            let base = dragBaseViewport ?? model.viewport
                            if dragBaseViewport == nil {
                                dragBaseViewport = base
                            }
                            model.applyDrag(
                                from: base,
                                translationWidth: Double(value.translation.width),
                                translationHeight: Double(value.translation.height),
                                plotWidth: Double(max(proxy.plotSize.width, 1)),
                                plotHeight: Double(max(proxy.plotSize.height, 1))
                            )
                        }
                        .onEnded { _ in
                            dragBaseViewport = nil
                        }
                )
                .simultaneousGesture(
                    MagnifyGesture(minimumScaleDelta: 0.01)
                        .onChanged { value in
                            let base = magnifyBaseViewport ?? model.viewport
                            if magnifyBaseViewport == nil {
                                magnifyBaseViewport = base
                                dragBaseViewport = nil
                            }
                            model.applyMagnification(
                                from: base,
                                magnification: Double(value.magnification)
                            )
                        }
                        .onEnded { _ in
                            magnifyBaseViewport = nil
                        }
                )
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(SemanticColors.editorBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(SemanticColors.keyBorder.opacity(0.55), lineWidth: 0.8)
        )
    }

    private var viewportControlBar: some View {
        HStack(spacing: 10) {
            Button {
                model.zoomByFactor(1.5)
            } label: {
                controlLabel("放大 +")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("graph-zoom-in-button")

            Button {
                model.zoomByFactor(1.0 / 1.5)
            } label: {
                controlLabel("缩小 −")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("graph-zoom-out-button")

            Button {
                dragBaseViewport = nil
                magnifyBaseViewport = nil
                model.resetViewport()
            } label: {
                controlLabel("重置 [-2, 2]")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("graph-reset-button")
        }
    }

    private func controlLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(SemanticColors.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(SemanticColors.keyFnBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(SemanticColors.keyBorder.opacity(0.6), lineWidth: 0.8)
            )
    }

    private var footnoteBar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("单指拖动平移视口 · 双指捏合或按钮缩放视口")
                .font(.system(size: 12))
                .foregroundStyle(SemanticColors.inkSecondary)

            if ProcessInfo.processInfo.arguments.contains("--ui-diagnostics") {
                Text(model.diagnosticSummary)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(SemanticColors.inkSecondary.opacity(0.65))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("graph-diagnostic")
            }
        }
    }
}

private struct GraphUnavailableFallbackView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("当前系统版本不支持函数图像")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SemanticColors.ink)

            Text("请使用 iOS 18、macOS 15 或更高版本。")
                .font(.system(size: 13))
                .foregroundStyle(SemanticColors.inkSecondary)
                .multilineTextAlignment(.center)

            Button {
                onDismiss()
            } label: {
                Text("返回")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SemanticColors.accent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(SemanticColors.cellActiveBg)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("close-graph-demo-button")
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SemanticColors.screenBg.ignoresSafeArea())
    }
}
#endif
