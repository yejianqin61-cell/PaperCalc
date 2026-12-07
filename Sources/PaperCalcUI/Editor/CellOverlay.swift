#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import Foundation
import SwiftUI
import CoreText
import MathEditorCore
import SwiftMath
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

@MainActor
private final class LabelLayoutSyncState {
    weak var mathList: MTMathList?
    weak var displayList: MTMathListDisplay?
    var boundsSize: CGSize = .zero
    var fontSize: CGFloat = 0
    var insetsTop: CGFloat = 0
    var insetsLeft: CGFloat = 0
    var insetsBottom: CGFloat = 0
    var insetsRight: CGFloat = 0
    var preferredMaxLayoutWidth: CGFloat = 0
    var labelMode: MTMathUILabelMode = .display
    var textAlignment: MTTextAlignment = .left
}

public struct ResolvedCell: Equatable, Sendable {
    public let path: [CursorPath]
    public let rect: CGRect
    public let rawRect: CGRect
    public let isEmpty: Bool
    public let isActive: Bool

    public var drawsDashedBorder: Bool { isEmpty }
    public var drawsSolidBorder: Bool { isActive && !isEmpty }
    public var drawsActiveBackground: Bool { isActive }
}

public struct CellOverlayModel: Equatable, Sendable {
    public let cells: [ResolvedCell]
    public let cursorRect: CGRect
    public let formulaBounds: CGRect
    public let selectionRect: CGRect?

    public init(cells: [ResolvedCell] = [], cursorRect: CGRect = .zero, formulaBounds: CGRect = .zero, selectionRect: CGRect? = nil) {
        self.cells = cells
        self.cursorRect = cursorRect
        self.formulaBounds = formulaBounds
        self.selectionRect = selectionRect
    }

    public func cell(at path: [CursorPath]) -> ResolvedCell? {
        cells.first { $0.path == path }
    }

    @MainActor
    private static let layoutSyncStates = NSMapTable<MTMathUILabel, LabelLayoutSyncState>.weakToStrongObjects()

    /// ponytail: SwiftMath's `MTMathUILabel.mathList` setter marks `needsLayout` without clearing `_displayList`,
    /// and `ensureDisplayLayout()` only typesets when `displayList == nil`. Synchronize in one shared choke point
    /// whenever `mathList`, geometry, or pending AppKit layout diverges, while fast-pathing matched reads so
    /// intra-pass `atomSliceRect` calls preserve `applyDisplayColors`.
    @MainActor
    internal static func synchronizeDisplayLayout(in label: MTMathUILabel, for mathList: MTMathList) {
        if label.mathList !== mathList {
            label.mathList = mathList
        }

        let insets = label.contentInsets
        #if canImport(UIKit)
        let hasPendingPlatformLayout = false
        #elseif canImport(AppKit)
        let hasPendingPlatformLayout = label.needsLayout
        #endif

        if let synced = layoutSyncStates.object(forKey: label),
           !hasPendingPlatformLayout,
           let currentDisplay = label.displayList,
           synced.mathList === mathList,
           synced.displayList === currentDisplay,
           synced.boundsSize == label.bounds.size,
           synced.fontSize == label.fontSize,
           synced.insetsTop == insets.top,
           synced.insetsLeft == insets.left,
           synced.insetsBottom == insets.bottom,
           synced.insetsRight == insets.right,
           synced.preferredMaxLayoutWidth == label.preferredMaxLayoutWidth,
           synced.labelMode == label.labelMode,
           synced.textAlignment == label.textAlignment {
            return
        }

        if label.bounds.size == .zero {
            label.ensureDisplayLayout()
        }
        let widthHint = label.preferredMaxLayoutWidth
        label.preferredMaxLayoutWidth = widthHint
        #if canImport(UIKit)
        label.layoutIfNeeded()
        #elseif canImport(AppKit)
        label.layoutSubtreeIfNeeded()
        #endif
        label.ensureDisplayLayout()
        #if canImport(AppKit) && !canImport(UIKit)
        label.needsLayout = false
        #endif

        let state = layoutSyncStates.object(forKey: label) ?? LabelLayoutSyncState()
        let updatedInsets = label.contentInsets
        state.mathList = mathList
        state.displayList = label.displayList
        state.boundsSize = label.bounds.size
        state.fontSize = label.fontSize
        state.insetsTop = updatedInsets.top
        state.insetsLeft = updatedInsets.left
        state.insetsBottom = updatedInsets.bottom
        state.insetsRight = updatedInsets.right
        state.preferredMaxLayoutWidth = label.preferredMaxLayoutWidth
        state.labelMode = label.labelMode
        state.textAlignment = label.textAlignment
        layoutSyncStates.setObject(state, forKey: label)
    }

