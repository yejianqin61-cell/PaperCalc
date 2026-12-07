#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import Foundation
import MathEditorCore
import SwiftMath

public struct CalculatorScreen: View {
    @State private var model: CalculatorScreenModel
    #if os(macOS)
    @FocusState private var hardwareKeyboardFocused: Bool
    #endif
    @State private var revision: Int = 0
    @State private var isShowingHistory = false
    @State private var isShowingLinearSystem = false
    @State private var isShowingMatrix = false
    @State private var matrixModel = MatrixCalculatorModel()
    @State private var isShowingVector = false
    @State private var vectorModel = VectorCalculatorModel()
    @State private var isShowingStatistics = false
    @State private var statisticsModel = StatisticsModel()
    @State private var isShowingUnitConversion = false
    @State private var unitConversionModel = UnitConversionModel()
    @State private var isShowingBinomial = false
    @State private var isShowingGeometric = false
    @State private var isShowingExpansion = false
    @State private var expansionSnapshot: EditorSnapshot?
    @State private var expansionDisplaySnapshot: EditorSnapshot?
    @State private var isShowingFactorization = false
    @State private var factorizationSnapshot: EditorSnapshot?
    @State private var factorizationDisplaySnapshot: EditorSnapshot?
    @State private var isShowingTrigonometricIdentity = false
    @State private var trigonometricIdentitySnapshot: EditorSnapshot?
    @State private var trigonometricIdentityDisplaySnapshot: EditorSnapshot?
    @State private var isShowingRationalCancellation = false
    @State private var rationalCancellationSnapshot: EditorSnapshot?
    @State private var rationalCancellationDisplaySnapshot: EditorSnapshot?
    @State private var isShowingPolynomialLimit = false
    @State private var limitSnapshot: EditorSnapshot?
    @State private var limitDisplaySnapshot: EditorSnapshot?
    @State private var limitDegrees = true
    @State private var isShowingSeries = false
    @State private var seriesSnapshot: EditorSnapshot?
    @State private var seriesDisplaySnapshot: EditorSnapshot?
    @State private var seriesDegrees = true
    @State private var isShowingAntiderivative = false
    @State private var antiderivativeSnapshot: EditorSnapshot?
    @State private var antiderivativeDisplaySnapshot: EditorSnapshot?
    @State private var antiderivativeDegrees = true
    private let asynchronousExpansion: (@Sendable (String) async throws -> String)?
    @State private var binomialModel = BinomialModel()
    @State private var geometricModel = GeometricModel()
    @State private var isShowingComplex = false
    @State private var complexModel = ComplexCalculatorModel()
    @State private var isShowingNumericEquation = false
    @State private var numericLowerDraft = ""
    @State private var numericUpperDraft = ""
    @State private var linearSystemModel = LinearSystemModel()
    @State private var historyQuery = ""
    @State private var historyEntries: [CalculationHistoryEntry] = []
    @State private var showHistorySidebar = false
    @State private var loadedHistoryRevision: UInt64 = 0
    @FocusState private var historySearchFocused: Bool
    @State private var isShowingGraphDemo: Bool
    @State private var graphHistoryPolynomial: PolynomialGraph?
    @State private var graphHistoryFormula: String?
    @State private var pinnedGraphPolynomial: PolynomialGraph?
    @State private var pinnedGraphFormula: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var labelHolder = MathLabelHolder()
    @State private var cachedBeforeRect: CGRect = .zero

