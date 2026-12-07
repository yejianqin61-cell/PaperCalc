import Foundation

public enum KeyCategory: String, Codable, Equatable, Hashable, Sendable {
    case num
    case op
    case structKey = "struct"
    case fn
    case variable = "var"
    case ctl
    case eq
    case lock
    case empty
}

public struct KeyDef: Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let category: KeyCategory
    public let variants: [String]
    public let repeatsOnHold: Bool

    public var hasVariants: Bool { !variants.isEmpty }

    /// Spoken names for symbols whose visible glyph does not describe the action.
    public var accessibilityLabel: String {
        switch label {
        case "←": return "光标左移"
        case "→": return "光标右移"
        case "⌫": return "删除"
        case "AC": return "清空"
        case "ANS": return "上次结果"
        case "▭/▭": return "插入分数"
        case "xⁿ": return "插入幂"
        case "x²": return "平方"
        case "√": return "平方根"
        case "ⁿ√": return "n 次方根"
        case "|x|": return "绝对值"
        case "(−)": return "负号"
        case "x⁻¹": return "倒数"
        case "×10ⁿ": return "乘以十的幂"
        case "n!": return "阶乘"
        default: return label
        }
    }

    public init(
        id: String? = nil,
        label: String,
        category: KeyCategory = .fn,
        variants: [String] = [],
        repeatsOnHold: Bool = false
    ) {
        self.id = id ?? "\(category.rawValue):\(label)"
        self.label = label
        self.category = category
        self.variants = variants
        self.repeatsOnHold = repeatsOnHold
    }
}

public enum KeyboardPage: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case basic = "基础"
    case functions = "函数"
    case calculus = "微积分"
    case matrixStats = "矩阵·统计"
    case variables = "变量"

    public static let autoReturnToBasicByDefault = true

    public var id: String { rawValue }
    public var title: String { rawValue }
    public var isLockedInM1: Bool { self == .matrixStats }

    private static func k(
        _ label: String,
        _ category: KeyCategory = .fn,
        variants: [String] = [],
        repeatsOnHold: Bool = false,
        slot: String? = nil
    ) -> KeyDef {
        KeyDef(
            id: slot.map { "\($0):\(label)" },
            label: label,
            category: category,
            variants: variants,
            repeatsOnHold: repeatsOnHold
        )
    }

    private static func emptyRow(_ page: String, _ row: Int) -> [KeyDef] {
        (0..<6).map { col in
            KeyDef(id: "\(page)-empty-\(row)-\(col)", label: "", category: .empty)
        }
    }

    public static let operatorRow: [KeyDef] = [
        k("(", .op), k(")", .op), k("+", .op), k("−", .op), k("×", .op), k("÷", .op)
    ]

    public static let persistentRow: [KeyDef] = [
        k("←", .ctl), k("→", .ctl), k("ANS", .ctl),
        k("⌫", .ctl, repeatsOnHold: true), k("AC", .ctl), k("=", .eq)
    ]

    public var pageRows: [[KeyDef]] {
        switch self {
        case .basic:
            return [
                [Self.k("▭/▭", .structKey), Self.k("xⁿ", .structKey), Self.k("x²", .structKey), Self.k("7", .num), Self.k("8", .num), Self.k("9", .num)],
                [Self.k("√", .structKey), Self.k("ⁿ√", .structKey), Self.k("|x|", .structKey), Self.k("4", .num), Self.k("5", .num), Self.k("6", .num)],
                [Self.k("π", .fn), Self.k("e", .fn), Self.k("%", .fn), Self.k("1", .num), Self.k("2", .num), Self.k("3", .num)],
                [Self.k("×10ⁿ", .fn), Self.k("x⁻¹", .fn), Self.k("n!", .fn), Self.k("0", .num), Self.k(".", .num), Self.k("(−)", .num)]
            ]
        case .functions:
            return [
                [
                    Self.k("sin", .fn, variants: ["sin⁻¹", "sinh", "sinh⁻¹"]),
                    Self.k("cos", .fn, variants: ["cos⁻¹", "cosh", "cosh⁻¹"]),
                    Self.k("tan", .fn, variants: ["tan⁻¹", "tanh", "tanh⁻¹"]),
                    Self.k("log", .fn, variants: ["ln", "logₐ", "log₂"]),
                    Self.k("logₐ", .structKey),
                    Self.k("eˣ", .fn)
                ],
                [Self.k("10ˣ", .fn), Self.k("nPr", .fn), Self.k("nCr", .fn), Self.k("mod", .fn), Self.k("|x|", .structKey), Self.k("n!", .fn)],
                [Self.k("π", .fn), Self.k("e", .fn), Self.k("%", .fn), Self.k("x⁻¹", .fn), Self.k("×10ⁿ", .fn), Self.k("Rand", .lock)],
                [
                    Self.k("⌊x⌋", .lock),
                    Self.k("⌈x⌉", .lock),
                    Self.k("gcd", .lock),
                    Self.k("lcm", .lock),
                    KeyDef(id: "fn-empty-3-4", label: "", category: .empty),
                    KeyDef(id: "fn-empty-3-5", label: "", category: .empty)
                ]
            ]
        case .calculus:
            return [
                [Self.k("∫ₐᵇ", .structKey), Self.k("∫", .structKey), Self.k("Σ", .structKey), Self.k("d/dx", .structKey), Self.k("lim", .lock), Self.k("∞", .fn)],
                [Self.k("x", .variable), Self.k("y", .variable), Self.k("z", .variable), Self.k("t", .variable), Self.k("θ", .variable), Self.k("dx", .fn)],
                [Self.k("方程＝", .op)] + (1..<6).map { KeyDef(id: "calc-empty-2-\($0)", label: "", category: .empty) },
                Self.emptyRow("calc", 3)
            ]
        case .matrixStats:
            return [
                [Self.k("[ ]", .lock), Self.k("det", .lock), Self.k("Aᵀ", .lock), Self.k("x̄", .lock), Self.k("σ", .lock), Self.k("n", .lock)],
                Self.emptyRow("mat", 1),
                Self.emptyRow("mat", 2),
                Self.emptyRow("mat", 3)
            ]
        case .variables:
            return [
                [Self.k("A", .variable), Self.k("B", .variable), Self.k("C", .variable), Self.k("D", .variable), Self.k("E", .variable), Self.k("F", .variable)],
                [Self.k("x", .variable), Self.k("y", .variable), Self.k("z", .variable), Self.k("STO→", .ctl), Self.k("RCL", .ctl), Self.k("Clr", .ctl)],
                Self.emptyRow("var", 2),
                Self.emptyRow("var", 3)
            ]
        }
    }

    public var allRows: [[KeyDef]] {
        pageRows + [Self.operatorRow, Self.persistentRow]
    }
}