    @MainActor
    public static func resolve(
        converted: ConvertedFormula,
        snapshot: EditorSnapshot,
        selection: EditorSelection? = nil,
        in label: MTMathUILabel
    ) -> CellOverlayModel {
        synchronizeDisplayLayout(in: label, for: converted.mathList)
        applyDisplayColors(converted: converted, in: label)

        let viewHeight = max(label.bounds.height, 60)
        guard let rootDisplay = label.displayList else {
            let h = max(24, label.fontSize * 1.05)
            let x = CGFloat(16)
            let cursor = CGRect(x: x, y: (viewHeight - h) / 2, width: 2, height: h)
            return CellOverlayModel(cells: [], cursorRect: cursor, formulaBounds: .zero)
        }

        var resolvedCells: [ResolvedCell] = []
        for desc in converted.cells where !desc.path.isEmpty {
            guard let cellDisplay = findCellDisplay(for: desc.path, converted: converted, rootDisplay: rootDisplay) else {
                continue
            }
            let raw = cellDisplay.rect(in: label)
            let adjusted = adjustedCellRect(
                raw: raw,
                isEmpty: desc.isEmpty,
                path: desc.path,
                converted: converted,
                rootDisplay: rootDisplay,
                label: label
            )
            resolvedCells.append(
                ResolvedCell(
                    path: desc.path,
                    rect: adjusted,
                    rawRect: raw,
                    isEmpty: desc.isEmpty,
                    isActive: desc.isActive
                )
            )
        }

        let cursorRect = computeCursorRect(
            snapshot: snapshot,
            converted: converted,
            resolvedCells: resolvedCells,
            rootDisplay: rootDisplay,
            label: label
        )

        return CellOverlayModel(
            cells: resolvedCells,
            cursorRect: cursorRect,
            formulaBounds: rootDisplay.rect(in: label),
            selectionRect: selection.flatMap { atomSliceRect(inCellPath: $0.path, atomRange: $0.range, converted: converted, in: label) }
        )
    }

    /// Maps a point in `label`'s top-left view coordinate space to the deepest cell and atom-boundary cursor.
    /// ponytail: splits intra-cell insertion slots at each FormulaNode's rendered horizontal midpoint;
    /// multi-digit numbers remain single FormulaNodes per SPEC §1.1 & §2, and ghost delimiters add no slot.
    @MainActor
    public static func hitTestCursor(
        at point: CGPoint,
        converted: ConvertedFormula,
        snapshot: EditorSnapshot,
        in label: MTMathUILabel
    ) -> Cursor {
        let overlay = resolve(converted: converted, snapshot: snapshot, in: label)
        guard !snapshot.expression.isEmpty, let rootDisplay = label.displayList else {
            return Cursor(path: [], position: 0)
        }

        var currentPath: [CursorPath] = []
        while true {
            let directChildren = overlay.cells.filter {
                $0.path.count == currentPath.count + 1 && Array($0.path.dropLast()) == currentPath
            }
            let directHits = directChildren.filter { $0.rect.insetBy(dx: -2, dy: -2).contains(point) }
            if let best = directHits.min(by: { lhs, rhs in
                let lhsInRaw = lhs.rawRect.contains(point)
                let rhsInRaw = rhs.rawRect.contains(point)
                if lhsInRaw != rhsInRaw { return lhsInRaw }
                let lhsInRect = lhs.rect.contains(point)
                let rhsInRect = rhs.rect.contains(point)
                if lhsInRect != rhsInRect { return lhsInRect }
                let lhsDist = squaredDistance(from: point, to: lhs.rawRect)
                let rhsDist = squaredDistance(from: point, to: rhs.rawRect)
                if abs(lhsDist - rhsDist) > 0.01 { return lhsDist < rhsDist }
                return (lhs.rawRect.width * lhs.rawRect.height) < (rhs.rawRect.width * rhs.rawRect.height)
            }) {
                currentPath = best.path
                continue
            }

            // Wide-fraction fallback: tap horizontally inside fraction above/below bar outside narrow num/den rect
            if let currentNodes = formulaNodes(in: snapshot.expression, at: currentPath) {
                var matchedFractionSlot: [CursorPath]?
                for (atomIndex, node) in currentNodes.enumerated() {
                    guard case .fraction = node else { continue }
                    let numPath = currentPath + [CursorPath(atom: atomIndex, slot: .numerator)]
                    let denPath = currentPath + [CursorPath(atom: atomIndex, slot: .denominator)]
                    guard let numCell = overlay.cell(at: numPath),
                          let denCell = overlay.cell(at: denPath) else { continue }
                    let fracBounds = numCell.rect.union(denCell.rect).insetBy(dx: -2, dy: -4)
                    if fracBounds.contains(point) {
                        let barMidY = (numCell.rect.maxY + denCell.rect.minY) / 2
                        matchedFractionSlot = (point.y <= barMidY) ? numPath : denPath
                        break
                    }
                }
                if let matchedFractionSlot {
                    currentPath = matchedFractionSlot
                    continue
                }
            }
            break
        }

        guard let nodes = formulaNodes(in: snapshot.expression, at: currentPath), !nodes.isEmpty,
              let desc = converted.descriptor(for: currentPath),
              let listDisplay = findCellDisplay(for: currentPath, converted: converted, rootDisplay: rootDisplay) else {
            return Cursor(path: currentPath, position: 0)
        }

        for index in 0..<nodes.count {
            let span = horizontalSpanForNode(
                at: index,
                nodes: nodes,
                desc: desc,
                cellPath: currentPath,
                resolvedCells: overlay.cells,
                listDisplay: listDisplay,
                converted: converted,
                in: label
            )
            let midX = (span.minX + span.maxX) / 2
            if point.x < midX {
                return Cursor(path: currentPath, position: index)
            }
        }
        return Cursor(path: currentPath, position: nodes.count)
    }

