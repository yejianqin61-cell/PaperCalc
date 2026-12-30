#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import Foundation
import MathEditorCore
import SwiftMath

public struct CalculatorScreen: View {
    @State private var model: CalculatorScreenModel
    @State private var revision: Int = 0
    @State private var isShowingHistory = false
    @State private var isShowingTools = false
    @State private var pendingTool: CalculatorTool?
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
    @State private var recentEntries: [CalculationHistoryEntry] = []
    @State private var showHistorySidebar = false
    @State private var loadedHistoryRevision: UInt64 = 0
    private enum FocusTarget: Hashable { case editor, historySearch }
    @FocusState private var focusTarget: FocusTarget?
    @State private var isShowingGraph: Bool
    @State private var isShowingSettings = false
    @State private var appearance = AppearancePreference.load(from: .standard)
    @State private var graphHistoryPolynomial: PolynomialGraph?
    @State private var graphHistoryFormula: String?
    @State private var pinnedGraphPolynomial: PolynomialGraph?
    @State private var pinnedGraphFormula: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    private let forcesDarkAppearance: Bool
    private var chosenColorScheme: ColorScheme? { forcesDarkAppearance ? .dark : appearance.colorScheme }
    @State private var labelHolder = MathLabelHolder()
    @State private var cachedBeforeRect: CGRect = .zero

    public init(enableAnimation: Bool = true, initiallyShowingGraph: Bool = false,
                forcesDarkAppearance: Bool = false,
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
        self.forcesDarkAppearance = forcesDarkAppearance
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
        self._isShowingGraph = State(initialValue: initiallyShowingGraph)
    }