public struct KeyboardSlotPosition: Equatable, Hashable, Sendable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

public enum TrackpadEvent: Equatable, Sendable {
    case began
    case moved(dx: Double, dy: Double)
    case ended
}

public struct KeyboardInteractionState: Equatable, Sendable {
    /// ponytail: 0.45s matches standard iOS spacebar trackpad hold feel; calibrated on real hardware in Phase 7.
    public static let trackpadHoldDuration: Double = 0.45

    public var selectedPage: KeyboardPage {
        didSet {
            if selectedPage.isLockedInM1 {
                selectedPage = oldValue.isLockedInM1 ? .basic : oldValue
            }
        }
    }
    public var isPagePinned: Bool
    public var autoReturnToBasic: Bool
    public private(set) var activeVariantKey: KeyDef?
    public private(set) var isTrackpadActive: Bool = false
    private var suppressSwipeAfterTrackpad: Bool = false

    public var presentedVariants: [String] {
        activeVariantKey?.variants ?? []
    }

    public var visibleRows: [[KeyDef]] {
        selectedPage.allRows
    }

    public func slotPosition(forKeyLabel label: String) -> KeyboardSlotPosition? {
        for (rowIndex, row) in visibleRows.enumerated() {
            if let colIndex = row.firstIndex(where: { $0.label == label }) {
                return KeyboardSlotPosition(row: rowIndex, column: colIndex)
            }
        }
        return nil
    }

    public init(
        selectedPage: KeyboardPage = .basic,
        isPagePinned: Bool = false,
        autoReturnToBasic: Bool = KeyboardPage.autoReturnToBasicByDefault
    ) {
        self.selectedPage = selectedPage.isLockedInM1 ? .basic : selectedPage
        self.isPagePinned = isPagePinned
        self.autoReturnToBasic = autoReturnToBasic
    }