    @MainActor
    public static func atomSliceRect(
        inCellPath cellPath: [CursorPath],
        atomRange: Range<Int>,
        converted: ConvertedFormula,
        in label: MTMathUILabel
    ) -> CGRect? {
        synchronizeDisplayLayout(in: label, for: converted.mathList)
        guard !atomRange.isEmpty,
              let rootDisplay = label.displayList,
              let desc = converted.descriptor(for: cellPath),
              let listDisplay = findCellDisplay(for: cellPath, converted: converted, rootDisplay: rootDisplay) else {
            return nil
        }

        let clampedLower = max(0, min(atomRange.lowerBound, desc.nodeMTAtomRanges.count - 1))
        let clampedUpper = max(clampedLower, min(atomRange.upperBound - 1, desc.nodeMTAtomRanges.count - 1))
        guard desc.nodeMTAtomRanges.indices.contains(clampedLower),
              desc.nodeMTAtomRanges.indices.contains(clampedUpper) else {
            return nil
        }

        let mtStart = desc.nodeMTAtomRanges[clampedLower].lowerBound
        let mtEnd = desc.nodeMTAtomRanges[clampedUpper].upperBound

        var unionRect: CGRect?
        for sub in listDisplay.subDisplays {
            if let scriptDisp = sub as? MTMathListDisplay, scriptDisp.type != .regular {
                continue
            }
            guard sub.range.location != NSNotFound else { continue }
            let subStart = sub.range.location
            let subEnd = NSMaxRange(sub.range)
            if subEnd > mtStart && subStart < mtEnd {
                let r = sub.rect(in: label)
                unionRect = unionRect.map { $0.union(r) } ?? r
            }
        }
        return unionRect ?? listDisplay.rect(in: label)
    }

    @MainActor
    public static func applyDisplayColors(converted: ConvertedFormula, in label: MTMathUILabel) {
        guard let rootDisplay = label.displayList else { return }

        // Make empty placeholder squares transparent so Canvas draws clean dashed borders
        for desc in converted.cells where desc.isEmpty && !desc.path.isEmpty {
            if let cellDisplay = findCellDisplay(for: desc.path, converted: converted, rootDisplay: rootDisplay) {
                for sub in cellDisplay.subDisplays {
                    sub.localTextColor = MTColor.clear
                }
            }
        }

        // Color ghost closing parentheses with semantic ghost color
        let ghostColor = SemanticColors.mtColor("ghost")
        for ghost in converted.ghostParens {
            if let parentDisplay = findCellDisplay(for: ghost.parentCellPath, converted: converted, rootDisplay: rootDisplay),
               let innerDisplay = findDisplay(coveringMTAtom: ghost.innerMTAtomIndex, in: parentDisplay) as? MTMathListDisplay,
               let closeGlyph = innerDisplay.subDisplays.last {
                closeGlyph.localTextColor = ghostColor
            }
        }
    }

