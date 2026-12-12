import XCTest
import PaperCalcUI

final class KeyboardSymbolTests: XCTestCase {
    func testOnlyDeleteAndCursorKeysUseSystemIcons() {
        XCTAssertEqual(KeyDef(label: "⌫").symbolName, "delete.left")
        XCTAssertEqual(KeyDef(label: "←").symbolName, "arrow.left")
        XCTAssertEqual(KeyDef(label: "→").symbolName, "arrow.right")
        for label in ["AC", "=", "7", "sin", "ANS"] {
            XCTAssertNil(KeyDef(label: label).symbolName, label)
        }
    }
}
