#if canImport(SwiftUI) && canImport(Charts) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import Foundation
import Charts
import MathEditorCore

public struct GraphSheet: View {
    private let onDismiss: () -> Void
    private let snapshot: EditorSnapshot?
    private let displaySnapshot: EditorSnapshot?
    private let degrees: Bool
    private let comparison: PolynomialGraph?
    private let comparisonFormula: String?
    private let onPin: ((PolynomialGraph, String) -> Void)?
    @State private var isShowingExamples = false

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
        if GraphSource(snapshot: snapshot, degrees: degrees) == .unsupported && !isShowingExamples {
            GraphUnsupportedView(onShowExamples: { isShowingExamples = true }, onDismiss: onDismiss)
        } else if #available(iOS 18.0, macOS 15.0, *) {
            GraphContentView(snapshot: snapshot, displaySnapshot: displaySnapshot, degrees: degrees, comparison: comparison, comparisonFormula: comparisonFormula, onPin: onPin, onDismiss: onDismiss)
        } else {
            GraphUnavailableFallbackView(onDismiss: onDismiss)
        }
    }
}

@available(iOS 18.0, macOS 15.0, *)
private struct GraphContentView: View {
    let onDismiss: () -> Void

    @State private var model: GraphModel
    private let editorFormula: String?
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
        var polynomial: PolynomialGraph?
        var trigonometric: TrigonometricGraph?
        if case let .plottable(foundPolynomial, foundTrigonometric) = GraphSource(snapshot: snapshot, degrees: degrees) {
            polynomial = foundPolynomial
            trigonometric = foundTrigonometric
        }
        var initial = GraphModel(editorPolynomial: polynomial, showingEditorPolynomial: polynomial != nil || trigonometric != nil, editorTrigonometric: trigonometric)
        initial.historyComparison = comparison
        self._model = State(initialValue: initial)
        self.editorFormula = polynomial == nil && trigonometric == nil ? nil : displaySnapshot.map { AbsorbTransition.plainText(for: $0.expression) }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar

            functionSelector
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            chartCard
                .overlay(alignment: .topLeading) { formulaChip }
                .overlay(alignment: .bottomTrailing) { floatingControls }

            if model.showingEditorPolynomial {
                comparisonBar
            }

            if PresentationLaunchOptions(arguments: ProcessInfo.processInfo.arguments).showsUIDiagnostics {
                diagnosticLine
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(SemanticColors.screenBg.ignoresSafeArea())
    }