    @MainActor
    private static func adjustedCellRect(
        raw: CGRect,
        isEmpty: Bool,
        path: [CursorPath],
        converted: ConvertedFormula,
        rootDisplay: MTMathListDisplay,
        label: MTMathUILabel
    ) -> CGRect {
        guard isEmpty else {
            return raw.insetBy(dx: -3, dy: -2)
        }
        let minSide: CGFloat = 24
        let targetW = max(raw.width + 6, minSide)
        var minY = raw.midY - max(raw.height, minSide) / 2
        var maxY = raw.midY + max(raw.height, minSide) / 2

        // Prevent empty numerator/denominator frame from crossing the fraction bar
        if let lastStep = path.last, (lastStep.slot == .numerator || lastStep.slot == .denominator) {
            let parentPath = Array(path.dropLast())
            if let parentDesc = converted.descriptor(for: parentPath),
               parentDesc.nodeMTAtomRanges.indices.contains(lastStep.atom),
               let parentDisplay = findCellDisplay(for: parentPath, converted: converted, rootDisplay: rootDisplay),
               let fracDisplay = findFractionDisplay(
                   coveringMTAtom: parentDesc.nodeMTAtomRanges[lastStep.atom].lowerBound,
                   in: parentDisplay
               ),
               let num = fracDisplay.numerator,
               let den = fracDisplay.denominator {
                let numR = num.rect(in: label)
                let denR = den.rect(in: label)
                let barMidY = (numR.maxY + denR.minY) / 2
                if lastStep.slot == .numerator {
                    maxY = min(maxY, barMidY - 1.5)
                    minY = min(minY, maxY - 18)
                } else {
                    minY = max(minY, barMidY + 1.5)
                    maxY = max(maxY, minY + 18)
                }
            }
        } else if let lastStep = path.last, (lastStep.slot == .upper || lastStep.slot == .lower) {
            let parentPath = Array(path.dropLast())
            if let parentDesc = converted.descriptor(for: parentPath),
               parentDesc.nodeMTAtomRanges.indices.contains(lastStep.atom),
               let parentDisplay = findCellDisplay(for: parentPath, converted: converted, rootDisplay: rootDisplay) {
                let opAtomIndex = parentDesc.nodeMTAtomRanges[lastStep.atom].lowerBound
                if let upper = findLimitOrScriptDisplay(coveringMTAtom: opAtomIndex, isUpper: true, in: parentDisplay),
                   let lower = findLimitOrScriptDisplay(coveringMTAtom: opAtomIndex, isUpper: false, in: parentDisplay) {
                    let upperR = upper.rect(in: label)
                    let lowerR = lower.rect(in: label)
                    let midY = (upperR.maxY + lowerR.minY) / 2
                    if lastStep.slot == .upper {
                        maxY = min(maxY, midY - 1.5)
                        minY = min(minY, maxY - 18)
                    } else {
                        minY = max(minY, midY + 1.5)
                        maxY = max(maxY, minY + 18)
                    }
                }
            }
        }

        return CGRect(
            x: raw.midX - targetW / 2,
            y: minY,
            width: targetW,
            height: max(18, maxY - minY)
        )
    }

