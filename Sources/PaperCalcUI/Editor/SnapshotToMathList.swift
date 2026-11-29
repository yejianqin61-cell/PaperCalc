#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import Foundation
import MathEditorCore
import SwiftMath

public struct CellDescriptor: Equatable, Sendable {
    public let path: [CursorPath]
    public let isEmpty: Bool
    public let isActive: Bool
    public let nodeCount: Int
    public let nodeMTAtomRanges: [Range<Int>]

    public init(
        path: [CursorPath],
        isEmpty: Bool,
        isActive: Bool,
        nodeCount: Int,
        nodeMTAtomRanges: [Range<Int>]
    ) {
        self.path = path
        self.isEmpty = isEmpty
        self.isActive = isActive
        self.nodeCount = nodeCount
        self.nodeMTAtomRanges = nodeMTAtomRanges
    }
}

public struct GhostParenLocation: Equatable, Sendable {
    public let parentCellPath: [CursorPath]
    public let innerMTAtomIndex: Int

    public init(parentCellPath: [CursorPath], innerMTAtomIndex: Int) {
        self.parentCellPath = parentCellPath
        self.innerMTAtomIndex = innerMTAtomIndex
    }
}

public struct ConvertedFormula {
    public let mathList: MTMathList
    public let cells: [CellDescriptor]
    public let ghostParens: [GhostParenLocation]

    public init(mathList: MTMathList, cells: [CellDescriptor], ghostParens: [GhostParenLocation]) {
        self.mathList = mathList
        self.cells = cells
        self.ghostParens = ghostParens
    }

    public func descriptor(for path: [CursorPath]) -> CellDescriptor? {
        cells.first { $0.path == path }
    }
}

@MainActor
public enum SnapshotToMathList {
    public static func convert(_ snapshot: EditorSnapshot) -> ConvertedFormula {
        var cells: [CellDescriptor] = []
        var ghostParens: [GhostParenLocation] = []
        let rootList = buildCell(
            nodes: snapshot.expression,
            path: [],
            activeCursorPath: snapshot.cursor.path,
            cells: &cells,
            ghostParens: &ghostParens
        )
        return ConvertedFormula(mathList: rootList, cells: cells, ghostParens: ghostParens)
    }

    private static func buildCell(
        nodes: [FormulaNode],
        path: [CursorPath],
        activeCursorPath: [CursorPath],
        cells: inout [CellDescriptor],
        ghostParens: inout [GhostParenLocation]
    ) -> MTMathList {
        let list = MTMathList()
        var ranges: [Range<Int>] = []

        if nodes.isEmpty {
            if !path.isEmpty {
                list.add(MTMathAtomFactory.placeholder())
            }
        } else {
            for (index, node) in nodes.enumerated() {
                let start = list.atoms.count
                appendNode(
                    node,
                    at: index,
                    inCellPath: path,
                    to: list,
                    activeCursorPath: activeCursorPath,
                    cells: &cells,
                    ghostParens: &ghostParens
                )
                ranges.append(start..<list.atoms.count)
            }
        }

        cells.append(
            CellDescriptor(
                path: path,
                isEmpty: nodes.isEmpty,
                isActive: path == activeCursorPath,
                nodeCount: nodes.count,
                nodeMTAtomRanges: ranges
            )
        )
        return list
    }

    private static func appendNode(
        _ node: FormulaNode,
        at nodeIndex: Int,
        inCellPath path: [CursorPath],
        to list: MTMathList,
        activeCursorPath: [CursorPath],
        cells: inout [CellDescriptor],
        ghostParens: inout [GhostParenLocation]
    ) {
        switch node {
        case let .number(text):
            list.add(MTMathAtom(type: .number, value: text))

        case let .variable(name):
            if name == "pi" || name == "π", let pi = MTMathAtomFactory.atom(forLatexSymbol: "pi") {
                list.add(pi)
            } else {
                list.add(MTMathAtom(type: .variable, value: name))
            }

        case let .operatorSymbol(op):
            switch op {
            case "+":
                list.add(MTMathAtom(type: .binaryOperator, value: "+"))
            case "-", "−":
                list.add(MTMathAtom(type: .binaryOperator, value: "\u{2212}"))
            case "*", "×":
                list.add(MTMathAtomFactory.times())
            case "/", "÷":
                list.add(MTMathAtomFactory.divide())
            case "=":
                list.add(MTMathAtom(type: .relation, value: "="))
            case "(":
                list.add(MTMathAtom(type: .open, value: "("))
            case ")":
                list.add(MTMathAtom(type: .close, value: ")"))
            default:
                list.add(MTMathAtom(type: .ordinary, value: op))
            }

        case let .fraction(numeratorNodes, denominatorNodes):
            let numPath = path + [CursorPath(atom: nodeIndex, slot: .numerator)]
            let denPath = path + [CursorPath(atom: nodeIndex, slot: .denominator)]
            let numList = buildCell(
                nodes: numeratorNodes,
                path: numPath,
                activeCursorPath: activeCursorPath,
                cells: &cells,
                ghostParens: &ghostParens
            )
            let denList = buildCell(
                nodes: denominatorNodes,
                path: denPath,
                activeCursorPath: activeCursorPath,
                cells: &cells,
                ghostParens: &ghostParens
            )
            list.add(MTMathAtomFactory.fraction(withNumerator: numList, denominator: denList))

        case let .function(name, argumentNodes, closeState):
            let fnAtom = MTMathAtomFactory.operatorWithName(name, limits: false)
            list.add(fnAtom)

            let argPath = path + [CursorPath(atom: nodeIndex, slot: .argument)]
            let argList = buildCell(
                nodes: argumentNodes,
                path: argPath,
                activeCursorPath: activeCursorPath,
                cells: &cells,
                ghostParens: &ghostParens
            )
            let inner = MTInner()
            inner.leftBoundary = MTMathAtomFactory.boundary(forDelimiter: "(")
            inner.innerList = argList
            inner.rightBoundary = MTMathAtomFactory.boundary(forDelimiter: ")")
            let innerIndex = list.atoms.count
            list.add(inner)
            if closeState == .ghost {
                ghostParens.append(GhostParenLocation(parentCellPath: path, innerMTAtomIndex: innerIndex))
            }

        case let .paren(contentNodes, closeState):
            let contentPath = path + [CursorPath(atom: nodeIndex, slot: .content)]
            let contentList = buildCell(
                nodes: contentNodes,
                path: contentPath,
                activeCursorPath: activeCursorPath,
                cells: &cells,
                ghostParens: &ghostParens
            )
            let inner = MTInner()
            inner.leftBoundary = MTMathAtomFactory.boundary(forDelimiter: "(")
            inner.innerList = contentList
            inner.rightBoundary = MTMathAtomFactory.boundary(forDelimiter: ")")
            let innerIndex = list.atoms.count
            list.add(inner)
            if closeState == .ghost {
                ghostParens.append(GhostParenLocation(parentCellPath: path, innerMTAtomIndex: innerIndex))
            }
        }
    }
}
#endif