    public init(enableAnimation: Bool = true, initiallyShowingGraphDemo: Bool = false,
                squareRoot: ((String) throws -> String)? = nil,
                squareRootFraction: ((String, String) throws -> String)? = nil,
                asynchronousSquareRoot: (@Sendable (String, String) async throws -> String)? = nil,
                asynchronousNthRoot: (@Sendable (String, String, Int64) async throws -> String)? = nil,
                asynchronousRatioDecimal: (@Sendable (String, String) async throws -> String)? = nil,
                asynchronousExactIntegerProgram: (@Sendable (String) async throws -> String)? = nil,
                asynchronousDifferentiation: (@Sendable (String, String) async throws -> String)? = nil,
                asynchronousExpansion: (@Sendable (String) async throws -> String)? = nil,
                asynchronousEquationSolver: (@Sendable (String, String) async throws -> [String])? = nil,
                asynchronousApproximateProgram: (@Sendable (String) async throws -> String)? = nil,
                factorial: ((Int) throws -> String)? = nil,
                asynchronousFactorial: (@Sendable (Int) async throws -> String)? = nil,
                asynchronousCombinatorial: (@Sendable (Int, Int, Bool) async throws -> String)? = nil,
                asynchronousTrigonometric: (@Sendable (String, String, String, Bool) async throws -> String)? = nil,
                asynchronousHyperbolic: (@Sendable (String, String, String) async throws -> String)? = nil,
                asynchronousExponential: (@Sendable (Bool, String, String) async throws -> String)? = nil,
                asynchronousRationalPower: (@Sendable (String, String, String, String) async throws -> String)? = nil,
                asynchronousIntegerPower: (@Sendable (String, Int) async throws -> String)? = nil,
                asynchronousLogarithm: (@Sendable (String, String, Bool) async throws -> String)? = nil,
                asynchronousArbitraryLogarithm: (@Sendable (String, String, String, String) async throws -> String)? = nil,
                historyStore: (any CalculationHistoryAccess)? = nil,
                variableStore: CalculationVariableStore? = nil,
                combinatorial: ((Int, Int, Bool) throws -> String)? = nil,
                logarithm: ((String, String, Bool) throws -> String)? = nil,
                arbitraryLogarithm: ((String, String, String, String) throws -> String)? = nil,
                trigonometric: ((String, String, String, Bool) throws -> String)? = nil,
                hyperbolic: ((String, String, String) throws -> String)? = nil,
                exponential: ((Bool, String, String) throws -> String)? = nil) {
        self.asynchronousExpansion = asynchronousExpansion
        self._model = State(initialValue: CalculatorScreenModel(
            enableAnimation: enableAnimation, squareRoot: squareRoot, squareRootFraction: squareRootFraction,
            asynchronousSquareRoot: asynchronousSquareRoot, asynchronousNthRoot: asynchronousNthRoot,
            asynchronousRatioDecimal: asynchronousRatioDecimal,
            asynchronousExactIntegerProgram: asynchronousExactIntegerProgram,
            asynchronousDifferentiation: asynchronousDifferentiation,
            asynchronousEquationSolver: asynchronousEquationSolver,
            asynchronousApproximateProgram: asynchronousApproximateProgram,
            factorial: factorial, asynchronousFactorial: asynchronousFactorial,
            asynchronousCombinatorial: asynchronousCombinatorial, asynchronousTrigonometric: asynchronousTrigonometric,
            asynchronousHyperbolic: asynchronousHyperbolic, asynchronousExponential: asynchronousExponential,
            asynchronousRationalPower: asynchronousRationalPower, asynchronousIntegerPower: asynchronousIntegerPower,
            asynchronousLogarithm: asynchronousLogarithm, asynchronousArbitraryLogarithm: asynchronousArbitraryLogarithm,
            historyStore: historyStore, variableStore: variableStore, precisionDefaults: .standard,
            combinatorial: combinatorial, logarithm: logarithm, arbitraryLogarithm: arbitraryLogarithm,
            trigonometric: trigonometric, hyperbolic: hyperbolic, exponential: exponential
        ))
        self._isShowingGraphDemo = State(initialValue: initiallyShowingGraphDemo)
    }

