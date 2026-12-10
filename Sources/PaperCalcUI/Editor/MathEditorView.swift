#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore
import SwiftMath

@MainActor
public final class MathLabelHolder {
    public weak var label: MTMathUILabel?
    public init() {}
}

#if canImport(UIKit)
import UIKit

@MainActor
struct MathUILabelRepresentable: UIViewRepresentable {
    let snapshot: EditorSnapshot
    let selection: EditorSelection?
    let fontSize: CGFloat
    let formulaOpacity: Double
    let holder: MathLabelHolder
    let onOverlayResolved: (CellOverlayModel) -> Void

    func makeUIView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.backgroundColor = .clear
        label.isUserInteractionEnabled = false
        label.fontSize = fontSize
        label.labelMode = .display
        label.textAlignment = .left
        label.contentInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        holder.label = label
        return label
    }

    func updateUIView(_ label: MTMathUILabel, context: Context) {
        holder.label = label
        label.fontSize = fontSize
        label.alpha = formulaOpacity
        label.textColor = SemanticColors.mtColor("ink")
        let converted = SnapshotToMathList.convert(snapshot)
        CellOverlayModel.synchronizeDisplayLayout(in: label, for: converted.mathList)
        let overlay = CellOverlayModel.resolve(converted: converted, snapshot: snapshot, selection: selection, in: label)
        label.setNeedsDisplay()
        DispatchQueue.main.async {
            onOverlayResolved(overlay)
        }
    }
}
#elseif canImport(AppKit)
import AppKit

@MainActor
struct MathUILabelRepresentable: NSViewRepresentable {
    let snapshot: EditorSnapshot
    let selection: EditorSelection?
    let fontSize: CGFloat
    let formulaOpacity: Double
    let holder: MathLabelHolder
    let onOverlayResolved: (CellOverlayModel) -> Void

    func makeNSView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.fontSize = fontSize
        label.labelMode = .display
        label.textAlignment = .left
        label.contentInsets = NSEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        holder.label = label
        return label
    }

    func updateNSView(_ label: MTMathUILabel, context: Context) {
        holder.label = label
        label.fontSize = fontSize
        label.alphaValue = formulaOpacity
        label.textColor = SemanticColors.mtColor("ink")
        let converted = SnapshotToMathList.convert(snapshot)
        CellOverlayModel.synchronizeDisplayLayout(in: label, for: converted.mathList)
        let overlay = CellOverlayModel.resolve(converted: converted, snapshot: snapshot, selection: selection, in: label)
        label.needsDisplay = true
        DispatchQueue.main.async {
            onOverlayResolved(overlay)
        }
    }
}
#endif

public struct MathEditorView: View {
    public let snapshot: EditorSnapshot
    public let selection: EditorSelection?
    public let fontSize: CGFloat
    public let formulaOpacity: Double
    public let absorbOverlay: AbsorbVisualOverlay?
    public let labelHolder: MathLabelHolder?
    public let onSelectCursor: ((Cursor) -> Void)?
    public let onSelectRange: ((Cursor, Cursor) -> Void)?
    public let onAccessibilityMove: ((Int) -> Void)?
    public let minimumHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var overlayModel = CellOverlayModel()
    @State private var lastEditDate = Date()
    @State private var internalHolder = MathLabelHolder()

    public init(
        snapshot: EditorSnapshot,
        selection: EditorSelection? = nil,
        fontSize: CGFloat = 34,
        formulaOpacity: Double = 1.0,
        absorbOverlay: AbsorbVisualOverlay? = nil,
        labelHolder: MathLabelHolder? = nil,
        onSelectCursor: ((Cursor) -> Void)? = nil,
        onSelectRange: ((Cursor, Cursor) -> Void)? = nil,
        onAccessibilityMove: ((Int) -> Void)? = nil,
        minimumHeight: CGFloat = 140
    ) {
        self.snapshot = snapshot
        self.selection = selection
        self.fontSize = fontSize
        self.formulaOpacity = formulaOpacity
        self.absorbOverlay = absorbOverlay
        self.labelHolder = labelHolder
        self.onSelectCursor = onSelectCursor
        self.onSelectRange = onSelectRange
        self.onAccessibilityMove = onAccessibilityMove
        self.minimumHeight = minimumHeight
    }