    private var headerBar: some View {
        ZStack {
            Text("函数图像")
                .font(.headline)
                .foregroundStyle(SemanticColors.ink)

            HStack {
                Button("完成", action: onDismiss)
                    .accessibilityIdentifier("close-graph-demo-button")

                Spacer()

                if model.showingEditorPolynomial, let polynomial = model.editorPolynomial, let onPin {
                    Button(pinnedMessage ? "已固定" : "固定") {
                        onPin(polynomial, editorFormula ?? "")
                        pinnedMessage = true
                    }
                    .accessibilityLabel(pinnedMessage ? "已固定当前曲线" : "固定当前曲线")
                    .accessibilityIdentifier("graph-pin-current")
                }
            }
        }
        .foregroundStyle(SemanticColors.accent)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var functionSelector: some View {
        HStack(spacing: 8) {
            if model.editorPolynomial != nil || model.editorTrigonometric != nil {
                let isSelected = model.showingEditorPolynomial
                Button {
                    dragBaseViewport = nil
                    magnifyBaseViewport = nil
                    model.showingEditorPolynomial = true
                } label: {
                    Text("当前算式")
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? SemanticColors.accent : SemanticColors.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(isSelected ? SemanticColors.cellActiveBg : SemanticColors.editorBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(
                                    isSelected ? SemanticColors.cellActiveLine : SemanticColors.keyBorder.opacity(0.5),
                                    lineWidth: isSelected ? 1.5 : 0.8
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("func-editor-polynomial")
            }
            ForEach(ReferenceCurve.allCases) { fn in
                let isSelected = !model.showingEditorPolynomial && (model.selectedFunction == fn)
                Button {
                    dragBaseViewport = nil
                    magnifyBaseViewport = nil
                    model.selectedFunction = fn
                    model.showingEditorPolynomial = false
                } label: {
                    Text(fn.displayFormula)
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? SemanticColors.accent : SemanticColors.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(isSelected ? SemanticColors.cellActiveBg : SemanticColors.editorBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(
                                    isSelected ? SemanticColors.cellActiveLine : SemanticColors.keyBorder.opacity(0.5),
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

    private var formulaChip: some View {
        let formattedEditorFormula = GraphFormulaFormatter.pretty(editorFormula ?? "")
        return VStack(alignment: .leading, spacing: 3) {
            Text(model.showingEditorPolynomial ? "y = \(formattedEditorFormula)" : model.selectedFunction.subtitle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(SemanticColors.ink)
                .accessibilityIdentifier("graph-function-subtitle")

            ForEach(notes, id: \.self) { note in
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(SemanticColors.inkSecondary)
            }

            Text(model.viewport.formattedSummary)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(SemanticColors.inkSecondary)
                .accessibilityIdentifier("graph-viewport-summary")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(SemanticColors.editorBg.opacity(0.94)))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(SemanticColors.keyBorder.opacity(0.45), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
        .frame(maxWidth: 300, alignment: .leading)
        .padding(10)
        .allowsHitTesting(false)
    }

    private var notes: [String] {
        guard model.showingEditorPolynomial else { return [] }
        var lines: [String] = []
        if let trigonometric = model.editorTrigonometric {
            lines.append(trigonometricNote(trigonometric))
        }
        if model.editorPolynomial?.hasHighDegree == true {
            lines.append("高次式可能有其他根或极值未标记。")
        }
        if model.showingHistoryComparison {
            lines.append("对照曲线：\(comparisonFormula ?? "")")
        }
        if model.showingQuadraticComparison || model.showingHistoryComparison {
            lines.append(model.editorTrigonometric != nil ? "三角曲线仅标记部分近似交点；相切或密集交点可能遗漏。" : "高次差式仅标记部分可验证交点；重合、超出范围或无法确认时不标记。")
        }
        if pinnedMessage {
            lines.append("已固定；返回编辑下一条算式后再次打开图像。")
        }
        return lines
    }

    private func trigonometricNote(_ graph: TrigonometricGraph) -> String {
        if graph.isUndefinedConstantTangent {
            return "角度模式：\(angleLabel)；正切参数未定义或过近极点，无法绘制。"
        }
        if graph.isTangent {
            return "角度模式：\(angleLabel)；极点过密或范围过大时不绘制，根可能不全。"
        }
        if graph.hasNonlinearArgument {
            return "角度模式：\(angleLabel)；非线性参数仅标记部分可验证特征。"
        }
        return "角度模式：\(angleLabel)；密集或超出范围的根和极值可能不标记。"
    }

    private var comparisonBar: some View {
        HStack(spacing: 20) {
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
        }
        .font(.footnote)
        .foregroundStyle(SemanticColors.accent)
        .padding(.vertical, 10)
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
                    ReferenceCurve.quadratic.value(at: x)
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
                    .foregroundStyle(Color.purple)
                    .annotation(position: .bottom, spacing: 6) {
                        annotationBadge("交点 ≈ (\(String(format: "%.3g", point.x)), \(String(format: "%.3g", point.y)))", dotColor: .purple)
                    }
            }

            if let intercept = model.editorYIntercept {
                PointMark(x: .value("x", 0), y: .value("y", intercept))
                    .foregroundStyle(SemanticColors.accent)
                    .annotation(position: .bottom, spacing: 6) {
                        annotationBadge("y 轴交点 ≈ (0, \(String(format: "%.3g", intercept)))", dotColor: SemanticColors.accent)
                    }
            }

            ForEach(Array(model.editorFeatureAnnotations.enumerated()), id: \.offset) { _, feature in
                let placement = GraphAnnotationPlacement.resolve(label: feature.label, x: feature.x, viewport: vp)
                let color = featureColor(for: feature.label)
                PointMark(x: .value("x", feature.x), y: .value("y", feature.y))
                    .foregroundStyle(color)
                    .annotation(
                        position: annotationPosition(for: placement),
                        alignment: annotationAlignment(for: placement),
                        spacing: 6
                    ) {
                        annotationBadge("\(feature.label) ≈ (\(String(format: "%.3g", feature.x)), \(String(format: "%.3g", feature.y)))", dotColor: color)
                    }
            }

            ForEach(Array(domains.enumerated()), id: \.offset) { index, domain in
                LinePlot(x: "x", y: "glow\(index)", domain: domain) { [graphModel] x in
                    graphModel.evaluate(at: x)
                }
                .foregroundStyle(SemanticColors.accent.opacity(0.18))
                .lineStyle(StrokeStyle(lineWidth: 7.5, lineCap: .round, lineJoin: .round))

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
                .accessibilityHint("单指拖动平移，双指捏合缩放")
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
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SemanticColors.editorBg)
    }

    private func annotationPosition(for placement: GraphAnnotationPlacement) -> AnnotationPosition {
        switch (placement.vertical, placement.horizontal) {
        case (.above, .leading): return .topTrailing
        case (.above, .trailing): return .topLeading
        case (.above, .center): return .top
        case (.below, .leading): return .bottomTrailing
        case (.below, .trailing): return .bottomLeading
        case (.below, .center): return .bottom
        }
    }

    private func annotationAlignment(for placement: GraphAnnotationPlacement) -> Alignment {
        switch placement.horizontal {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    private func featureColor(for label: String) -> Color {
        if label.contains("根") { return .green }
        if label.contains("极") { return .orange }
        return SemanticColors.accent
    }

    private func annotationBadge(_ text: String, dotColor: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 5.5, height: 5.5)
            Text(text)
                .font(.caption2.weight(.medium))
                .foregroundStyle(SemanticColors.ink)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(SemanticColors.editorBg.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(dotColor.opacity(0.35), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
        .fixedSize()
    }

    private var floatingControls: some View {
        VStack(spacing: 0) {
            floatingButton("plus", label: "放大") {
                model.zoomByFactor(1.5)
            }
            .accessibilityIdentifier("graph-zoom-in-button")
            Divider()
            floatingButton("minus", label: "缩小") {
                model.zoomByFactor(1.0 / 1.5)
            }
            .accessibilityIdentifier("graph-zoom-out-button")
            Divider()
            floatingButton("arrow.counterclockwise", label: "复位") {
                dragBaseViewport = nil
                magnifyBaseViewport = nil
                model.resetViewport()
            }
            .accessibilityIdentifier("graph-reset-button")
        }
        .frame(width: 44)
        .background(RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(SemanticColors.keyBorder.opacity(0.45), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
        .padding(14)
    }

    private func floatingButton(_ symbolName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbolName)
                .font(.body.weight(.medium))
                .foregroundStyle(SemanticColors.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var diagnosticLine: some View {
        Text(model.diagnosticSummary)
            .font(.caption2.monospacedDigit())
            .foregroundStyle(SemanticColors.inkSecondary.opacity(0.65))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.vertical, 4)
            .accessibilityIdentifier("graph-diagnostic")
    }
}

private struct GraphUnsupportedView: View {
    let onShowExamples: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button("完成", action: onDismiss)
                    .foregroundStyle(SemanticColors.accent)
                    .accessibilityIdentifier("close-graph-demo-button")
                Spacer()
            }

            Spacer()

            Image(systemName: "chart.xyaxis.line")
                .font(.largeTitle)
                .foregroundStyle(SemanticColors.inkSecondary)
                .accessibilityHidden(true)

            Text("这个算式暂时画不出图像")
                .font(.headline)
                .foregroundStyle(SemanticColors.ink)
                .accessibilityIdentifier("graph-unsupported")

            VStack(alignment: .leading, spacing: 8) {
                Text("现在能画：")
                ForEach(GraphSource.supportedKinds, id: \.self) { kind in
                    Label(kind, systemImage: "checkmark")
                }
            }
            .font(.subheadline)
            .foregroundStyle(SemanticColors.inkSecondary)

            Button("看示例曲线", action: onShowExamples)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("graph-show-examples")

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SemanticColors.screenBg.ignoresSafeArea())
    }
}

private struct GraphUnavailableFallbackView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("当前系统版本不支持函数图像")
                .font(.headline)
                .foregroundStyle(SemanticColors.ink)

            Text("请使用 iOS 18、macOS 15 或更高版本。")
                .font(.footnote)
                .foregroundStyle(SemanticColors.inkSecondary)
                .multilineTextAlignment(.center)

            Button {
                onDismiss()
            } label: {
                Text("返回")
                    .font(.subheadline.weight(.semibold))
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