    public var body: some View {
        let _ = revision
        GeometryReader { proxy in
            let isWide = CalculatorLayout.historySidebarWidth(availableWidth: Double(proxy.size.width), requested: true) > 0
            let sidebarWidth = CGFloat(CalculatorLayout.historySidebarWidth(availableWidth: Double(proxy.size.width), requested: showHistorySidebar))
            HStack(spacing: 0) {
                NavigationStack {
                    calculatorColumn(width: proxy.size.width - sidebarWidth, height: proxy.size.height)
                        .toolbar { calculatorToolbar(isWide: isWide) }
                        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
                }
                .frame(width: proxy.size.width - sidebarWidth)
                if sidebarWidth > 0 {
                    historySidebar.frame(width: sidebarWidth)
                }
            }
        }
        .tint(SemanticColors.accent)
        .preferredColorScheme(chosenColorScheme)

        #if os(macOS)
        .focusable()
        .focused($focusTarget, equals: .editor)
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
            guard model.sendHardwareKey(key, modifiers: modifiers, isTextInputFocused: focusTarget == .historySearch) else { return .ignored }
            revision &+= 1
            return .handled
        }
        #endif
        .sheet(isPresented: $isShowingHistory) {
            HistorySheetView(
                model: model,
                historyRevision: model.historyRevision,
                onRestore: { entry in
                    model.restoreHistory(entry)
                    isShowingHistory = false
                    revision &+= 1
                },
                onDelete: {
                    revision &+= 1
                },
                onRetryRead: { retryHistoryRead() },
                onRetrySave: { retryHistorySave() },
                onDone: { isShowingHistory = false }
            )
            .preferredColorScheme(chosenColorScheme)
        }
        .sheet(isPresented: $isShowingSettings) {
            settingsSheet
        }
        .sheet(isPresented: $isShowingTools, onDismiss: openPendingTool) {
            ToolsView(
                sections: ToolCatalog.sections(includingExpansion: asynchronousExpansion != nil),
                isFormulaTooComplex: model.isFormulaTooComplex
            ) { tool in
                pendingTool = tool
                isShowingTools = false
            }
            .presentationDetents([.medium, .large])
            #if os(macOS)
            .frame(minWidth: 480, minHeight: 560)
            #endif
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
            focusTarget = .editor
            #endif
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $isShowingGraph) {
            GraphSheet(snapshot: model.graphSnapshot, displaySnapshot: model.snapshot, degrees: model.angleUnit == .deg, comparison: graphHistoryPolynomial, comparisonFormula: graphHistoryFormula, onPin: { polynomial, formula in
                pinnedGraphPolynomial = polynomial
                pinnedGraphFormula = formula
            }) {
                isShowingGraph = false
            }
            .preferredColorScheme(chosenColorScheme ?? (colorScheme == .dark ? .dark : nil))
        }
        #elseif canImport(Charts)
        .sheet(isPresented: $isShowingGraph) {
            GraphSheet(snapshot: model.graphSnapshot, displaySnapshot: model.snapshot, degrees: model.angleUnit == .deg, comparison: graphHistoryPolynomial, comparisonFormula: graphHistoryFormula, onPin: { polynomial, formula in
                pinnedGraphPolynomial = polynomial
                pinnedGraphFormula = formula
            }) {
                isShowingGraph = false
            }
            .frame(minWidth: 420, minHeight: 560)
        }
        #endif
    }

    private func calculatorColumn(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 6) {
            editorCard(availableHeight: height)
                .padding(.horizontal, 10)

            ScrollView {
                VStack(spacing: 6) {
                    if PresentationLaunchOptions(arguments: ProcessInfo.processInfo.arguments).showsUIDiagnostics {
                        uiTestProbes
                    }
                    diagnosticPanel
                    resultPanel
                    explanationPanel
                    noticePanel
                    RecentHistoryList(entries: recentEntries, onSelect: restoreRecent)
                }
                .padding(.horizontal, 10)
            }
            .onAppear { reloadRecentHistory() }
            .onChange(of: model.historyRevision) { _, _ in reloadRecentHistory() }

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
            .frame(height: KeyboardView.totalHeight(forScreenWidth: width))
        }
        .padding(.top, 4)
        .background(SemanticColors.screenBg.ignoresSafeArea())
    }

    @ViewBuilder
    private var explanationPanel: some View {
        if model.hasDerivativeResult {
            if let steps = model.derivativeExplanation {
                DisclosureGroup("求导详解") {
                    stepList(steps)
                        .accessibilityIdentifier("derivative-explanation-steps")
                }
                .font(.caption)
                .card()
                .accessibilityIdentifier("derivative-explanation")
            } else {
                notice("此题暂不支持详解")
                    .accessibilityIdentifier("derivative-explanation-unavailable")
            }
        }

        if let steps = model.equationExplanation {
            DisclosureGroup("解方程详解") {
                stepList(steps)
                    .accessibilityIdentifier("equation-explanation-steps")
            }
            .font(.caption)
            .card()
            .accessibilityIdentifier("equation-explanation")
        }

        if !model.isFormulaTooComplex &&
            ((try? NumericTrigonometricEquation.compile(model.snapshot, degrees: model.angleUnit == .deg)) != nil ||
             (try? NumericLogEquation.compile(model.snapshot)) != nil) {
            Button("区间数值求解") { isShowingNumericEquation = true }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("numeric-equation-open")
        }
    }

    @ViewBuilder
    private var noticePanel: some View {
        if model.isUsingHistoricalVariables {
            notice("使用历史变量值；编辑公式后使用当前变量")
                .accessibilityIdentifier("history-variable-context")
        }
        if let message = model.variableMessage {
            notice(message)
                .accessibilityIdentifier("variable-message")
        }
        if let error = model.answerError {
            Text(error).font(.caption).foregroundStyle(SemanticColors.error)
                .accessibilityIdentifier("answer-error")
        }
        historyProblems(.calculator)
    }

    private func historyProblems(_ placement: HistoryProblems.Placement) -> HistoryProblems {
        HistoryProblems(
            placement: placement,
            error: model.historyError,
            needsReadRetry: model.needsHistoryReadRetry,
            pendingNotice: model.pendingHistoryNotice,
            onRetryRead: { retryHistoryRead() },
            onRetrySave: { retryHistorySave() }
        )
    }

    private func notice(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SemanticColors.inkSecondary)
    }

    private func stepList(_ steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                Text("\(index + 1). \(step)")
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var angleUnitPlacement: ToolbarItemPlacement {
        #if os(iOS)
        return .topBarLeading
        #else
        return .navigation
        #endif
    }

    @ToolbarContentBuilder
    private func calculatorToolbar(isWide: Bool) -> some ToolbarContent {
        ToolbarItem(placement: angleUnitPlacement) {
            AngleUnitButton(angleUnit: model.angleUnit) {
                model.toggleAngleUnit()
            }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                model.sendKey("↶")
            } label: {
                Label("撤销", systemImage: "arrow.uturn.backward")
            }
            Button {
                model.sendKey("↷")
            } label: {
                Label("重做", systemImage: "arrow.uturn.forward")
            }
            Button {
                openHistory(isWide: isWide)
            } label: {
                Label("历史", systemImage: "clock")
            }
            .accessibilityIdentifier("history-open")
            Button {
                isShowingTools = true
            } label: {
                Label("工具", systemImage: "square.grid.2x2")
            }
            .accessibilityIdentifier("advanced-tools-open")
            Button {
                isShowingSettings = true
            } label: {
                Label("设置", systemImage: "gearshape")
            }
            .accessibilityIdentifier("settings-open")
        }
    }

    private func openPendingTool() {
        guard let tool = pendingTool else { return }
        pendingTool = nil
        open(tool)
    }

    private func open(_ tool: CalculatorTool) {
        switch tool {
        case .linearSystem:
            linearSystemModel.setDisplayPrecision(model.displayPrecision)
            isShowingLinearSystem = true
        case .expansion:
            expansionSnapshot = model.graphSnapshot
            expansionDisplaySnapshot = model.snapshot
            isShowingExpansion = true
        case .factorization:
            factorizationSnapshot = model.graphSnapshot
            factorizationDisplaySnapshot = model.snapshot
            isShowingFactorization = true
        case .identity:
            trigonometricIdentitySnapshot = model.graphSnapshot
            trigonometricIdentityDisplaySnapshot = model.snapshot
            isShowingTrigonometricIdentity = true
        case .rationalCancellation:
            rationalCancellationSnapshot = model.graphSnapshot
            rationalCancellationDisplaySnapshot = model.snapshot
            isShowingRationalCancellation = true
        case .complex:
            isShowingComplex = true
        case .limit:
            limitSnapshot = model.graphSnapshot
            limitDisplaySnapshot = model.snapshot
            limitDegrees = model.angleUnit == .deg
            isShowingPolynomialLimit = true
        case .series:
            seriesSnapshot = model.graphSnapshot
            seriesDisplaySnapshot = model.snapshot
            seriesDegrees = model.angleUnit == .deg
            isShowingSeries = true
        case .antiderivative:
            antiderivativeSnapshot = model.graphSnapshot
            antiderivativeDisplaySnapshot = model.snapshot
            antiderivativeDegrees = model.angleUnit == .deg
            isShowingAntiderivative = true
        case .matrix:
            isShowingMatrix = true
        case .vector:
            isShowingVector = true
        case .statistics:
            isShowingStatistics = true
        case .binomial:
            binomialModel.setDisplayPrecision(model.displayPrecision)
            isShowingBinomial = true
        case .geometric:
            geometricModel.setDisplayPrecision(model.displayPrecision)
            isShowingGeometric = true
        case .unitConversion:
            unitConversionModel.setDisplayPrecision(model.displayPrecision)
            isShowingUnitConversion = true
        case .graph:
            openGraph()
        }
    }

    private var settingsSheet: some View {
        SettingsView(
            angleUnit: model.angleUnit,
            displayPrecision: model.displayPrecision,
            appearance: appearance,
            onSelectAngleUnit: { unit in
                if unit != model.angleUnit { model.toggleAngleUnit() }
                revision &+= 1
            },
            onSelectPrecision: { precision in
                model.setDisplayPrecision(precision)
                revision &+= 1
            },
            onSelectAppearance: { choice in
                appearance = choice
                choice.save(to: .standard)
            },
            onDone: { isShowingSettings = false }
        )
        .preferredColorScheme(chosenColorScheme)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 460)
        #endif
    }

    private func openHistory(isWide: Bool) {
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

    private func openGraph() {
        let comparison = model.latestGraphComparison()
        graphHistoryPolynomial = pinnedGraphPolynomial ?? comparison?.polynomial
        graphHistoryFormula = pinnedGraphPolynomial == nil ? comparison?.formula : pinnedGraphFormula
        isShowingGraph = true
    }

    private var historySidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("历史").font(.headline)
                Spacer()
                Button("关闭") { focusEditor(); showHistorySidebar = false }
                    .accessibilityIdentifier("history-sidebar-close")
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            TextField("搜索公式或结果", text: $historyQuery)
                .textFieldStyle(.roundedBorder)
                .focused($focusTarget, equals: .historySearch)
                .padding(.horizontal, 12)
                .accessibilityIdentifier("history-sidebar-search")
            VStack(alignment: .leading, spacing: 4) {
                historyProblems(.sidebar)
            }
            .padding(.horizontal, 12)
            List {
                if historyEntries.isEmpty && model.historyError == nil { Text("暂无历史记录") }
                ForEach(historyEntries) { entry in
                    Button {
                        model.restoreHistory(entry)
                        focusEditor()
                        revision &+= 1
                    } label: {
                        HistoryEntryRow(entry: entry)
                    }
                    .accessibilityLabel(HistoryEntryText.spoken(for: entry))
                    .accessibilityIdentifier("history-row")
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

    private func reloadRecentHistory() {
        recentEntries = model.recentHistory(limit: 3)
    }

    private func restoreRecent(_ entry: CalculationHistoryEntry) {
        model.restoreHistory(entry)
        revision &+= 1
        focusEditor()
    }

    private func retryHistorySave() {
        _ = model.retryPendingHistorySaves()
        historyEntries = model.historySearch(historyQuery)
        loadedHistoryRevision = model.historyRevision
        revision &+= 1
    }

    private func retryHistoryRead() {
        _ = model.refreshExternalHistory()
        historyEntries = model.historySearch(historyQuery)
        loadedHistoryRevision = model.historyRevision
        revision &+= 1
    }

    private func editorHeight(for snapshot: EditorSnapshot, availableHeight: CGFloat) -> CGFloat {
        let rows = FormulaValidator.isWithinComplexityLimits(snapshot) ? CalculatorLayout.formulaRows(snapshot.expression) : 1
        return CGFloat(CalculatorLayout.editorHeight(rows: rows, availableHeight: Double(availableHeight)))
    }

    private func editorCard(availableHeight: CGFloat) -> some View {
        let displayed = displayedSnapshotAndOverlay(availableHeight: availableHeight)
        let height = editorHeight(for: displayed.snapshot, availableHeight: availableHeight)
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
            },
            minimumHeight: height
        )
        .frame(height: height)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(SemanticColors.editorBg)
                PaperDotGrid()
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(SemanticColors.accent.opacity(0.24), lineWidth: 1.0)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)
    }

    private func focusEditor() {
        #if os(macOS)
        focusTarget = .editor
        #else
        focusTarget = nil
        #endif
    }

    private var uiTestProbes: some View {
        HStack {
            Text(diagnosticSummary(for: model.snapshot))
                .font(.caption2.monospaced())
                .foregroundStyle(SemanticColors.inkSecondary.opacity(0.01))
                .accessibilityIdentifier("formula-diagnostic")
            Text(model.isTrackpadActive ? "trackpad" : "keys")
                .font(.caption2.monospaced())
                .foregroundStyle(SemanticColors.inkSecondary.opacity(0.01))
                .accessibilityIdentifier("trackpad-diagnostic")
        }
        .frame(height: 14)
    }

    @ViewBuilder
    private var diagnosticPanel: some View {
        if let diagnostic = model.diagnostics.first {
            DiagnosticCard(
                message: diagnostic.message,
                isBlocking: diagnostic.blocksCalculation,
                canLocate: diagnostic.kind != .tooComplex,
                canFillWithOne: model.canFillMissingOperandWithOne,
                onLocate: { model.locateFirstDiagnostic(); focusEditor() },
                onFillWithOne: { model.fillMissingOperandWithOne(); focusEditor() }
            )
        }
    }

    private var resultPanel: some View {
        ResultPanel(
            state: ResultPanelState.make(
                result: model.calculationResult,
                preview: model.calculationPreview,
                isCalculating: model.isCalculationLoading,
                isBlocked: model.diagnostics.first?.blocksCalculation == true,
                formula: model.snapshot.expression
            ),
            canToggleFormat: model.canToggleCalculationFormat,
            isShowingDecimal: model.isShowingDecimal,
            onSelectDecimal: { decimal in
                if decimal != model.isShowingDecimal { model.toggleCalculationFormat() }
                revision &+= 1
            },
            onCancel: { model.cancelCalculation() }
        )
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

    private func fallbackAbsorbRect(editorHeight height: CGFloat) -> CGRect {
        CGRect(x: 16, y: (height - 34) / 2, width: 24, height: 34)
    }

    private func displayedSnapshotAndOverlay(availableHeight: CGFloat) -> (snapshot: EditorSnapshot, opacity: Double, overlay: AbsorbVisualOverlay?) {
        guard FormulaValidator.isWithinComplexityLimits(model.snapshot) else { return (model.snapshot, 1.0, nil) }
        switch model.animator.stage {
        case .idle:
            return (model.snapshot, 1.0, nil)

        case let .flash(transition):
            let height = editorHeight(for: transition.beforeSnapshot, availableHeight: availableHeight)
            let flashRect = cachedBeforeRect == .zero ? fallbackAbsorbRect(editorHeight: height) : cachedBeforeRect
            return (transition.beforeSnapshot, 1.0, AbsorbVisualOverlay(phase: .flash(rect: flashRect)))

        case let .fly(transition, progress):
            if reduceMotion {
                return (transition.afterSnapshot, 1.0, nil)
            }
            let beforeHeight = editorHeight(for: transition.beforeSnapshot, availableHeight: availableHeight)
            let afterHeight = editorHeight(for: transition.afterSnapshot, availableHeight: availableHeight)
            let capturedRect = cachedBeforeRect == .zero ? fallbackAbsorbRect(editorHeight: beforeHeight) : cachedBeforeRect
            let startRect = capturedRect.offsetBy(dx: 0, dy: (afterHeight - beforeHeight) / 2)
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
}

private struct HistorySheetView: View {
    let model: CalculatorScreenModel
    let historyRevision: UInt64
    let onRestore: (CalculationHistoryEntry) -> Void
    let onDelete: () -> Void
    let onRetryRead: () -> Void
    let onRetrySave: () -> Void
    let onDone: () -> Void
    @State private var query = ""
    @State private var entries: [CalculationHistoryEntry]

    init(
        model: CalculatorScreenModel,
        historyRevision: UInt64,
        onRestore: @escaping (CalculationHistoryEntry) -> Void,
        onDelete: @escaping () -> Void,
        onRetryRead: @escaping () -> Void,
        onRetrySave: @escaping () -> Void,
        onDone: @escaping () -> Void
    ) {
        self.model = model
        self.historyRevision = historyRevision
        self.onRestore = onRestore
        self.onDelete = onDelete
        self.onRetryRead = onRetryRead
        self.onRetrySave = onRetrySave
        self.onDone = onDone
        self._entries = State(initialValue: model.historySearch(""))
    }

    var body: some View {
        NavigationStack {
            List {
                HistoryProblems(
                    placement: .sheet,
                    error: model.historyError,
                    needsReadRetry: model.needsHistoryReadRetry,
                    pendingNotice: model.pendingHistoryNotice,
                    onRetryRead: {
                        onRetryRead()
                        entries = model.historySearch(query)
                    },
                    onRetrySave: {
                        onRetrySave()
                        entries = model.historySearch(query)
                    }
                )
                if entries.isEmpty && model.historyError == nil { Text("暂无历史记录") }
                ForEach(entries) { entry in
                    Button {
                        onRestore(entry)
                    } label: {
                        HistoryEntryRow(entry: entry)
                    }
                    .accessibilityLabel(HistoryEntryText.spoken(for: entry))
                    .accessibilityIdentifier("history-row")
                    .swipeActions {
                        Button("删除", role: .destructive) {
                            if model.deleteHistory(id: entry.id) {
                                entries.removeAll { $0.id == entry.id }
                            }
                            onDelete()
                        }
                        .accessibilityLabel("删除历史记录")
                    }
                }
            }
            .navigationTitle("历史")
            .searchable(text: $query, prompt: "搜索公式或结果")
            .onAppear {
                entries = model.historySearch(query)
            }
            .onChange(of: query) { _, updated in
                entries = model.historySearch(updated)
            }
            .onChange(of: historyRevision) { _, _ in
                entries = model.historySearch(query)
            }
            .toolbar { Button("完成", action: onDone) }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview("PaperCalc") {
    CalculatorScreen()
}
#endif