    @MainActor
    private static func computeCursorRect(
        snapshot: EditorSnapshot,
        converted: ConvertedFormula,
        resolvedCells: [ResolvedCell],
        rootDisplay: MTMathListDisplay,
        label: MTMathUILabel
    ) -> CGRect {
        let cursor = snapshot.cursor

        if let activeResolved = resolvedCells.first(where: { $0.path == cursor.path }), activeResolved.isEmpty {
            let h = max(16, min(activeResolved.rawRect.height, activeResolved.rect.height - 4))
            return CGRect(
                x: activeResolved.rect.midX - 1,
                y: activeResolved.rect.midY - h / 2,
                width: 2,
                height: h
            )
        }

        guard let activeDesc = converted.descriptor(for: cursor.path),
              let listDisplay = findCellDisplay(for: cursor.path, converted: converted, rootDisplay: rootDisplay) else {
            let h = max(24, label.fontSize * 1.05)
            return CGRect(x: 16, y: (label.bounds.height - h) / 2, width: 2, height: h)
        }

        if activeDesc.isEmpty {
            let h = max(24, label.fontSize * 1.05)
            return CGRect(x: 16, y: (label.bounds.height - h) / 2, width: 2, height: h)
        }

        let listRect = listDisplay.rect(in: label)
        let cursorHeight = max(18, min(listRect.height, label.fontSize * 1.15))

        let cursorX: CGFloat
        if cursor.position <= 0 {
            cursorX = max(4, listRect.minX - 2)
        } else if cursor.position >= activeDesc.nodeCount {
            cursorX = listRect.maxX + 2
        } else if let nodes = formulaNodes(in: snapshot.expression, at: cursor.path),
                  nodes.indices.contains(cursor.position - 1) {
            let prevSpan = horizontalSpanForNode(
                at: cursor.position - 1,
                nodes: nodes,
                desc: activeDesc,
                cellPath: cursor.path,
                resolvedCells: resolvedCells,
                listDisplay: listDisplay,
                converted: converted,
                in: label
            )
            cursorX = prevSpan.maxX + 1
        } else {
            cursorX = listRect.maxX + 2
        }

        return CGRect(
            x: cursorX,
            y: listRect.midY - cursorHeight / 2,
            width: 2,
            height: cursorHeight
        )
    }

    @MainActor
    private static func horizontalSpanForNode(
        at index: Int,
        nodes: [FormulaNode],
        desc: CellDescriptor,
        cellPath: [CursorPath],
        resolvedCells: [ResolvedCell],
        listDisplay: MTMathListDisplay,
        converted: ConvertedFormula,
        in label: MTMathUILabel
    ) -> (minX: CGFloat, maxX: CGFloat) {
        guard desc.nodeMTAtomRanges.indices.contains(index) else {
            let r = listDisplay.rect(in: label)
            return (r.minX, r.maxX)
        }
        let mtRange = desc.nodeMTAtomRanges[index]

        if let ctLine = findDisplay(coveringMTAtom: mtRange.lowerBound, in: listDisplay) as? MTCTLineDisplay,
           ctLine.range.length > mtRange.count {
            let subRect = ctLine.rect(in: label)
            let nucleus = ctLine.atoms.first?.nucleus ?? ""
            var charStart = 0
            for prev in 0..<index where desc.nodeMTAtomRanges.indices.contains(prev) {
                if desc.nodeMTAtomRanges[prev].lowerBound >= ctLine.range.location {
                    charStart += renderedCharacterCount(of: nodes[prev])
                }
            }
            let charEnd = charStart + renderedCharacterCount(of: nodes[index])
            let uStart = utf16Offset(in: nucleus, characterOffset: charStart)
            let uEnd = utf16Offset(in: nucleus, characterOffset: charEnd)
            let x0 = subRect.minX + CTLineGetOffsetForStringIndex(ctLine.line, uStart, nil)
            let x1 = subRect.minX + CTLineGetOffsetForStringIndex(ctLine.line, uEnd, nil)
            return (min(x0, x1), max(x0, x1))
        }

        var rect = atomSliceRect(
            inCellPath: cellPath,
            atomRange: index..<(index + 1),
            converted: converted,
            in: label
        ) ?? listDisplay.rect(in: label)

        for child in resolvedCells where child.path.count == cellPath.count + 1
            && Array(child.path.dropLast()) == cellPath
            && child.path.last?.atom == index {
            rect = rect.union(child.rawRect)
        }
        return (rect.minX, rect.maxX)
    }

    private static func renderedCharacterCount(of node: FormulaNode) -> Int {
        switch node {
        case let .number(text):
            return max(1, text.count)
        case let .variable(name):
            return (name == "pi" || name == "π") ? 1 : max(1, name.count)
        default:
            return 1
        }
    }

    private static func utf16Offset(in text: String, characterOffset: Int) -> Int {
        let clamped = max(0, min(characterOffset, text.count))
        let idx = text.index(text.startIndex, offsetBy: clamped)
        return idx.utf16Offset(in: text)
    }