    public var body: some View {
        Group {
            if !FormulaValidator.isWithinComplexityLimits(snapshot) {
                Text("公式过于复杂，暂无法显示；请撤销或清空")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { proxy in
                    TimelineView(.periodic(from: lastEditDate, by: 0.5)) { timeline in
                        let cursorOn = isCursorVisible(at: timeline.date)
                        ZStack(alignment: .topLeading) {
                            MathUILabelRepresentable(
                                snapshot: snapshot,
                                selection: selection,
                                fontSize: fontSize,
                                formulaOpacity: formulaOpacity,
                                holder: labelHolder ?? internalHolder
                            ) { resolved in
                                if resolved != overlayModel {
                                    overlayModel = resolved
                                }
                            }
                            .id(colorScheme)
                            .allowsHitTesting(false)
                            .frame(width: proxy.size.width, height: proxy.size.height)

                            CellOverlay(
                                model: overlayModel,
                                cursorVisible: cursorOn,
                                absorbOverlay: absorbOverlay
                            )
                            .frame(width: proxy.size.width, height: proxy.size.height)
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            lastEditDate = Date()
                            guard let onSelectCursor,
                                  let label = (labelHolder ?? internalHolder).label else { return }
                            let converted = SnapshotToMathList.convert(snapshot)
                            let target = CellOverlayModel.hitTestCursor(
                                at: location,
                                converted: converted,
                                snapshot: snapshot,
                                in: label
                            )
                            onSelectCursor(target)
                        }
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { value in
                                    guard let onSelectRange,
                                          let label = (labelHolder ?? internalHolder).label else { return }
                                    let converted = SnapshotToMathList.convert(snapshot)
                                    let anchor = CellOverlayModel.hitTestCursor(
                                        at: value.startLocation, converted: converted, snapshot: snapshot, in: label
                                    )
                                    let focus = CellOverlayModel.hitTestCursor(
                                        at: value.location, converted: converted, snapshot: snapshot, in: label
                                    )
                                    lastEditDate = Date()
                                    onSelectRange(anchor, focus)
                                }
                        )
                    }
                    .onChange(of: snapshot) { _, _ in
                        lastEditDate = Date()
                    }
                }
            }
        }
        .frame(minHeight: minimumHeight)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(SemanticColors.editorBg)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("数学公式编辑框")
        .accessibilityValue(Text([
            FormulaAccessibility.description(of: snapshot.expression),
            FormulaAccessibility.cursorDescription(snapshot.cursor),
            FormulaAccessibility.cursorContext(in: snapshot),
            FormulaAccessibility.selectionDescription(selection, in: snapshot)
        ].compactMap { $0 }.joined(separator: "，")))
        .accessibilityHint("向上或向下轻扫可移动光标")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onAccessibilityMove?(1)
            case .decrement: onAccessibilityMove?(-1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("math-editor-view")
    }

    private func isCursorVisible(at now: Date) -> Bool {
        if reduceMotion { return true }
        let elapsed = max(0, now.timeIntervalSince(lastEditDate))
        return Int(elapsed * 2.0) % 2 == 0
    }
}

#Preview("Empty Editor") {
    MathEditorView(snapshot: EditorSnapshot(expression: [], cursor: Cursor()))
        .frame(width: 373, height: 150)
        .padding()
        .background(SemanticColors.screenBg)
}

#Preview("3 with Cursor") {
    MathEditorView(
        snapshot: EditorSnapshot(
            expression: [.number("3")],
            cursor: Cursor(path: [], position: 1)
        )
    )
    .frame(width: 373, height: 150)
    .padding()
    .background(SemanticColors.screenBg)
}

#Preview("3 over Empty Denominator") {
    MathEditorView(
        snapshot: EditorSnapshot(
            expression: [.fraction([.number("3")], [])],
            cursor: Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0)
        )
    )
    .frame(width: 373, height: 150)
    .padding()
    .background(SemanticColors.screenBg)
}
#endif
