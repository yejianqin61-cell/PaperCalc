import XCTest
import MathEditorCore
import PaperCalcUI

final class GraphDemoTests: XCTestCase {
    func testCancelledHighDegreeTrigonometricArgumentsUseTheirTrueDegree() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let argument: [FormulaNode] = [x, .operatorSymbol("+"), square, .operatorSymbol("-"), square]
        let normalized = try PolynomialGraph(snapshot: EditorSnapshot(expression: argument, cursor: Cursor()))
        XCTAssertEqual(normalized.exactCoefficients, ["0", "1"])
        let viewport = GraphViewport(xMin: -100, xMax: 100, yMin: -10, yMax: 10)
        let snapshot = EditorSnapshot(expression: [.function("tan", argument, close: .real)], cursor: Cursor())
        let tangent = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        XCTAssertFalse(tangent.hasNonlinearArgument)
        XCTAssertEqual(tangent.plotDomains(in: viewport).count, 3)
        XCTAssertEqual(tangent.features(in: viewport).map(\.x), [0])

        let invalid: [FormulaNode] = [x, .operatorSymbol("+"), .number("0"), .operatorSymbol("*"), .fraction([.number("1")], [.number("0")])]
        XCTAssertNil(TrigonometricGraph(snapshot: EditorSnapshot(expression: [.function("tan", invalid, close: .real)], cursor: Cursor()), degrees: true))
    }
    func testNonlinearSineMarksRootAndExtremumAtSamePoint() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 1)
        for (argument, extremum): ([FormulaNode], PolynomialGraphFeature.Kind) in [([square], .minimum), ([.operatorSymbol("-"), square], .maximum)] {
            for degrees in [false, true] {
                let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real)], cursor: Cursor())
                let graph = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: degrees))
                let features = graph.features(in: viewport)
                XCTAssertEqual(Set(features.map(\.kind)), Set([.root, extremum]))
                XCTAssertEqual(features.count, 2)
                XCTAssertTrue(features.allSatisfy { $0.x == 0 && $0.y == 0 })
                let model = GraphDemoModel(viewport: viewport, showingEditorPolynomial: true, editorTrigonometric: graph)
                let annotations = model.editorFeatureAnnotations
                XCTAssertEqual(annotations.count, 1)
                XCTAssertEqual(Set(annotations[0].kinds), Set([.root, extremum]))
                XCTAssertTrue(annotations[0].label.contains("根"))
                XCTAssertTrue(annotations[0].label.contains(extremum == .minimum ? "极小" : "极大"))
                let intersections = graph.intersections(with: zero, in: viewport)
                XCTAssertEqual(intersections.count, 1)
                XCTAssertEqual(intersections.first?.x, 0)
            }
        }
    }
    func testDistinctGraphFeatureAnnotationsStaySeparate() throws {
        let expression: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: expression, cursor: Cursor()))
        let model = GraphDemoModel(editorPolynomial: graph, showingEditorPolynomial: true)
        let annotations = model.editorFeatureAnnotations
        XCTAssertEqual(annotations.count, 3)
        XCTAssertEqual(annotations.filter { $0.kinds == [.root] }.count, 2)
        XCTAssertEqual(annotations.filter { $0.kinds == [.minimum] }.count, 1)
    }
    func testExactSampledTrigonometricIntersectionsAreIsolatedAndNotDuplicated() throws {
        let viewport = GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 1)
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: EditorSnapshot(expression: [.function("sin", [.variable("x")], close: .real)], cursor: Cursor()), degrees: false))
        let line = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.variable("x")], cursor: Cursor()))
        let crossing = sine.intersections(with: line, in: viewport)
        XCTAssertEqual(crossing.count, 1)
        XCTAssertEqual(crossing.first?.x, 0)
        let squared: [FormulaNode] = [.power([.variable("x")], [.number("2")])]
        let squareSine = try XCTUnwrap(TrigonometricGraph(snapshot: EditorSnapshot(expression: [.function("sin", squared, close: .real)], cursor: Cursor()), degrees: false))
        let square = try PolynomialGraph(snapshot: EditorSnapshot(expression: squared, cursor: Cursor()))
        let touching = squareSine.intersections(with: square, in: viewport)
        XCTAssertEqual(touching.count, 1)
        XCTAssertEqual(touching.first?.x, 0)
    }
    func testTrigonometricPolynomialCrossingsAtViewportEndpoints() throws {
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: EditorSnapshot(expression: [.function("sin", [.variable("x")], close: .real)], cursor: Cursor()), degrees: false))
        let halfX = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.fraction([.variable("x")], [.number("2")])], cursor: Cursor()))
        for viewport in [GraphViewport(xMin: 0, xMax: 1, yMin: -1, yMax: 1),
                         GraphViewport(xMin: -1, xMax: 0, yMin: -1, yMax: 1)] {
            let points = sine.intersections(with: halfX, in: viewport)
            XCTAssertEqual(points.count, 1)
            XCTAssertEqual(points.first?.x, 0)
            XCTAssertEqual(points.first?.y, 0)
        }
        let constant = try XCTUnwrap(TrigonometricGraph(snapshot: EditorSnapshot(expression: [.function("sin", [.number("0")], close: .real)], cursor: Cursor()), degrees: false))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        XCTAssertTrue(constant.intersections(with: zero, in: .defaultViewport).isEmpty)
    }
    func testTangentDomainsAndRootsFollowViewportGestures() throws {
        let snapshot = EditorSnapshot(expression: [.function("tan", [.variable("x")], close: .real)], cursor: Cursor())
        let graph = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        let viewport = GraphViewport(xMin: -100, xMax: 100, yMin: -10, yMax: 10)
        var model = GraphDemoModel(viewport: viewport, showingEditorPolynomial: true, editorTrigonometric: graph)
        XCTAssertEqual(model.continuousPlotDomains.count, 3)
        XCTAssertEqual(model.editorFeatures.map(\.x), [0])
        model.applyDrag(from: viewport, translationWidth: -180, translationHeight: 0, plotWidth: 200, plotHeight: 100)
        XCTAssertEqual(model.continuousPlotDomains.count, 3)
        for domain in model.continuousPlotDomains { XCTAssertFalse(domain.contains(90)); XCTAssertFalse(domain.contains(270)) }
        XCTAssertEqual(model.editorFeatures.map(\.x), [180])
        model.zoomByFactor(2)
        XCTAssertEqual(model.continuousPlotDomains.count, 1)
        XCTAssertEqual(model.editorFeatures.map(\.x), [180])
    }
    func testTrigonometricCrossingsFollowComparisonAndViewport() throws {
        let expression = EditorSnapshot(expression: [.function("sin", [.variable("x")], close: .real)], cursor: Cursor())
        let graph = try XCTUnwrap(TrigonometricGraph(snapshot: expression, degrees: false))
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let viewport = GraphViewport(xMin: -4, xMax: 4, yMin: -2, yMax: 2)
        var model = GraphDemoModel(viewport: viewport, showingEditorPolynomial: true, editorTrigonometric: graph)
        model.historyComparison = zero
        model.showingHistoryComparison = true
        XCTAssertEqual(model.comparisonIntersections.count, 3)
        model.viewport = GraphViewport(xMin: 1, xMax: 4, yMin: -2, yMax: 2)
        XCTAssertEqual(model.comparisonIntersections.count, 1)
        XCTAssertEqual(try XCTUnwrap(model.comparisonIntersections.first?.x), .pi, accuracy: 1e-8)
        model.showingHistoryComparison = false
        XCTAssertTrue(model.comparisonIntersections.isEmpty)
        model.showingQuadraticComparison = true
        model.viewport = viewport
        XCTAssertEqual(model.comparisonIntersections.count, 2)
        model.showingEditorPolynomial = false
        XCTAssertTrue(model.comparisonIntersections.isEmpty)
    }
    func testOffsetTrigonometricFeaturesUpdateWithGestures() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("30")]
        let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real)], cursor: Cursor())
        let graph = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        let viewport = GraphViewport(xMin: -120, xMax: 100, yMin: -2, yMax: 2)
        var model = GraphDemoModel(viewport: viewport, showingEditorPolynomial: true, editorTrigonometric: graph)
        XCTAssertEqual(model.editorFeatures.map(\.kind), [.root, .minimum, .root, .maximum, .root])
        for (actual, expected) in zip(model.editorFeatures.map(\.x), [-105.0, -60, -15, 30, 75]) { XCTAssertEqual(actual, expected, accuracy: 1e-10) }
        model.applyDrag(from: viewport, translationWidth: -100, translationHeight: 0, plotWidth: 220, plotHeight: 100)
        XCTAssertEqual(model.editorFeatures.map(\.kind), [.root, .maximum, .root, .minimum, .root])
        for (actual, expected) in zip(model.editorFeatures.map(\.x), [-15.0, 30, 75, 120, 165]) { XCTAssertEqual(actual, expected, accuracy: 1e-10) }
        model.zoomByFactor(2)
        XCTAssertEqual(model.editorFeatures.map(\.kind), [.root, .minimum])
        for (actual, expected) in zip(model.editorFeatures.map(\.x), [75.0, 120]) { XCTAssertEqual(actual, expected, accuracy: 1e-10) }
    }
    func testEditorTrigonometricGraphsRespectAngleMode() throws {
        func snapshot(_ name: String, _ argument: [FormulaNode] = [.variable("x")], _ close: CloseState = .real) -> EditorSnapshot {
            EditorSnapshot(expression: [.function(name, argument, close: close)], cursor: Cursor())
        }
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot("sin"), degrees: true))
        let cosine = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot("cos"), degrees: false))
        XCTAssertEqual(sine.value(at: 90), 1, accuracy: 1e-12)
        XCTAssertEqual(cosine.value(at: .pi), -1, accuracy: 1e-12)
        XCTAssertTrue(sine.value(at: .infinity).isNaN)
        XCTAssertNotNil(TrigonometricGraph(snapshot: snapshot("tan"), degrees: true))
        let affine = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot("sin", [.number("2"), .variable("x"), .operatorSymbol("+"), .number("30")]), degrees: true))
        XCTAssertEqual(affine.value(at: 30), 1, accuracy: 1e-12)
        let fractional = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot("cos", [.fraction([.variable("x")], [.number("2")])]), degrees: false))
        XCTAssertEqual(fractional.value(at: 2 * .pi), -1, accuracy: 1e-12)
        let nonlinear = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot("sin", [.power([.variable("x")], [.number("2")])]), degrees: true))
        XCTAssertTrue(nonlinear.hasNonlinearArgument)
        XCTAssertEqual(nonlinear.value(at: 30.0.squareRoot()), 0.5, accuracy: 1e-12)
        let nonlinearFeatures = nonlinear.features(in: .defaultViewport)
        XCTAssertEqual(nonlinearFeatures.count, 2)
        XCTAssertEqual(Set(nonlinearFeatures.map(\.kind)), Set([.root, .minimum]))
        XCTAssertTrue(nonlinearFeatures.allSatisfy { $0.x == 0 && $0.y == 0 })
        XCTAssertTrue(nonlinear.features(in: GraphViewport(xMin: 0.5, xMax: 2, yMin: -1, yMax: 1)).isEmpty)
        XCTAssertNil(TrigonometricGraph(snapshot: snapshot("sin", [.power([.variable("x")], [.number("17")])]), degrees: true))
        XCTAssertNil(TrigonometricGraph(snapshot: snapshot("sin", [.paren([.variable("x")], close: .ghost)]), degrees: true))
        XCTAssertNil(TrigonometricGraph(snapshot: snapshot("sin", [.variable("x")], .ghost), degrees: true))
        var model = GraphDemoModel(showingEditorPolynomial: true, editorTrigonometric: sine)
        XCTAssertEqual(model.evaluate(at: 90), 1, accuracy: 1e-12)
        XCTAssertEqual(model.continuousPlotDomains, [model.viewport.xDomain])
        XCTAssertEqual(model.editorFeatures.count, 1)
        XCTAssertEqual(model.editorFeatures.first?.kind, .root)
        model.showingQuadraticComparison = true
        XCTAssertEqual(model.comparisonIntersections.count, 2)
        XCTAssertEqual(model.evaluate(at: 90), 1, accuracy: 1e-12)
        XCTAssertEqual(DemoFunction.quadratic.value(at: 0), -1, accuracy: 1e-12)
        model.showingEditorPolynomial = false
        XCTAssertEqual(model.evaluate(at: 0), -1, accuracy: 1e-12)
    }

    func testTangentDomainsExcludePoles() throws {
        let snapshot = EditorSnapshot(expression: [.function("tan", [.variable("x")], close: .real)], cursor: Cursor())
        let degrees = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        let negativeSnapshot = EditorSnapshot(expression: [.function("tan", [.operatorSymbol("-"), .variable("x")], close: .real)], cursor: Cursor())
        let negative = try XCTUnwrap(TrigonometricGraph(snapshot: negativeSnapshot, degrees: true))
        XCTAssertEqual(negative.value(at: 45), -1, accuracy: 1e-12)
        XCTAssertEqual(degrees.value(at: 45), 1, accuracy: 1e-12)
        XCTAssertTrue(degrees.value(at: 90).isNaN)
        let viewport = GraphViewport(xMin: -100, xMax: 100, yMin: -10, yMax: 10)
        let domains = degrees.plotDomains(in: viewport)
        XCTAssertEqual(negative.plotDomains(in: viewport), domains)
        XCTAssertEqual(domains.count, 3)
        for domain in domains { XCTAssertFalse(domain.contains(-90)); XCTAssertFalse(domain.contains(90)) }
        let edge = GraphViewport(xMin: 90.0.nextUp, xMax: 91, yMin: -10, yMax: 10)
        let edgeDomains = degrees.plotDomains(in: edge)
        XCTAssertEqual(edgeDomains.count, 1)
        XCTAssertGreaterThan(try XCTUnwrap(edgeDomains.first?.lowerBound), edge.xMin)
        let model = GraphDemoModel(viewport: viewport, showingEditorPolynomial: true, editorTrigonometric: degrees)
        XCTAssertEqual(model.continuousPlotDomains, domains)
        let wide = GraphViewport(xMin: -200, xMax: 200, yMin: -1, yMax: 1)
        let roots = degrees.features(in: wide)
        XCTAssertEqual(roots.map(\.kind), [.root, .root, .root])
        XCTAssertEqual(roots.map(\.x), [-180, 0, 180])
        XCTAssertTrue(degrees.features(in: GraphViewport(xMin: -200, xMax: 200, yMin: 0.1, yMax: 1)).isEmpty)
        let radians = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: false))
        let radianDomains = radians.plotDomains(in: GraphViewport(xMin: -4, xMax: 4, yMin: -10, yMax: 10))
        XCTAssertEqual(radianDomains.count, 3)
        for domain in radianDomains { XCTAssertFalse(domain.contains(-.pi / 2)); XCTAssertFalse(domain.contains(.pi / 2)) }
        let radianRoots = radians.features(in: GraphViewport(xMin: -4, xMax: 4, yMin: -1, yMax: 1))
        XCTAssertEqual(radianRoots.count, 3)
        for (actual, expected) in zip(radianRoots.map(\.x), [-Double.pi, 0, Double.pi]) { XCTAssertEqual(actual, expected, accuracy: 1e-10) }
        let one = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()))
        let crossings = radians.intersections(with: one, in: GraphViewport(xMin: -4, xMax: 4, yMin: -2, yMax: 2))
        XCTAssertEqual(crossings.count, 3)
        for (actual, expected) in zip(crossings.map(\.x), [-3 * Double.pi / 4, Double.pi / 4, 5 * Double.pi / 4]) { XCTAssertEqual(actual, expected, accuracy: 1e-8) }
        for point in crossings { XCTAssertLessThanOrEqual(abs(radians.value(at: point.x) - 1), 1e-9) }
        let zero = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("0")], cursor: Cursor()))
        let poleViewport = GraphViewport(xMin: 1.5, xMax: 1.65, yMin: -100, yMax: 100)
        XCTAssertTrue(radians.intersections(with: zero, in: poleViewport).isEmpty)
        let boundary = radians.intersections(with: zero, in: GraphViewport(xMin: 0, xMax: 1, yMin: -1, yMax: 1))
        XCTAssertEqual(boundary.count, 1)
        XCTAssertEqual(boundary.first?.x, 0)
        XCTAssertEqual(boundary.first?.y, 0)
        XCTAssertTrue(degrees.plotDomains(in: GraphViewport(xMin: -10000, xMax: 10000, yMin: -10, yMax: 10)).isEmpty)
        let compound = EditorSnapshot(expression: [.function("tan", [.number("2"), .variable("x")], close: .real)], cursor: Cursor())
        let double = try XCTUnwrap(TrigonometricGraph(snapshot: compound, degrees: true))
        XCTAssertEqual(double.value(at: 22.5), 1, accuracy: 1e-12)
        let doubledDomains = double.plotDomains(in: viewport)
        XCTAssertEqual(doubledDomains.count, 3)
        for domain in doubledDomains { XCTAssertFalse(domain.contains(-45)); XCTAssertFalse(domain.contains(45)) }
        XCTAssertEqual(double.features(in: viewport).map(\.x), [-90, 0, 90])
        let negativeDouble = EditorSnapshot(expression: [.function("tan", [.operatorSymbol("-"), .number("2"), .variable("x")], close: .real)], cursor: Cursor())
        let inverse = try XCTUnwrap(TrigonometricGraph(snapshot: negativeDouble, degrees: true))
        XCTAssertEqual(inverse.value(at: 22.5), -1, accuracy: 1e-12)
        XCTAssertEqual(inverse.plotDomains(in: viewport), doubledDomains)
        XCTAssertEqual(inverse.features(in: viewport).map(\.x), [-90, 0, 90])
        let doubleRadians = try XCTUnwrap(TrigonometricGraph(snapshot: compound, degrees: false))
        let doubledPole = GraphViewport(xMin: 0.7, xMax: 0.85, yMin: -100, yMax: 100)
        XCTAssertEqual(doubleRadians.plotDomains(in: doubledPole).count, 2)
        for domain in doubleRadians.plotDomains(in: doubledPole) { XCTAssertFalse(domain.contains(.pi / 4)) }
        XCTAssertTrue(doubleRadians.intersections(with: zero, in: doubledPole).isEmpty)
        let shifted = EditorSnapshot(expression: [.function("tan", [.variable("x"), .operatorSymbol("+"), .number("1")], close: .real)], cursor: Cursor())
        let shiftedGraph = try XCTUnwrap(TrigonometricGraph(snapshot: shifted, degrees: true))
        XCTAssertEqual(shiftedGraph.value(at: 44), 1, accuracy: 1e-12)
        let shiftedDomains = shiftedGraph.plotDomains(in: viewport)
        for domain in shiftedDomains { XCTAssertFalse(domain.contains(-91)); XCTAssertFalse(domain.contains(89)) }
        XCTAssertEqual(shiftedGraph.features(in: viewport).map(\.x), [-1])
        let shiftedRadians = try XCTUnwrap(TrigonometricGraph(snapshot: shifted, degrees: false))
        let shiftedPole = GraphViewport(xMin: 0.5, xMax: 0.7, yMin: -100, yMax: 100)
        XCTAssertEqual(shiftedRadians.plotDomains(in: shiftedPole).count, 2)
        for domain in shiftedRadians.plotDomains(in: shiftedPole) { XCTAssertFalse(domain.contains(.pi / 2 - 1)) }
        XCTAssertTrue(shiftedRadians.intersections(with: zero, in: shiftedPole).isEmpty)
        let reverse = EditorSnapshot(expression: [.function("tan", [.operatorSymbol("-"), .number("2"), .variable("x"), .operatorSymbol("+"), .number("30")], close: .real)], cursor: Cursor())
        let reverseGraph = try XCTUnwrap(TrigonometricGraph(snapshot: reverse, degrees: true))
        let reverseDomains = reverseGraph.plotDomains(in: viewport)
        XCTAssertEqual(reverseDomains.count, 3)
        for domain in reverseDomains { XCTAssertFalse(domain.contains(-30)); XCTAssertFalse(domain.contains(60)) }
        XCTAssertEqual(reverseGraph.features(in: viewport).map(\.x), [-75, 15])
        let tooLarge = EditorSnapshot(expression: [.function("tan", [.number("1001"), .variable("x")], close: .real)], cursor: Cursor())
        XCTAssertNil(TrigonometricGraph(snapshot: tooLarge, degrees: true))
        let fractional = EditorSnapshot(expression: [.function("tan", [.fraction([.variable("x")], [.number("2")]), .operatorSymbol("+"), .fraction([.number("1")], [.number("2")])], close: .real)], cursor: Cursor())
        let fractionalGraph = try XCTUnwrap(TrigonometricGraph(snapshot: fractional, degrees: true))
        XCTAssertEqual(fractionalGraph.value(at: 89), 1, accuracy: 1e-12)
        let fractionalViewport = GraphViewport(xMin: -200, xMax: 200, yMin: -10, yMax: 10)
        let fractionalDomains = fractionalGraph.plotDomains(in: fractionalViewport)
        XCTAssertEqual(fractionalDomains.count, 3)
        for domain in fractionalDomains { XCTAssertFalse(domain.contains(-181)); XCTAssertFalse(domain.contains(179)) }
        XCTAssertEqual(fractionalGraph.features(in: fractionalViewport).map(\.x), [-1])
        let thirds = EditorSnapshot(expression: [.function("tan", [.fraction([.variable("x")], [.number("3")]), .operatorSymbol("+"), .fraction([.number("1")], [.number("7")])], close: .real)], cursor: Cursor())
        let thirdsGraph = try XCTUnwrap(TrigonometricGraph(snapshot: thirds, degrees: true))
        let thirdsViewport = GraphViewport(xMin: 260, xMax: 280, yMin: -100, yMax: 100)
        let thirdsDomains = thirdsGraph.plotDomains(in: thirdsViewport)
        XCTAssertEqual(thirdsDomains.count, 2)
        for domain in thirdsDomains { XCTAssertFalse(domain.contains(1887.0 / 7)) }
        XCTAssertTrue(thirdsGraph.intersections(with: zero, in: thirdsViewport).isEmpty)
        let negativeThirds = EditorSnapshot(expression: [.function("tan", [.operatorSymbol("-"), .fraction([.variable("x")], [.number("3")]), .operatorSymbol("+"), .fraction([.number("1")], [.number("7")])], close: .real)], cursor: Cursor())
        let negativeThirdsGraph = try XCTUnwrap(TrigonometricGraph(snapshot: negativeThirds, degrees: true))
        let negativePole = GraphViewport(xMin: -280, xMax: -260, yMin: -100, yMax: 100)
        let negativeDomains = negativeThirdsGraph.plotDomains(in: negativePole)
        XCTAssertEqual(negativeDomains.count, 2)
        for domain in negativeDomains { XCTAssertFalse(domain.contains(-1887.0 / 7)) }
        XCTAssertTrue(negativeThirdsGraph.intersections(with: zero, in: negativePole).isEmpty)
        let rootViewport = GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 1)
        XCTAssertEqual(try XCTUnwrap(negativeThirdsGraph.features(in: rootViewport).first?.x), 3.0 / 7, accuracy: 1e-10)
        XCTAssertEqual(try XCTUnwrap(negativeThirdsGraph.intersections(with: zero, in: rootViewport).first?.x), 3.0 / 7, accuracy: 1e-8)
    }

    func testTrigonometricPolynomialCrossings() throws {
        let sineSnapshot = EditorSnapshot(expression: [.function("sin", [.variable("x")], close: .real)], cursor: Cursor())
        let zeroSnapshot = EditorSnapshot(expression: [.number("0")], cursor: Cursor())
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: sineSnapshot, degrees: false))
        let zero = try PolynomialGraph(snapshot: zeroSnapshot)
        let viewport = GraphViewport(xMin: -4, xMax: 4, yMin: -1, yMax: 1)
        let crossings = sine.intersections(with: zero, in: viewport)
        XCTAssertEqual(crossings.count, 3)
        for (actual, expected) in zip(crossings.map(\.x), [-Double.pi, 0, Double.pi]) { XCTAssertEqual(actual, expected, accuracy: 1e-8) }
        XCTAssertTrue(sine.intersections(with: zero, in: GraphViewport(xMin: -4, xMax: 4, yMin: 0.5, yMax: 1)).isEmpty)
        let constant = try XCTUnwrap(TrigonometricGraph(snapshot: EditorSnapshot(expression: [.function("sin", [.number("0")], close: .real)], cursor: Cursor()), degrees: false))
        XCTAssertTrue(constant.intersections(with: zero, in: viewport).isEmpty)
        let one = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()))
        let tangent = sine.intersections(with: one, in: viewport)
        XCTAssertEqual(tangent.count, 1)
        XCTAssertEqual(try XCTUnwrap(tangent.first?.x), .pi / 2, accuracy: 1e-10)
        XCTAssertEqual(tangent.first?.y, 1)
        let boundary = sine.intersections(with: zero, in: GraphViewport(xMin: 0, xMax: 1, yMin: -1, yMax: 1))
        XCTAssertEqual(boundary.count, 1)
        XCTAssertEqual(boundary.first?.x, 0)
        let squareSnapshot = EditorSnapshot(expression: [.function("sin", [.power([.variable("x")], [.number("2")])], close: .real)], cursor: Cursor())
        let squareSine = try XCTUnwrap(TrigonometricGraph(snapshot: squareSnapshot, degrees: false))
        let tangentAtOrigin = squareSine.intersections(with: zero, in: GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 1))
        XCTAssertEqual(tangentAtOrigin.count, 1)
        XCTAssertEqual(tangentAtOrigin.first?.x, 0)
        XCTAssertEqual(tangentAtOrigin.first?.y, 0)
        let cosineSnapshot = EditorSnapshot(expression: [.function("cos", [.power([.variable("x")], [.number("2")])], close: .real)], cursor: Cursor())
        let squareCosine = try XCTUnwrap(TrigonometricGraph(snapshot: cosineSnapshot, degrees: false))
        let aboveAxis = GraphViewport(xMin: -1, xMax: 1, yMin: 0.5, yMax: 2)
        let maxima = squareCosine.features(in: aboveAxis)
        XCTAssertEqual(maxima.count, 1)
        XCTAssertEqual(maxima.first?.kind, .maximum)
        XCTAssertEqual(maxima.first?.x, 0)
        let tangentMaximum = squareCosine.intersections(with: one, in: aboveAxis)
        XCTAssertEqual(tangentMaximum.count, 1)
        XCTAssertEqual(tangentMaximum.first?.x, 0)
        XCTAssertEqual(tangentMaximum.first?.y, 1)
        let denseSnapshot = EditorSnapshot(expression: [.function("sin", [.number("200"), .variable("x")], close: .real)], cursor: Cursor())
        let dense = try XCTUnwrap(TrigonometricGraph(snapshot: denseSnapshot, degrees: false))
        let denseViewport = GraphViewport(xMin: -2, xMax: 2, yMin: -1, yMax: 1)
        XCTAssertTrue(dense.features(in: denseViewport).isEmpty)
        let denseCrossings = dense.intersections(with: zero, in: denseViewport)
        XCTAssertFalse(denseCrossings.isEmpty)
        XCTAssertLessThanOrEqual(denseCrossings.count, 32)
        for point in denseCrossings { XCTAssertLessThanOrEqual(abs(dense.value(at: point.x)), 1e-9) }
    }

    func testTrigonometricFeaturesRespectViewportAndMode() throws {
        let snapshot = EditorSnapshot(expression: [.function("sin", [.variable("x")], close: .real)], cursor: Cursor())
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        let viewport = GraphViewport(xMin: -200, xMax: 200, yMin: -2, yMax: 2)
        let features = sine.features(in: viewport)
        XCTAssertEqual(features.map(\.kind), [.root, .minimum, .root, .maximum, .root])
        for (actual, expected) in zip(features.map(\.x), [-180.0, -90, 0, 90, 180]) { XCTAssertEqual(actual, expected, accuracy: 1e-10) }
        let clipped = GraphViewport(xMin: -200, xMax: 200, yMin: 0.5, yMax: 2)
        XCTAssertEqual(sine.features(in: clipped).map(\.kind), [.maximum])
        XCTAssertTrue(sine.features(in: GraphViewport(xMin: -100000, xMax: 100000, yMin: -2, yMax: 2)).isEmpty)
        let cosineSnapshot = EditorSnapshot(expression: [.function("cos", [.operatorSymbol("-"), .variable("x")], close: .real)], cursor: Cursor())
        let cosine = try XCTUnwrap(TrigonometricGraph(snapshot: cosineSnapshot, degrees: false))
        let radians = cosine.features(in: GraphViewport(xMin: -2, xMax: 2, yMin: -2, yMax: 2))
        XCTAssertEqual(radians.map(\.kind), [.root, .maximum, .root])
        for (actual, expected) in zip(radians.map(\.x), [-Double.pi / 2, 0, Double.pi / 2]) { XCTAssertEqual(actual, expected, accuracy: 1e-10) }
    }

    func testQuadraticArgumentStationaryFeatures() throws {
        let argument: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("+"), .number("30")]
        let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real)], cursor: Cursor())
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        let viewport = GraphViewport(xMin: -2, xMax: 2, yMin: 0.4, yMax: 0.6)
        let features = sine.features(in: viewport)
        XCTAssertEqual(features.count, 1)
        XCTAssertEqual(features.first?.kind, .minimum)
        XCTAssertEqual(try XCTUnwrap(features.first?.x), 0, accuracy: 1e-10)
        XCTAssertEqual(try XCTUnwrap(features.first?.y), 0.5, accuracy: 1e-12)
        let cosineSnapshot = EditorSnapshot(expression: [.function("cos", argument, close: .real)], cursor: Cursor())
        let cosine = try XCTUnwrap(TrigonometricGraph(snapshot: cosineSnapshot, degrees: true))
        XCTAssertEqual(cosine.features(in: GraphViewport(xMin: -2, xMax: 2, yMin: 0.8, yMax: 1)).first?.kind, .maximum)
    }

    func testTrigonometricYInterceptAndClipping() throws {
        let snapshot = EditorSnapshot(expression: [.function("cos", [.variable("x"), .operatorSymbol("+"), .number("60")], close: .real)], cursor: Cursor())
        let graph = try XCTUnwrap(TrigonometricGraph(snapshot: snapshot, degrees: true))
        var model = GraphDemoModel(showingEditorPolynomial: true, editorTrigonometric: graph)
        XCTAssertEqual(try XCTUnwrap(model.editorYIntercept), 0.5, accuracy: 1e-12)
        model.viewport = GraphViewport(xMin: 1, xMax: 2, yMin: -1, yMax: 1)
        XCTAssertNil(model.editorYIntercept)
        model.viewport = GraphViewport(xMin: -1, xMax: 1, yMin: -1, yMax: 0)
        XCTAssertNil(model.editorYIntercept)
        model.showingEditorPolynomial = false
        XCTAssertNil(model.editorYIntercept)
    }

    func testConstantTrigonometricArguments() throws {
        let constant = EditorSnapshot(expression: [.function("sin", [.number("30")], close: .real)], cursor: Cursor())
        let sine = try XCTUnwrap(TrigonometricGraph(snapshot: constant, degrees: true))
        XCTAssertEqual(sine.value(at: -100), 0.5, accuracy: 1e-12)
        XCTAssertEqual(sine.value(at: 100), 0.5, accuracy: 1e-12)
        XCTAssertTrue(sine.features(in: .defaultViewport).isEmpty)
        let zero = EditorSnapshot(expression: [.function("sin", [.number("0"), .variable("x")], close: .real)], cursor: Cursor())
        let zeroGraph = try XCTUnwrap(TrigonometricGraph(snapshot: zero, degrees: false))
        XCTAssertEqual(zeroGraph.value(at: 2), 0)
        XCTAssertTrue(zeroGraph.features(in: .defaultViewport).isEmpty)
        let tangentSnapshot = EditorSnapshot(expression: [.function("tan", [.number("45")], close: .real)], cursor: Cursor())
        let tangent = try XCTUnwrap(TrigonometricGraph(snapshot: tangentSnapshot, degrees: true))
        XCTAssertEqual(tangent.value(at: 3), 1, accuracy: 1e-12)
        XCTAssertEqual(tangent.plotDomains(in: .defaultViewport), [GraphViewport.defaultViewport.xDomain])
        XCTAssertTrue(tangent.features(in: .defaultViewport).isEmpty)
        let poleSnapshot = EditorSnapshot(expression: [.function("tan", [.number("90")], close: .real)], cursor: Cursor())
        let pole = try XCTUnwrap(TrigonometricGraph(snapshot: poleSnapshot, degrees: true))
        XCTAssertTrue(pole.isUndefinedConstantTangent)
        XCTAssertTrue(pole.plotDomains(in: .defaultViewport).isEmpty)
        let radians = try XCTUnwrap(TrigonometricGraph(snapshot: poleSnapshot, degrees: false))
        XCTAssertFalse(radians.isUndefinedConstantTangent)
        XCTAssertTrue(radians.value(at: 0).isFinite)
    }

    func testNonFiniteAndOverflowingGesturesKeepLastValidViewport() {
        var model = GraphDemoModel()
        let original = model.viewport
        for value in [Double.nan, .infinity, -.infinity, Double.greatestFiniteMagnitude] {
            model.applyDrag(from: original, translationWidth: value, translationHeight: 0, plotWidth: 2, plotHeight: 100)
            XCTAssertEqual(model.viewport, original)
        }
        for value in [Double.nan, .infinity, -.infinity, 0, -1] {
            model.applyMagnification(from: original, magnification: value)
            XCTAssertEqual(model.viewport, original)
        }
        let invalid = GraphViewport(xMin: .nan, xMax: 1, yMin: -1, yMax: 1)
        model.applyDrag(from: invalid, translationWidth: 10, translationHeight: 10, plotWidth: 100, plotHeight: 100)
        XCTAssertEqual(model.viewport, original)
        model.applyMagnification(from: invalid, magnification: 2)
        XCTAssertEqual(model.viewport, original)
        model.viewport = invalid
        XCTAssertTrue(model.continuousPlotDomains.isEmpty)
    }

    // Case 1: y = x² − 1 on default viewport x ∈ [-2, 2] passes through (0, -1), (-1, 0), (1, 0)
    func testCase1_QuadraticDefaultViewportPassesThroughExpectedPoints() {
        let model = GraphDemoModel()
        XCTAssertEqual(model.selectedFunction, .quadratic)
        XCTAssertEqual(model.viewport.xMin, -2.0, accuracy: 1e-9)
        XCTAssertEqual(model.viewport.xMax, 2.0, accuracy: 1e-9)

        XCTAssertEqual(model.evaluate(at: 0.0), -1.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: -1.0), 0.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 1.0), 0.0, accuracy: 1e-9)
    }

    // Case 2: Dragging horizontally shifts the visible x-domain proportionally and preserves span
    func testCase2_DraggingHorizontallyShiftsViewportInSync() {
        var model = GraphDemoModel()
        let startViewport = model.viewport

        // Dragging finger 100pt left across a 400pt plot shifts x-domain right by +1.0 (from [-2, 2] to [-1, 3])
        model.applyDrag(
            from: startViewport,
            translationWidth: -100.0,
            translationHeight: 0.0,
            plotWidth: 400.0,
            plotHeight: 320.0
        )
        XCTAssertEqual(model.viewport.xMin, -1.0, accuracy: 1e-9)
        XCTAssertEqual(model.viewport.xMax, 3.0, accuracy: 1e-9)
        XCTAssertEqual(model.viewport.xSpan, 4.0, accuracy: 1e-9)

        // Dragging finger 50pt right from startViewport shifts x-domain left by -0.5 (to [-2.5, 1.5])
        model.applyDrag(
            from: startViewport,
            translationWidth: 50.0,
            translationHeight: 0.0,
            plotWidth: 400.0,
            plotHeight: 320.0
        )
        XCTAssertEqual(model.viewport.xMin, -2.5, accuracy: 1e-9)
        XCTAssertEqual(model.viewport.xMax, 1.5, accuracy: 1e-9)
    }

    // Case 3: Zooming changes visible domain around center while curve still passes through exact coordinates
    func testCase3_ZoomingScalesVisibleRangeAndPreservesCurveCoordinates() {
        var model = GraphDemoModel()
        let startViewport = model.viewport

        // Zoom out (0.5x magnification -> 2x wider visible range: [-4, 4])
        model.applyMagnification(from: startViewport, magnification: 0.5)
        XCTAssertEqual(model.viewport.xMin, -4.0, accuracy: 1e-9)
        XCTAssertEqual(model.viewport.xMax, 4.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: -2.0), 3.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 0.0), -1.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 2.0), 3.0, accuracy: 1e-9)

        // Zoom in (2.0x magnification from default -> [-1, 1])
        model.applyMagnification(from: startViewport, magnification: 2.0)
        XCTAssertEqual(model.viewport.xMin, -1.0, accuracy: 1e-9)
        XCTAssertEqual(model.viewport.xMax, 1.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: -1.0), 0.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 0.0), -1.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 1.0), 0.0, accuracy: 1e-9)
    }

    // Case 4: y = 1/x across x = 0 returns NaN at 0 and splits continuous plot domains across the discontinuity
    func testCase4_ReciprocalAcrossZeroBreaksAtDiscontinuity() {
        var model = GraphDemoModel(selectedFunction: .reciprocal)

        XCTAssertTrue(model.evaluate(at: 0.0).isNaN)
        XCTAssertEqual(model.evaluate(at: -1.0), -1.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 1.0), 1.0, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: -2.0), -0.5, accuracy: 1e-9)
        XCTAssertEqual(model.evaluate(at: 2.0), 0.5, accuracy: 1e-9)

        let symmetricDomains = model.continuousPlotDomains
        XCTAssertEqual(symmetricDomains.count, 2)
        XCTAssertLessThan(symmetricDomains[0].upperBound, 0.0)
        XCTAssertGreaterThan(symmetricDomains[1].lowerBound, 0.0)
        XCTAssertFalse(symmetricDomains[0].contains(0.0))
        XCTAssertFalse(symmetricDomains[1].contains(0.0))

        // Asymmetric pan still preserves clean split across x = 0
        model.applyDrag(
            from: .defaultViewport,
            translationWidth: -63.0,
            translationHeight: 0.0,
            plotWidth: 400.0,
            plotHeight: 320.0
        )
        let asymmetricDomains = model.continuousPlotDomains
        XCTAssertEqual(asymmetricDomains.count, 2)
        XCTAssertLessThan(asymmetricDomains[0].upperBound, 0.0)
        XCTAssertGreaterThan(asymmetricDomains[1].lowerBound, 0.0)

        // Panning strictly to x > 0 produces a single continuous branch
        model.viewport = GraphViewport(xMin: 0.5, xMax: 4.5, yMin: -3.2, yMax: 3.2)
        XCTAssertEqual(model.continuousPlotDomains, [0.5...4.5])

        model.viewport = GraphViewport(xMin: -1e-7, xMax: 1e-7, yMin: -1e9, yMax: 1e9)
        let zoomed = model.continuousPlotDomains
        XCTAssertEqual(zoomed.count, 2)
        if zoomed.count == 2 {
            XCTAssertEqual(zoomed[0].lowerBound, -1e-7)
            XCTAssertLessThan(zoomed[0].upperBound, 0)
            XCTAssertGreaterThan(zoomed[1].lowerBound, 0)
            XCTAssertEqual(zoomed[1].upperBound, 1e-7)
        }
        model.viewport = GraphViewport(xMin: 1e-10, xMax: 1e-7, yMin: -1e9, yMax: 1e9)
        XCTAssertEqual(model.continuousPlotDomains, [1e-10...1e-7])
    }
}