    private static func squaredDistance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let cx = min(max(point.x, rect.minX), rect.maxX)
        let cy = min(max(point.y, rect.minY), rect.maxY)
        let dx = point.x - cx
        let dy = point.y - cy
        return dx * dx + dy * dy
    }

    private static func formulaNodes(in root: [FormulaNode], at path: [CursorPath]) -> [FormulaNode]? {
        var current = root
        for step in path {
            guard current.indices.contains(step.atom) else { return nil }
            switch (current[step.atom], step.slot) {
            case let (.fraction(num, _), .numerator): current = num
            case let (.fraction(_, den), .denominator): current = den
            case let (.function(_, arg, _), .argument): current = arg
            case let (.paren(content, _), .content), let (.abs(content, _), .content): current = content
            case let (.power(base, _), .base): current = base
            case let (.power(_, exponent), .exponent): current = exponent
            case let (.radical(index?, _), .index): current = index
            case let (.radical(_, radicand), .radicand): current = radicand
            case let (.log(base?, _), .base): current = base
            case let (.log(_, argument), .argument): current = argument
            case let (.integral(lower, _, _, _), .lower), let (.sum(lower, _, _), .lower): current = lower
            case let (.integral(_, upper, _, _), .upper), let (.sum(_, upper, _), .upper): current = upper
            case let (.integral(_, _, body, _), .body),
                 let (.sum(_, _, body), .body),
                 let (.derivative(_, body), .body):
                current = body
            default:
                return nil
            }
        }
        return current
    }

    @MainActor
    internal static func findCellDisplay(
        for path: [CursorPath],
        converted: ConvertedFormula,
        rootDisplay: MTMathListDisplay
    ) -> MTMathListDisplay? {
        var currentDisplay = rootDisplay
        var currentPath: [CursorPath] = []

        for step in path {
            guard let parentDesc = converted.descriptor(for: currentPath),
                  parentDesc.nodeMTAtomRanges.indices.contains(step.atom) else {
                return nil
            }
            let atomRange = parentDesc.nodeMTAtomRanges[step.atom]

            switch step.slot {
            case .numerator, .denominator:
                guard let fracDisplay = findFractionDisplay(coveringMTAtom: atomRange.lowerBound, in: currentDisplay),
                      let next = (step.slot == .numerator ? fracDisplay.numerator : fracDisplay.denominator) else {
                    return nil
                }
                currentDisplay = next

            case .argument, .content:
                let innerIndex = atomRange.upperBound - 1
                guard let argList = findInnerListDisplay(coveringMTAtom: innerIndex, in: currentDisplay) else {
                    return nil
                }
                currentDisplay = argList

            case .base:
                if let logBase = findScriptListDisplay(
                    afterBaseCoveringMTAtom: atomRange.lowerBound,
                    scriptType: .ssubscript,
                    in: currentDisplay
                ) {
                    currentDisplay = logBase
                } else if let powerBase = findInnerListDisplay(
                    coveringMTAtom: atomRange.lowerBound,
                    in: currentDisplay
                ) {
                    currentDisplay = powerBase
                } else {
                    return nil
                }

            case .exponent:
                guard let expList = findScriptListDisplay(
                    afterBaseCoveringMTAtom: atomRange.lowerBound,
                    scriptType: .superscript,
                    in: currentDisplay
                ) else {
                    return nil
                }
                currentDisplay = expList

            case .index, .radicand:
                guard let radDisplay = findRadicalDisplay(coveringMTAtom: atomRange.lowerBound, in: currentDisplay),
                      let next = (step.slot == .index ? radDisplay.degree : radDisplay.radicand) else {
                    return nil
                }
                currentDisplay = next

            case .lower, .upper:
                guard let limitList = findLimitOrScriptDisplay(
                    coveringMTAtom: atomRange.lowerBound,
                    isUpper: step.slot == .upper,
                    in: currentDisplay
                ) else {
                    return nil
                }
                currentDisplay = limitList

            case .body:
                let bodyIndex = min(atomRange.lowerBound + 1, atomRange.upperBound - 1)
                guard let bodyList = findInnerListDisplay(coveringMTAtom: bodyIndex, in: currentDisplay) else {
                    return nil
                }
                currentDisplay = bodyList
            }

            currentPath.append(step)
        }

        return currentDisplay
    }

    @MainActor
    private static func findInnerListDisplay(
        coveringMTAtom mtAtomIndex: Int,
        in listDisplay: MTMathListDisplay
    ) -> MTMathListDisplay? {
        guard let innerWrapper = findDisplay(coveringMTAtom: mtAtomIndex, in: listDisplay) as? MTMathListDisplay else {
            return nil
        }
        return innerWrapper.subDisplays.compactMap({ $0 as? MTMathListDisplay }).first
    }

    @MainActor
    private static func findRadicalDisplay(
        coveringMTAtom mtAtomIndex: Int,
        in listDisplay: MTMathListDisplay
    ) -> MTRadicalDisplay? {
        guard let disp = findDisplay(coveringMTAtom: mtAtomIndex, in: listDisplay) else {
            return nil
        }
        if let rad = disp as? MTRadicalDisplay {
            return rad
        }
        if let wrapper = disp as? MTMathListDisplay {
            for sub in wrapper.subDisplays {
                if let rad = sub as? MTRadicalDisplay {
                    return rad
                }
            }
        }
        return nil
    }

    @MainActor
    private static func findLargeOpLimitsDisplay(
        coveringMTAtom mtAtomIndex: Int,
        in listDisplay: MTMathListDisplay
    ) -> MTLargeOpLimitsDisplay? {
        guard let disp = findDisplay(coveringMTAtom: mtAtomIndex, in: listDisplay) else {
            return nil
        }
        if let largeOp = disp as? MTLargeOpLimitsDisplay {
            return largeOp
        }
        if let wrapper = disp as? MTMathListDisplay {
            for sub in wrapper.subDisplays {
                if let largeOp = sub as? MTLargeOpLimitsDisplay {
                    return largeOp
                }
            }
        }
        return nil
    }

    @MainActor
    private static func findLimitOrScriptDisplay(
        coveringMTAtom mtAtomIndex: Int,
        isUpper: Bool,
        in listDisplay: MTMathListDisplay
    ) -> MTMathListDisplay? {
        if let largeOp = findLargeOpLimitsDisplay(coveringMTAtom: mtAtomIndex, in: listDisplay),
           let limit = (isUpper ? largeOp.upperLimit : largeOp.lowerLimit) {
            return limit
        }
        return findScriptListDisplay(
            afterBaseCoveringMTAtom: mtAtomIndex,
            scriptType: isUpper ? .superscript : .ssubscript,
            in: listDisplay
        )
    }

    @MainActor
    private static func findScriptListDisplay(
        afterBaseCoveringMTAtom mtAtomIndex: Int,
        scriptType: MTMathListDisplay.LinePosition,
        in listDisplay: MTMathListDisplay
    ) -> MTMathListDisplay? {
        guard let baseIndex = listDisplay.subDisplays.firstIndex(where: { sub in
            if let scriptDisp = sub as? MTMathListDisplay, scriptDisp.type != .regular {
                return false
            }
            guard sub.range.location != NSNotFound else { return false }
            return NSLocationInRange(mtAtomIndex, sub.range)
        }) else {
            return nil
        }

        var idx = baseIndex + 1
        while idx < listDisplay.subDisplays.count,
              let scriptWrapper = listDisplay.subDisplays[idx] as? MTMathListDisplay,
              scriptWrapper.type != .regular {
            if scriptWrapper.type == scriptType {
                return scriptWrapper.subDisplays.compactMap({ $0 as? MTMathListDisplay }).first ?? scriptWrapper
            }
            idx += 1
        }
        return nil
    }

    @MainActor
    private static func findFractionDisplay(
        coveringMTAtom mtAtomIndex: Int,
        in listDisplay: MTMathListDisplay
    ) -> MTFractionDisplay? {
        guard let disp = findDisplay(coveringMTAtom: mtAtomIndex, in: listDisplay) else {
            return nil
        }
        if let frac = disp as? MTFractionDisplay {
            return frac
        }
        if let wrapper = disp as? MTMathListDisplay {
            for sub in wrapper.subDisplays {
                if let frac = sub as? MTFractionDisplay {
                    return frac
                }
            }
        }
        return nil
    }

    @MainActor
    private static func findDisplay(
        coveringMTAtom mtAtomIndex: Int,
        in listDisplay: MTMathListDisplay
    ) -> MTDisplay? {
        for sub in listDisplay.subDisplays {
            if let scriptDisp = sub as? MTMathListDisplay, scriptDisp.type != .regular {
                continue
            }
            guard sub.range.location != NSNotFound else { continue }
            if NSLocationInRange(mtAtomIndex, sub.range) {
                return sub
            }
        }
        return nil
    }
}