    public var body: some View {
        let _ = revision
        GeometryReader { proxy in
            let isWide = CalculatorLayout.historySidebarWidth(availableWidth: Double(proxy.size.width), requested: true) > 0
            let sidebarWidth = CGFloat(CalculatorLayout.historySidebarWidth(availableWidth: Double(proxy.size.width), requested: showHistorySidebar))
            HStack(spacing: 0) {
            VStack(spacing: 0) {
                topToolbar(isWide: isWide)
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                editorCard
                    .padding(.horizontal, 10)

                previewRow
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)

                if let result = model.calculationResult {
                    HStack(spacing: 10) {
                        Spacer()
                        if result.count > 32 {
                            ScrollView(.horizontal) {
                                Text(result)
                                    .font(.title3)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .foregroundStyle(SemanticColors.ink)
                                    .accessibilityIdentifier("calculation-result")
                            }
                            .accessibilityIdentifier("calculation-result-scroll")
                        } else {
                            Text(result)
                                .font(.title3)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .foregroundStyle(SemanticColors.ink)
                                .accessibilityIdentifier("calculation-result")
                        }
                        if model.canToggleCalculationFormat {
                            Button(model.isShowingDecimal ? "精确值" : "小数") {
                                model.toggleCalculationFormat()
                            }
                            .accessibilityIdentifier("calculation-format-toggle")
                        }
                    }
                    .padding(.horizontal, 16)
                }

                if model.hasDerivativeResult {
                    if let steps = model.derivativeExplanation {
                        DisclosureGroup("求导详解") {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                    Text("\(index + 1). \(step)")
                                        .font(.caption)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .accessibilityIdentifier("derivative-explanation-steps")
                        }
                        .font(.caption)
                        .padding(.horizontal, 16)
                        .accessibilityIdentifier("derivative-explanation")
                    } else {
                        Text("此题暂不支持详解")
                            .font(.caption)
                            .foregroundStyle(SemanticColors.inkSecondary)
                            .accessibilityIdentifier("derivative-explanation-unavailable")
                    }
                }

                if let steps = model.equationExplanation {
                    DisclosureGroup("解方程详解") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                Text("\(index + 1). \(step)")
                                    .font(.caption)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .accessibilityIdentifier("equation-explanation-steps")
                    }
                    .font(.caption)
                    .padding(.horizontal, 16)
                    .accessibilityIdentifier("equation-explanation")
                }

                if !model.isFormulaTooComplex &&
                    ((try? NumericTrigonometricEquation.compile(model.snapshot, degrees: model.angleUnit == .deg)) != nil ||
                     (try? NumericLogEquation.compile(model.snapshot)) != nil) {
                    Button("区间数值求解") { isShowingNumericEquation = true }
                        .font(.caption)
                        .accessibilityIdentifier("numeric-equation-open")
                }

                if model.isUsingHistoricalVariables {
                    Text("使用历史变量值；编辑公式后使用当前变量")
                        .font(.caption).foregroundStyle(SemanticColors.inkSecondary)
                        .accessibilityIdentifier("history-variable-context")
                }
                if let message = model.variableMessage {
                    Text(message).font(.caption).foregroundStyle(SemanticColors.inkSecondary)
                        .accessibilityIdentifier("variable-message")
                }
                if let error = model.answerError {
                    Text(error).font(.caption).foregroundStyle(.red)
                        .accessibilityIdentifier("answer-error")
                }
                if let error = model.historyError {
                    Text(error).font(.caption).foregroundStyle(.red)
                        .accessibilityIdentifier("history-error")
                    if model.needsHistoryReadRetry {
                        Button("重试读取历史") { retryHistoryRead() }
                            .font(.caption)
                            .accessibilityIdentifier("history-retry-read")
                    }
                    if let notice = model.pendingHistoryNotice {
                        Text(notice).font(.caption).foregroundStyle(.red)
                            .accessibilityIdentifier("history-pending-notice")
                        Button("重试保存历史") { _ = model.retryPendingHistorySaves() }
                            .font(.caption)
                            .accessibilityIdentifier("history-retry-save")
                    }
                }

                Spacer(minLength: 4)

                KeyboardView(
                    onTrackpad: { event in
                        model.handleTrackpad(event, in: labelHolder.label)
                    },
                    onKey: { keyLabel in
                        focusEditor()
                        model.reduceMotion = reduceMotion
                        if keyLabel == "▭/▭" {
                            capturePreAbsorbRectIfNeeded()
                        }
                        model.sendKey(keyLabel)
                        revision &+= 1
                    }
                )
                .frame(height: KeyboardView.totalHeight(forScreenWidth: proxy.size.width - sidebarWidth))
            }
            .frame(width: proxy.size.width - sidebarWidth)
            .frame(maxHeight: .infinity)
            .background(SemanticColors.screenBg.ignoresSafeArea())
                if sidebarWidth > 0 {
                    historySidebar.frame(width: sidebarWidth)
                }
            }
        }
        #if os(macOS)
        .focusable()
        .focused($hardwareKeyboardFocused)
        .onKeyPress(phases: [.down, .repeat]) { press in
            let key: HardwareKeyboardKey
            if press.key == .leftArrow { key = .left }
            else if press.key == .rightArrow { key = .right }
            else if press.key == .delete { key = .backspace }
            else if press.key == .return { key = .enter }
            else { key = .character(press.characters) }
            var modifiers: HardwareKeyboardModifiers = []
            if press.modifiers.contains(.command) { modifiers.insert(.command) }
            if press.modifiers.contains(.shift) { modifiers.insert(.shift) }
            if press.modifiers.contains(.control) { modifiers.insert(.control) }
            if press.modifiers.contains(.option) { modifiers.insert(.option) }
            guard model.sendHardwareKey(key, modifiers: modifiers, isTextInputFocused: historySearchFocused) else { return .ignored }
            revision &+= 1
            return .handled
        }
        #endif
        .sheet(isPresented: $isShowingHistory) {
            NavigationStack {
                List {
                    if let error = model.historyError {
                        Text(error).foregroundStyle(.red)
                        if model.needsHistoryReadRetry {
                            Button("重试读取历史") { retryHistoryRead() }
                                .accessibilityIdentifier("history-sheet-retry-read")
                        }
                    }
                    if historyEntries.isEmpty && model.historyError == nil { Text("暂无历史记录") }
                    ForEach(historyEntries) { entry in
                        Button {
                            model.restoreHistory(entry)
                            isShowingHistory = false
                            revision &+= 1
                        } label: {
                            VStack(alignment: .leading) {
                                Text(entry.formulaText).lineLimit(2)
                                Text(entry.result).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                        .swipeActions {
                            Button("删除", role: .destructive) {
                                if model.deleteHistory(id: entry.id) {
                                    historyEntries.removeAll { $0.id == entry.id }
                                }
                                revision &+= 1
                            }
                            .accessibilityLabel("删除历史记录")
                        }
                    }
                }
                .navigationTitle("历史")
                .searchable(text: $historyQuery, prompt: "搜索公式或结果")
                .onChange(of: historyQuery) { query in historyEntries = model.historySearch(query) }
                .toolbar { Button("完成") { isShowingHistory = false } }
            }
        }
        .sheet(isPresented: $isShowingLinearSystem) {
            LinearSystemView(model: $linearSystemModel) { precision in
                model.setDisplayPrecision(precision)
                revision &+= 1
            }
        }
        .sheet(isPresented: $isShowingMatrix) { MatrixCalculatorView(model: $matrixModel) }
        .sheet(isPresented: $isShowingVector) { VectorCalculatorView(model: $vectorModel) }
        .sheet(isPresented: $isShowingStatistics) { StatisticsView(model: $statisticsModel) }
        .sheet(isPresented: $isShowingExpansion) {
            if let snapshot = expansionSnapshot, let displaySnapshot = expansionDisplaySnapshot, let asynchronousExpansion {
                PolynomialExpansionView(snapshot: snapshot, displaySnapshot: displaySnapshot, expand: asynchronousExpansion)
            }
        }
        .sheet(isPresented: $isShowingFactorization) {
            if let snapshot = factorizationSnapshot, let displaySnapshot = factorizationDisplaySnapshot {
                QuadraticFactorizationView(snapshot: snapshot, displaySnapshot: displaySnapshot)
            }
        }
        .sheet(isPresented: $isShowingTrigonometricIdentity) {
            if let snapshot = trigonometricIdentitySnapshot, let displaySnapshot = trigonometricIdentityDisplaySnapshot {
                TrigonometricIdentityView(snapshot: snapshot, displaySnapshot: displaySnapshot)
            }
        }
        .sheet(isPresented: $isShowingRationalCancellation) {
            if let snapshot = rationalCancellationSnapshot, let displaySnapshot = rationalCancellationDisplaySnapshot {
                RationalCancellationView(snapshot: snapshot, displaySnapshot: displaySnapshot)
            }
        }
        .sheet(isPresented: $isShowingPolynomialLimit) {
            if let snapshot = limitSnapshot, let displaySnapshot = limitDisplaySnapshot {
                PolynomialFiniteLimitView(snapshot: snapshot, displaySnapshot: displaySnapshot, degrees: limitDegrees)
            }
        }
        .sheet(isPresented: $isShowingSeries) {
            if let snapshot = seriesSnapshot, let displaySnapshot = seriesDisplaySnapshot {
                MaclaurinSeriesView(snapshot: snapshot, displaySnapshot: displaySnapshot, degrees: seriesDegrees)
            }
        }
        .sheet(isPresented: $isShowingAntiderivative) {
            if let snapshot = antiderivativeSnapshot, let displaySnapshot = antiderivativeDisplaySnapshot {
                PolynomialAntiderivativeView(snapshot: snapshot, displaySnapshot: displaySnapshot, degrees: antiderivativeDegrees)
            }
        }
        .sheet(isPresented: $isShowingBinomial) {
            BinomialView(model: $binomialModel) { precision in model.setDisplayPrecision(precision); revision &+= 1 }
        }
        .sheet(isPresented: $isShowingGeometric) {
            GeometricView(model: $geometricModel) { precision in model.setDisplayPrecision(precision); revision &+= 1 }
        }
        .sheet(isPresented: $isShowingComplex) { ComplexCalculatorView(model: $complexModel) }
        .sheet(isPresented: $isShowingUnitConversion) {
            UnitConversionView(model: $unitConversionModel) { precision in
                model.setDisplayPrecision(precision)
                revision &+= 1
            }
        }
        .sheet(isPresented: $isShowingNumericEquation) {
            if !model.isFormulaTooComplex, let equation = try? NumericTrigonometricEquation.compile(model.snapshot, degrees: model.angleUnit == .deg) {
                NumericSineEquationView(equation: equation, lowerDraft: $numericLowerDraft, upperDraft: $numericUpperDraft)
            } else if !model.isFormulaTooComplex, let equation = try? NumericLogEquation.compile(model.snapshot) {
                NumericLogEquationView(equation: equation, lowerDraft: $numericLowerDraft, upperDraft: $numericUpperDraft)
            }
        }
        .onAppear {
            model.onStateChange = {
                if (showHistorySidebar || isShowingHistory) && loadedHistoryRevision != model.historyRevision {
                    historyEntries = model.historySearch(historyQuery)
                    loadedHistoryRevision = model.historyRevision
                }
                revision &+= 1
            }
            #if os(macOS)
            hardwareKeyboardFocused = true
            #endif
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $isShowingGraphDemo) {
            GraphDemoSheet(snapshot: model.graphSnapshot, displaySnapshot: model.snapshot, degrees: model.angleUnit == .deg, comparison: graphHistoryPolynomial, comparisonFormula: graphHistoryFormula, onPin: { polynomial, formula in
                pinnedGraphPolynomial = polynomial
                pinnedGraphFormula = formula
            }) {
                isShowingGraphDemo = false
            }
            .preferredColorScheme(colorScheme == .dark ? .dark : nil)
        }
        #elseif canImport(Charts)
        .sheet(isPresented: $isShowingGraphDemo) {
            GraphDemoSheet(snapshot: model.graphSnapshot, displaySnapshot: model.snapshot, degrees: model.angleUnit == .deg, comparison: graphHistoryPolynomial, comparisonFormula: graphHistoryFormula, onPin: { polynomial, formula in
                pinnedGraphPolynomial = polynomial
                pinnedGraphFormula = formula
            }) {
                isShowingGraphDemo = false
            }
            .frame(minWidth: 420, minHeight: 560)
        }
        #endif
    }

    private func topToolbar(isWide: Bool) -> some View {
        HStack(spacing: 8) {
            AngleUnitButton(angleUnit: model.angleUnit) {
                model.toggleAngleUnit()
            }

            Button("方程组") {
                linearSystemModel.setDisplayPrecision(model.displayPrecision)
                isShowingLinearSystem = true
            }
                .font(.system(size: 12))
                .accessibilityIdentifier("linear-system-open")

            Menu {
                Button("矩阵") { isShowingMatrix = true }
                    .accessibilityIdentifier("matrix-open")
                Button("向量") { isShowingVector = true }
                    .accessibilityIdentifier("vector-open")
                Button("统计") { isShowingStatistics = true }
                    .accessibilityIdentifier("statistics-open")
                Button("单位换算") { unitConversionModel.setDisplayPrecision(model.displayPrecision); isShowingUnitConversion = true }
                    .accessibilityIdentifier("unit-open")
                Button("二项分布") { binomialModel.setDisplayPrecision(model.displayPrecision); isShowingBinomial = true }
                    .accessibilityIdentifier("binomial-open")
                Button("几何分布") { geometricModel.setDisplayPrecision(model.displayPrecision); isShowingGeometric = true }
                    .accessibilityIdentifier("geometric-open")
                if asynchronousExpansion != nil {
                    Button("多项式展开") {
                        expansionSnapshot = model.graphSnapshot
                        expansionDisplaySnapshot = model.snapshot
                        isShowingExpansion = true
                    }
                    .disabled(model.isFormulaTooComplex)
                    .accessibilityIdentifier("expansion-open")
                }
                Button("因式分解") {
                    factorizationSnapshot = model.graphSnapshot
                    factorizationDisplaySnapshot = model.snapshot
                    isShowingFactorization = true
                }
                .disabled(model.isFormulaTooComplex)
                .accessibilityIdentifier("factorization-open")
                Button("恒等式化简") {
                    trigonometricIdentitySnapshot = model.graphSnapshot
                    trigonometricIdentityDisplaySnapshot = model.snapshot
                    isShowingTrigonometricIdentity = true
                }
                .disabled(model.isFormulaTooComplex)
                .accessibilityIdentifier("trigonometric-identity-open")
                Button("有理式化简") {
                    rationalCancellationSnapshot = model.graphSnapshot
                    rationalCancellationDisplaySnapshot = model.snapshot
                    isShowingRationalCancellation = true
                }
                .disabled(model.isFormulaTooComplex)
                .accessibilityIdentifier("rational-cancellation-open")
                Button("有限点极限") {
                    limitSnapshot = model.graphSnapshot
                    limitDisplaySnapshot = model.snapshot
                    limitDegrees = model.angleUnit == .deg
                    isShowingPolynomialLimit = true
                }
                .disabled(model.isFormulaTooComplex)
                .accessibilityIdentifier("polynomial-limit-open")
                Button("零点级数") {
                    seriesSnapshot = model.graphSnapshot
                    seriesDisplaySnapshot = model.snapshot
                    seriesDegrees = model.angleUnit == .deg
                    isShowingSeries = true
                }
                .disabled(model.isFormulaTooComplex)
                .accessibilityIdentifier("series-open")
                Button("不定积分") {
                    antiderivativeSnapshot = model.graphSnapshot
                    antiderivativeDisplaySnapshot = model.snapshot
                    antiderivativeDegrees = model.angleUnit == .deg
                    isShowingAntiderivative = true
                }
                .disabled(model.isFormulaTooComplex)
                .accessibilityIdentifier("antiderivative-open")
                Button("复数") { isShowingComplex = true }
                    .accessibilityIdentifier("complex-open")
            } label: {
                Text("工具").font(.system(size: 12))
            }
            .accessibilityIdentifier("advanced-tools-open")

            Button {
                let comparison = model.latestGraphComparison()
                graphHistoryPolynomial = pinnedGraphPolynomial ?? comparison?.polynomial
                graphHistoryFormula = pinnedGraphPolynomial == nil ? comparison?.formula : pinnedGraphFormula
                isShowingGraphDemo = true
            } label: {
                Text("函数图像")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SemanticColors.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(SemanticColors.cellActiveBg)
                    )
            }
            .buttonStyle(.plain)
            .disabled(model.isFormulaTooComplex)
            .accessibilityIdentifier("open-graph-demo-button")

            Menu {
                precisionOptions(10...20)
                Menu("21–30 位") {
                    precisionOptions(21...30)
                }
            } label: {
                Text("\(model.displayPrecision) 位")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SemanticColors.accent)
            }
            .accessibilityLabel("显示精度")
            .accessibilityValue("\(model.displayPrecision) 位有效数字")
            .accessibilityIdentifier("calculation-precision")

            Spacer()

            Button("↶") { model.sendKey("↶") }
                .accessibilityLabel("撤销")
            Button("↷") { model.sendKey("↷") }
                .accessibilityLabel("重做")
            Button("历史") {
                historyQuery = ""
                historyEntries = model.historySearch("")
                loadedHistoryRevision = model.historyRevision
                if isWide {
                    showHistorySidebar.toggle()
                    if !showHistorySidebar { focusEditor() }
                } else {
                    showHistorySidebar = false
                    isShowingHistory = true
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(SemanticColors.inkSecondary)
            .accessibilityIdentifier("history-open")
        }
    }

    private func precisionOptions(_ range: ClosedRange<Int>) -> some View {
        ForEach(range, id: \.self) { precision in
            Button("\(precision) 位") {
                model.setDisplayPrecision(precision)
            }
        }
    }

    private var historySidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("历史").font(.headline)
                Spacer()
                Button("关闭") { showHistorySidebar = false; focusEditor() }
                    .accessibilityIdentifier("history-sidebar-close")
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            TextField("搜索公式或结果", text: $historyQuery)
                .textFieldStyle(.roundedBorder)
                .focused($historySearchFocused)
                .padding(.horizontal, 12)
                .accessibilityIdentifier("history-sidebar-search")
            if let error = model.historyError {
                Text(error).font(.caption).foregroundStyle(.red).padding(.horizontal, 12)
                if model.needsHistoryReadRetry {
                    Button("重试读取历史") { retryHistoryRead() }
                        .padding(.horizontal, 12)
                        .accessibilityIdentifier("history-sidebar-retry-read")
                }
            }
            List {
                if historyEntries.isEmpty && model.historyError == nil { Text("暂无历史记录") }
                ForEach(historyEntries) { entry in
                    Button {
                        model.restoreHistory(entry)
                        focusEditor()
                        revision &+= 1
                    } label: {
                        VStack(alignment: .leading) {
                            Text(entry.formulaText).lineLimit(2)
                            Text(entry.result).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .swipeActions {
                        Button("删除", role: .destructive) {
                            if model.deleteHistory(id: entry.id) {
                                historyEntries.removeAll { $0.id == entry.id }
                            }
                        }
                        .accessibilityLabel("删除历史记录")
                    }
                }
            }
        }
        .background(SemanticColors.screenBg)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history-sidebar")
        .onChange(of: historyQuery) { _, query in
            historyEntries = model.historySearch(query)
            loadedHistoryRevision = model.historyRevision
        }
    }

    private func retryHistoryRead() {
        _ = model.refreshExternalHistory()
        historyEntries = model.historySearch(historyQuery)
        loadedHistoryRevision = model.historyRevision
        revision &+= 1
    }

    private var editorCard: some View {
        let displayed = displayedSnapshotAndOverlay()
        return MathEditorView(
            snapshot: displayed.snapshot,
            selection: FormulaValidator.isWithinComplexityLimits(displayed.snapshot) && displayed.snapshot == model.snapshot ? model.editor.selection : nil,
            fontSize: 34,
            formulaOpacity: displayed.opacity,
            absorbOverlay: displayed.overlay,
            labelHolder: labelHolder,
            onSelectCursor: { cursor in
                focusEditor()
                _ = model.moveCursor(to: cursor)
            },
            onSelectRange: { anchor, focus in
                focusEditor()
                _ = model.select(from: anchor, to: focus)
            },
            onAccessibilityMove: { delta in
                _ = model.moveCursorByAccessibilityStep(delta)
            }
        )
        .frame(height: 170)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(SemanticColors.keyBorder.opacity(0.45), lineWidth: 0.8)
        )
    }

    private func focusEditor() {
        historySearchFocused = false
        #if os(macOS)
        hardwareKeyboardFocused = true
        #endif
    }

    private var previewRow: some View {
        HStack {
            if ProcessInfo.processInfo.arguments.contains("--ui-diagnostics") {
                Text(diagnosticSummary(for: model.snapshot))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(SemanticColors.inkSecondary.opacity(0.01))
                    .accessibilityIdentifier("formula-diagnostic")
                Text(model.isTrackpadActive ? "trackpad" : "keys")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(SemanticColors.inkSecondary.opacity(0.01))
                    .accessibilityIdentifier("trackpad-diagnostic")
            }
            Spacer()
            if let diagnostic = model.diagnostics.first {
                Text(diagnostic.message).font(.caption).foregroundStyle(diagnostic.blocksCalculation ? .red : .orange)
                    .accessibilityIdentifier("calculation-diagnostic")
                Button("定位") { model.locateFirstDiagnostic(); focusEditor() }
                    .font(.caption)
                    .disabled(diagnostic.kind == .tooComplex)
                    .accessibilityLabel("定位到算式提示位置")
                    .accessibilityHint("将光标移动到提示所在位置")
                    .accessibilityIdentifier("diagnostic-locate")
                if model.canFillMissingOperandWithOne {
                    Button("填入 1") { model.fillMissingOperandWithOne(); focusEditor() }
                        .font(.caption)
                        .accessibilityHint("在缺少操作数的位置填入 1，可撤销")
                        .accessibilityIdentifier("diagnostic-fill-one")
                }
            }
            if model.diagnostics.first?.blocksCalculation == true {
                EmptyView()
            } else if model.isCalculationLoading {
                ProgressView().controlSize(.small).accessibilityLabel("正在计算")
                Button("取消") { model.cancelCalculation() }
                    .font(.system(size: 14))
                    .accessibilityIdentifier("calculation-cancel")
            } else if model.calculationResult == nil, let preview = model.calculationPreview {
                Text(preview)
                    .font(.system(size: 14))
                    .foregroundStyle(SemanticColors.inkSecondary)
                    .accessibilityIdentifier("calculation-preview")
            } else {
                Text(previewHint(for: model.snapshot))
                    .font(.system(size: 14))
                    .foregroundStyle(SemanticColors.inkSecondary)
                    .accessibilityIdentifier("formula-preview")
            }
        }
        .frame(height: 22)
    }

    private func capturePreAbsorbRectIfNeeded() {
        let snap = model.snapshot
        guard FormulaValidator.isWithinComplexityLimits(snap), let label = labelHolder.label else {
            cachedBeforeRect = .zero
            return
        }
        var previewEditor = model.editor
        previewEditor.input("fraction")
        guard let transition = AbsorbTransition.detect(before: snap, after: previewEditor.snapshot) else {
            cachedBeforeRect = .zero
            return
        }
        let converted = SnapshotToMathList.convert(snap)
        cachedBeforeRect = CellOverlayModel.atomSliceRect(
            inCellPath: transition.parentCellPath,
            atomRange: transition.absorbedRange,
            converted: converted,
            in: label
        ) ?? .zero
    }

    private func displayedSnapshotAndOverlay() -> (snapshot: EditorSnapshot, opacity: Double, overlay: AbsorbVisualOverlay?) {
        guard FormulaValidator.isWithinComplexityLimits(model.snapshot) else { return (model.snapshot, 1.0, nil) }
        switch model.animator.stage {
        case .idle:
            return (model.snapshot, 1.0, nil)

        case let .flash(transition):
            let flashRect = cachedBeforeRect == .zero
                ? CGRect(x: 16, y: 65, width: 24, height: 34)
                : cachedBeforeRect
            return (transition.beforeSnapshot, 1.0, AbsorbVisualOverlay(phase: .flash(rect: flashRect)))

        case let .fly(transition, progress):
            if reduceMotion {
                return (transition.afterSnapshot, 1.0, nil)
            }
            let startRect = cachedBeforeRect == .zero
                ? CGRect(x: 16, y: 65, width: 24, height: 34)
                : cachedBeforeRect
            var endRect = CGRect(x: startRect.minX + 6, y: startRect.minY - 20, width: startRect.width, height: startRect.height * 0.8)
            if let label = labelHolder.label {
                let afterConverted = SnapshotToMathList.convert(transition.afterSnapshot)
                let resolved = CellOverlayModel.resolve(converted: afterConverted, snapshot: transition.afterSnapshot, in: label)
                if let numCell = resolved.cell(at: transition.numeratorCellPath) {
                    endRect = numCell.rawRect
                }
            }
            let current = CGRect(
                x: startRect.minX + (endRect.minX - startRect.minX) * progress,
                y: startRect.minY + (endRect.minY - startRect.minY) * progress,
                width: startRect.width + (endRect.width - startRect.width) * progress,
                height: startRect.height + (endRect.height - startRect.height) * progress
            )
            return (
                transition.afterSnapshot,
                max(0.25, progress),
                AbsorbVisualOverlay(
                    phase: .fly(
                        currentRect: current,
                        text: transition.absorbedDisplayText,
                        fractionOpacity: progress
                    )
                )
            )
        }
    }

    private func diagnosticSummary(for snapshot: EditorSnapshot) -> String {
        guard FormulaValidator.isWithinComplexityLimits(snapshot) else { return "formula-too-complex" }
        let latex = SnapshotToMathList.convert(snapshot).mathList
        let str = MTMathListBuilder.mathListToString(latex)
        let cursorDesc = snapshot.cursor.path.map { "\($0.atom):\($0.slot.rawValue)" }.joined(separator: "/")
        return "latex=\(str)|cursor=\(cursorDesc)@\(snapshot.cursor.position)"
    }

    private func previewHint(for snapshot: EditorSnapshot) -> String {
        guard !snapshot.expression.isEmpty else { return "" }
        guard FormulaValidator.isWithinComplexityLimits(snapshot) else { return "算式过于复杂" }
        let converted = SnapshotToMathList.convert(snapshot)
        return MTMathListBuilder.mathListToString(converted.mathList)
    }
}

#Preview("PaperCalc Prototype") {
    CalculatorScreen()
}
#endif