    public mutating func selectTab(_ page: KeyboardPage) {
        guard !page.isLockedInM1 else { return }
        activeVariantKey = nil
        if selectedPage == page {
            if page != .basic {
                isPagePinned.toggle()
            }
        } else {
            selectedPage = page
            isPagePinned = false
        }
    }

    public mutating func stepPage(by delta: Int) {
        activeVariantKey = nil
        guard delta != 0,
              let currentIndex = KeyboardPage.allCases.firstIndex(of: selectedPage) else {
            return
        }
        let step = delta > 0 ? 1 : -1
        var remaining = abs(delta)
        var index = currentIndex
        var targetIndex: Int?

        while remaining > 0 {
            var candidate = index + step
            while KeyboardPage.allCases.indices.contains(candidate),
                  KeyboardPage.allCases[candidate].isLockedInM1 {
                candidate += step
            }
            guard KeyboardPage.allCases.indices.contains(candidate) else {
                break
            }
            index = candidate
            targetIndex = candidate
            remaining -= 1
        }

        if let targetIndex, KeyboardPage.allCases[targetIndex] != selectedPage {
            selectedPage = KeyboardPage.allCases[targetIndex]
            isPagePinned = false
        }
    }

    public mutating func handleHorizontalSwipe(translationX: Double, threshold: Double = 40) {
        guard !isTrackpadActive else { return }
        if translationX <= -threshold {
            stepPage(by: 1)
        } else if translationX >= threshold {
            stepPage(by: -1)
        }
    }

    public mutating func togglePin(on page: KeyboardPage) {
        guard !page.isLockedInM1 else { return }
        activeVariantKey = nil
        selectedPage = page
        isPagePinned.toggle()
    }

    public mutating func activateKey(_ key: KeyDef, onKey: (String) -> Void) {
        guard !isTrackpadActive else { return }
        activeVariantKey = nil
        guard key.category != .empty, key.category != .lock else { return }
        onKey(key.label)
        let isPersistentOrOp = KeyboardPage.operatorRow.contains(key) || KeyboardPage.persistentRow.contains(key)
        if autoReturnToBasic && !isPagePinned && selectedPage != .basic && !isPersistentOrOp {
            selectedPage = .basic
        }
    }

    public mutating func beginTrackpad(onTrackpad: ((TrackpadEvent) -> Void)? = nil) {
        guard !isTrackpadActive else { return }
        activeVariantKey = nil
        isTrackpadActive = true
        suppressSwipeAfterTrackpad = true
        onTrackpad?(.began)
    }

    public mutating func updateTrackpad(dx: Double, dy: Double, onTrackpad: ((TrackpadEvent) -> Void)? = nil) {
        guard isTrackpadActive else { return }
        onTrackpad?(.moved(dx: dx, dy: dy))
    }

    public mutating func endTrackpad(onTrackpad: ((TrackpadEvent) -> Void)? = nil) {
        guard isTrackpadActive else { return }
        isTrackpadActive = false
        onTrackpad?(.ended)
    }

    public mutating func consumeSwipeSuppression() -> Bool {
        defer { suppressSwipeAfterTrackpad = false }
        return suppressSwipeAfterTrackpad
    }

    public mutating func longPressKey(_ key: KeyDef) {
        guard key.category != .empty, key.category != .lock, key.hasVariants else {
            activeVariantKey = nil
            return
        }
        activeVariantKey = key
    }

    public mutating func longPressKey(labeled label: String) {
        guard let key = visibleRows.joined().first(where: { $0.label == label }) else {
            activeVariantKey = nil
            return
        }
        longPressKey(key)
    }

    public mutating func dismissVariants() {
        activeVariantKey = nil
    }

    public mutating func selectPresentedVariant(_ variantLabel: String, onKey: (String) -> Void) {
        guard presentedVariants.contains(variantLabel) else { return }
        activeVariantKey = nil
        activateVariant(variantLabel, onKey: onKey)
    }

    public mutating func activateVariant(_ variantLabel: String, onKey: (String) -> Void) {
        activeVariantKey = nil
        onKey(variantLabel)
        if autoReturnToBasic && !isPagePinned && selectedPage != .basic {
            selectedPage = .basic
        }
    }
}