public struct AbsorbVisualOverlay: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case flash(rect: CGRect)
        case fly(currentRect: CGRect, text: String, fractionOpacity: Double)
    }
    public let phase: Phase

    public init(phase: Phase) {
        self.phase = phase
    }
}

public struct CellOverlay: View {
    public let model: CellOverlayModel
    public let cursorVisible: Bool
    public let absorbOverlay: AbsorbVisualOverlay?

    public init(
        model: CellOverlayModel,
        cursorVisible: Bool = true,
        absorbOverlay: AbsorbVisualOverlay? = nil
    ) {
        self.model = model
        self.cursorVisible = cursorVisible
        self.absorbOverlay = absorbOverlay
    }

    public var body: some View {
        Canvas { context, _ in
            if let rect = model.selectionRect {
                context.fill(Path(roundedRect: rect.insetBy(dx: -1, dy: -1), cornerRadius: 3), with: .color(SemanticColors.accent.opacity(0.25)))
            }
            for cell in model.cells {
                let rounded = Path(roundedRect: cell.rect, cornerRadius: 5)
                if cell.drawsActiveBackground {
                    context.fill(rounded, with: .color(SemanticColors.cellActiveBg))
                }
                if cell.drawsDashedBorder {
                    let strokeColor = cell.isActive ? SemanticColors.cellActiveLine : SemanticColors.cellLine
                    context.stroke(
                        rounded,
                        with: .color(strokeColor),
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                    )
                } else if cell.drawsSolidBorder {
                    context.stroke(
                        rounded,
                        with: .color(SemanticColors.cellActiveLine),
                        style: StrokeStyle(lineWidth: 1.5)
                    )
                }
            }

            if let absorbOverlay {
                switch absorbOverlay.phase {
                case let .flash(rect):
                    let flashPath = Path(roundedRect: rect.insetBy(dx: -3, dy: -2), cornerRadius: 4)
                    context.fill(flashPath, with: .color(SemanticColors.absorbFlash))
                case let .fly(currentRect, text, _):
                    let resolvedText = context.resolve(
                        Text(text)
                            .font(.system(size: max(18, currentRect.height * 0.85), design: .serif))
                            .foregroundStyle(SemanticColors.ink)
                    )
                    context.draw(resolvedText, at: CGPoint(x: currentRect.midX, y: currentRect.midY), anchor: .center)
                }
            }

            if cursorVisible && model.cursorRect.height > 0 {
                let cursorPath = Path(roundedRect: model.cursorRect, cornerRadius: 1)
                context.fill(cursorPath, with: .color(SemanticColors.accent))
            }
        }
        .allowsHitTesting(false)
    }
}

