import XCTest
@testable import PaperCalcUI

final class ResultTypesetterRegressionTests: XCTestCase {
    func testNumberTimesFractionDoesNotReadAsMixedNumber() {
        XCTAssertEqual(ResultTypesetter.latex(for: "2*(1/3)"), #"2\times \frac{1}{3}"#)
        XCTAssertEqual(ResultTypesetter.latex(for: "2(1/3)"), #"2\times \frac{1}{3}"#)
        XCTAssertEqual(ResultTypesetter.latex(for: "-2*(1/3)"), #"-2\times \frac{1}{3}"#)
        XCTAssertEqual(ResultTypesetter.latex(for: "x + 12*(5/7)"), #"x+12\times \frac{5}{7}"#)
    }

    func testFractionAfterALetterStaysJuxtaposed() {
        XCTAssertEqual(ResultTypesetter.latex(for: "x*(1/3)"), #"x\frac{1}{3}"#)
        XCTAssertEqual(ResultTypesetter.latex(for: "x**2*(1/3)"), #"x^{2}\frac{1}{3}"#)
    }

    func testFractionUnderAPowerKeepsItsParentheses() {
        XCTAssertEqual(ResultTypesetter.latex(for: "(1/2)**2"), #"\left(\frac{1}{2}\right)^{2}"#)
    }
}
