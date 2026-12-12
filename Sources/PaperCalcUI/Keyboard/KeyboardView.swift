import Foundation

public struct KeyboardMetrics: Sendable {
    public let keyHeight: CGFloat
    public let gap: CGFloat
    public let padding: CGFloat
    public let tabHeight: CGFloat

    public static func forWidth(_ width: CGFloat) -> KeyboardMetrics {
        if width <= 380 {
            return KeyboardMetrics(keyHeight: 44, gap: 5, padding: 5, tabHeight: 30)
        } else if width < 420 {
            return KeyboardMetrics(keyHeight: 50, gap: 6, padding: 6, tabHeight: 34)
        } else {
            return KeyboardMetrics(keyHeight: 54, gap: 6, padding: 6, tabHeight: 34)
        }
    }
}

#if canImport(SwiftUI)
import SwiftUI

public struct KeyboardView: View {
    @State private var interaction: KeyboardInteractionState
    @State private var suppressSameTouchTap: Bool = false
    @State private var pressCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isTrackpadGestureActive: Bool = false
    public let onTrackpad: ((TrackpadEvent) -> Void)?
    public let onKey: (String) -> Void

    public init(
        initialPage: KeyboardPage = .basic,
        autoReturnToBasic: Bool = KeyboardPage.autoReturnToBasicByDefault,
        onTrackpad: ((TrackpadEvent) -> Void)? = nil,
        onKey: @escaping (String) -> Void
    ) {
        self._interaction = State(
            initialValue: KeyboardInteractionState(
                selectedPage: initialPage,
                autoReturnToBasic: autoReturnToBasic
            )
        )
        self.onTrackpad = onTrackpad
        self.onKey = onKey
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 320)
            let metrics = KeyboardMetrics.forWidth(width)
            VStack(spacing: metrics.padding) {
                tabBar(metrics: metrics, width: width)
                keyGrid(metrics: metrics)
            }
            .padding(.horizontal, metrics.padding)
            .padding(.top, 4)
            .padding(.bottom, metrics.padding)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .background(SemanticColors.kbBg)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if !interaction.presentedVariants.isEmpty {
                    variantCalloutBar
                        .padding(.top, metrics.tabHeight + 2)
                }
            }
            .simultaneousGesture(
                LongPressGesture(
                    minimumDuration: KeyboardInteractionState.trackpadHoldDuration,
                    maximumDistance: 14
                )
                .sequenced(before: DragGesture(minimumDistance: 0))
                .updating($isTrackpadGestureActive) { value, state, _ in
                    if case .second(true, _) = value {
                        state = true
                    }
                }
                .onChanged { value in
                    guard case let .second(true, drag) = value else { return }
                    let dx = Double(drag?.translation.width ?? 0)
                    let dy = Double(drag?.translation.height ?? 0)
                    if !interaction.isTrackpadActive {
                        // Preserve stationary contextMenu long-press on Functions page (sin/cos/tan/log)
                        if interaction.selectedPage == .functions && (dx * dx + dy * dy) < 25 {
                            return
                        }
                        suppressSameTouchTap = true
                        interaction.beginTrackpad(onTrackpad: onTrackpad)
                    }
                    if drag != nil {
                        interaction.updateTrackpad(dx: dx, dy: dy, onTrackpad: onTrackpad)
                    }
                }
                .onEnded { _ in
                    let wasActive = interaction.isTrackpadActive
                    interaction.endTrackpad(onTrackpad: onTrackpad)
                    if wasActive || suppressSameTouchTap {
                        DispatchQueue.main.async {
                            suppressSameTouchTap = false
                            _ = interaction.consumeSwipeSuppression()
                        }
                    }
                }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        let suppressed = interaction.consumeSwipeSuppression()
                        guard !interaction.isTrackpadActive && !suppressed else { return }
                        let dx = value.translation.width
                        let dy = value.translation.height
                        guard abs(dx) > abs(dy) else { return }
                        interaction.handleHorizontalSwipe(translationX: Double(dx))
                    }
            )
            .onChange(of: isTrackpadGestureActive) { _, active in
                if !active {
                    if interaction.isTrackpadActive {
                        interaction.endTrackpad(onTrackpad: onTrackpad)
                    }
                    DispatchQueue.main.async {
                        suppressSameTouchTap = false
                        _ = interaction.consumeSwipeSuppression()
                    }
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: pressCount)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("keyboard-view")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(idealHeight: Self.totalHeight(forScreenWidth: 393))
    }

    public static func totalHeight(forScreenWidth width: CGFloat) -> CGFloat {
        let m = KeyboardMetrics.forWidth(width)
        return m.tabHeight + 4 + m.padding * 2 + 6 * m.keyHeight + 5 * m.gap
    }

    private func tabBar(metrics: KeyboardMetrics, width: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(KeyboardPage.allCases) { page in
                let isSelected = interaction.selectedPage == page
                Button {
                    interaction.selectTab(page)
                } label: {
                    HStack(spacing: 2) {
                        Text(page.title)
                            .font(.system(size: width < 400 ? 12 : 13, weight: isSelected ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if isSelected && interaction.isPagePinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9))
                                .accessibilityHidden(true)
                        }
                    }
                    .foregroundStyle(SemanticColors.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: metrics.tabHeight - 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(isSelected ? SemanticColors.tabPillBg : Color.clear)
                            .shadow(color: Color.black.opacity(isSelected ? 0.15 : 0), radius: 1.5, x: 0, y: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityValue(isSelected && interaction.isPagePinned ? "已固定" : "")
                .accessibilityIdentifier("tab-\(page.title)")
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(SemanticColors.tabTrackBg)
        )
        .frame(height: metrics.tabHeight)
    }

    private func keyGrid(metrics: KeyboardMetrics) -> some View {
        let rows = interaction.visibleRows
        let pageRowCount = interaction.selectedPage.pageRows.count
        let pageRowHeight = CGFloat(KeyboardLayout.pageRowHeight(
            rowCount: pageRowCount,
            keyHeight: Double(metrics.keyHeight),
            gap: Double(metrics.gap)
        ))
        return VStack(spacing: metrics.gap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: metrics.gap) {
                    ForEach(row) { key in
                        keyCell(key, height: index < pageRowCount ? pageRowHeight : metrics.keyHeight)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func keyCell(_ key: KeyDef, height: CGFloat) -> some View {
        let button = Button {
            guard !interaction.isTrackpadActive && !suppressSameTouchTap else { return }
            pressCount &+= 1
            interaction.activateKey(key, onKey: onKey)
        } label: {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 7)
                    .fill(keyBackground(for: key.category))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(SemanticColors.keyBorder, lineWidth: 0.7)
                    )
                keyFace(key)
                    .foregroundStyle(keyForeground(for: key.category))
                    .opacity(interaction.isTrackpadActive ? 0.25 : 1.0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if key.hasVariants {
                    Circle()
                        .fill(SemanticColors.accent)
                        .opacity(interaction.isTrackpadActive ? 0.25 : 1.0)
                        .frame(width: 4.5, height: 4.5)
                        .padding(5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
        }
        .buttonStyle(KeyPressStyle(reduceMotion: reduceMotion))
        .accessibilityLabel(key.accessibilityLabel)
        .accessibilityIdentifier("key-\(key.label)")

        if key.hasVariants {
            button.contextMenu {
                ForEach(key.variants, id: \.self) { variant in
                    Button(variant) {
                        interaction.activateVariant(variant, onKey: onKey)
                    }
                    .accessibilityIdentifier("variant-\(variant)")
                }
            }
        } else {
            button
        }
    }

    @ViewBuilder
    private func keyFace(_ key: KeyDef) -> some View {
        if let symbol = key.symbolName {
            Image(systemName: symbol)
                .font(.system(size: 18))
        } else {
            Text(key.label)
                .font(.system(size: fontSize(for: key.label), weight: key.category == .eq ? .semibold : .regular))
        }
    }

    private var variantCalloutBar: some View {
        HStack(spacing: 6) {
            ForEach(interaction.presentedVariants, id: \.self) { variant in
                Button {
                    interaction.selectPresentedVariant(variant, onKey: onKey)
                } label: {
                    Text(variant)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(SemanticColors.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(SemanticColors.keyNumBg)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("variant-\(variant)")
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(SemanticColors.tabActiveBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(SemanticColors.keyBorder, lineWidth: 0.8)
                )
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("variant-callout-bar")
    }

    private func fontSize(for label: String) -> CGFloat {
        if label.count <= 2 { return 17 }
        if label.count <= 4 { return 14 }
        return 12
    }

    private func keyBackground(for category: KeyCategory) -> Color {
        switch category {
        case .num: return SemanticColors.keyNumBg
        case .op: return SemanticColors.keyOpBg
        case .structKey: return SemanticColors.keyStructBg
        case .fn, .variable: return SemanticColors.keyFnBg
        case .ctl: return SemanticColors.keyCtlBg
        case .eq: return SemanticColors.accent
        }
    }

    private func keyForeground(for category: KeyCategory) -> Color {
        switch category {
        case .eq: return SemanticColors.keyEqInk
        default: return SemanticColors.ink
        }
    }
}

private struct KeyPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

public struct AngleUnitButton: View {
    public let angleUnit: AngleUnit
    public let onToggle: () -> Void

    public init(angleUnit: AngleUnit, onToggle: @escaping () -> Void) {
        self.angleUnit = angleUnit
        self.onToggle = onToggle
    }

    public var body: some View {
        Button(action: onToggle) {
            Text(angleUnit.visibleText)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(SemanticColors.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(SemanticColors.cellActiveBg)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("角度单位")
        .accessibilityValue(angleUnit == .deg ? "角度" : "弧度")
        .accessibilityHint("轻点切换角度单位")
        .accessibilityIdentifier("angle-unit-button")
    }
}

#Preview("iPhone SE (375×667)") {
    VStack {
        Spacer()
        KeyboardView { _ in }
            .frame(height: KeyboardView.totalHeight(forScreenWidth: 375))
    }
    .frame(width: 375, height: 667)
    .background(SemanticColors.screenBg)
}

#Preview("iPhone 16 (393×852)") {
    VStack {
        Spacer()
        KeyboardView { _ in }
            .frame(height: KeyboardView.totalHeight(forScreenWidth: 393))
    }
    .frame(width: 393, height: 852)
    .background(SemanticColors.screenBg)
}

#Preview("iPhone 16 Pro Max (440×956)") {
    VStack {
        Spacer()
        KeyboardView { _ in }
            .frame(height: KeyboardView.totalHeight(forScreenWidth: 440))
    }
    .frame(width: 440, height: 956)
    .background(SemanticColors.screenBg)
}
#endif