public extension CalculatorScreenModel {
    @discardableResult
    func tapFormula(at point: CGPoint, in label: MTMathUILabel) -> Cursor {
        let converted = SnapshotToMathList.convert(editor.snapshot)
        let target = CellOverlayModel.hitTestCursor(
            at: point,
            converted: converted,
            snapshot: editor.snapshot,
            in: label
        )
        _ = moveCursor(to: target)
        return editor.cursor
    }

    func handleTrackpad(_ event: TrackpadEvent, in label: MTMathUILabel?) {
        guard let label else {
            handleTrackpad(event)
            return
        }
        switch event {
        case .began:
            isTrackpadActive = true
            trackpadAnchorCursor = editor.cursor
            let converted = SnapshotToMathList.convert(editor.snapshot)
            let overlay = CellOverlayModel.resolve(converted: converted, snapshot: editor.snapshot, in: label)
            trackpadAnchorCoords = (x: Double(overlay.cursorRect.midX), y: Double(overlay.cursorRect.midY))
            onStateChange?()

        case let .moved(dx, dy):
            guard isTrackpadActive else { return }
            let anchor: (x: Double, y: Double)
            if let existing = trackpadAnchorCoords {
                anchor = existing
            } else {
                let converted = SnapshotToMathList.convert(editor.snapshot)
                let overlay = CellOverlayModel.resolve(converted: converted, snapshot: editor.snapshot, in: label)
                let computed = (x: Double(overlay.cursorRect.midX), y: Double(overlay.cursorRect.midY))
                trackpadAnchorCoords = computed
                anchor = computed
            }
            let targetPoint = CGPoint(x: anchor.x + dx, y: anchor.y + dy)
            let converted = SnapshotToMathList.convert(editor.snapshot)
            let targetCursor = CellOverlayModel.hitTestCursor(
                at: targetPoint,
                converted: converted,
                snapshot: editor.snapshot,
                in: label
            )
            _ = moveCursor(to: targetCursor)

        case .ended:
            handleTrackpad(.ended)
        }
    }
}
#endif
