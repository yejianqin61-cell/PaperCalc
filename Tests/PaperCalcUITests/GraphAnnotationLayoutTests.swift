import XCTest
@testable import PaperCalcUI

final class GraphAnnotationLayoutTests: XCTestCase {
    func testPrettyFormatsCubicWithMinusSign() {
        XCTAssertEqual(GraphFormulaFormatter.pretty("x^(3)-3x"), "x³ − 3x")
    }

    func testPrettyFormatsQuadraticWithPlusAndMinus() {
        XCTAssertEqual(GraphFormulaFormatter.pretty("x^(2)+2x-1"), "x² + 2x − 1")
    }

    func testPrettyFormatsMultiDigitAndNegativeExponents() {
        XCTAssertEqual(GraphFormulaFormatter.pretty("x^(12)+x^(-2)"), "x¹² + x⁻²")
    }

    func testPrettyPreservesLeadingUnaryMinusWithoutExtraSpaces() {
        XCTAssertEqual(GraphFormulaFormatter.pretty("-x^(2)+1"), "−x² + 1")
    }

    func testLeftEdgeRootAlignsLeadingAboveAxis() {
        let vp = GraphViewport(xMin: -2, xMax: 2, yMin: -3.2, yMax: 3.2)
        let placement = GraphAnnotationPlacement.resolve(label: "根", x: -1.732, viewport: vp)
        XCTAssertEqual(placement.vertical, .above)
        XCTAssertEqual(placement.horizontal, .leading)
    }

    func testRightEdgeRootAlignsTrailingAboveAxis() {
        let vp = GraphViewport(xMin: -2, xMax: 2, yMin: -3.2, yMax: 3.2)
        let placement = GraphAnnotationPlacement.resolve(label: "根", x: 1.732, viewport: vp)
        XCTAssertEqual(placement.vertical, .above)
        XCTAssertEqual(placement.horizontal, .trailing)
    }

    func testLocalMinimumPlacesBelowCurve() {
        let vp = GraphViewport(xMin: -2, xMax: 2, yMin: -3.2, yMax: 3.2)
        let placement = GraphAnnotationPlacement.resolve(label: "极小", x: 1.0, viewport: vp)
        XCTAssertEqual(placement.vertical, .below)
        XCTAssertEqual(placement.horizontal, .center)
    }

    func testCenterMaximumPlacesAboveCurve() {
        let vp = GraphViewport(xMin: -2, xMax: 2, yMin: -3.2, yMax: 3.2)
        let placement = GraphAnnotationPlacement.resolve(label: "极大", x: -1.0, viewport: vp)
        XCTAssertEqual(placement.vertical, .above)
        XCTAssertEqual(placement.horizontal, .center)
    }
}
