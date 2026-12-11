import XCTest
import PaperCalcUI

final class KeyboardRowHeightTests: XCTestCase {
    private func assertRowHeight(
        _ rowCount: Int, _ keyHeight: Double, _ gap: Double, equals expected: Double,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(
            KeyboardLayout.pageRowHeight(rowCount: rowCount, keyHeight: keyHeight, gap: gap),
            expected, accuracy: 0.001, file: file, line: line
        )
    }

    func testFourRowsKeepTheKeyHeight() {
        assertRowHeight(4, 44, 5, equals: 44)
    }

    func testFewerRowsShareTheHeightOfFour() {
        assertRowHeight(3, 44, 5, equals: 181.0 / 3.0)
        assertRowHeight(2, 44, 5, equals: 93)
        assertRowHeight(3, 54, 6, equals: 74)
        assertRowHeight(2, 50, 6, equals: 106)
    }

    func testRowCountIsClampedToOneThroughFour() {
        assertRowHeight(0, 44, 5, equals: 191)
        assertRowHeight(9, 44, 5, equals: 44)
    }

    func testEveryPageFillsTheSameHeight() {
        for page in KeyboardPage.allCases {
            let count = page.pageRows.count
            let height = KeyboardLayout.pageRowHeight(rowCount: count, keyHeight: 44, gap: 5)
            XCTAssertEqual(Double(count) * height + Double(count - 1) * 5, 191, accuracy: 0.001, page.title)
            XCTAssertGreaterThanOrEqual(height, 44, page.title)
        }
    }

    func testEveryKeyMeetsFortyFourByFortyFourPointTargetOnNarrowestPhone() {
        let screenWidth = 375.0
        let metrics = KeyboardMetrics.forWidth(375)
        let keyHeight = Double(metrics.keyHeight)
        let padding = Double(metrics.padding)
        let gap = Double(metrics.gap)

        for page in KeyboardPage.allCases {
            let pageRowCount = page.pageRows.count
            let pageRowHeight = KeyboardLayout.pageRowHeight(rowCount: pageRowCount, keyHeight: keyHeight, gap: gap)
            for (rowIndex, row) in page.allRows.enumerated() {
                XCTAssertFalse(row.isEmpty, page.title)
                let height = rowIndex < pageRowCount ? pageRowHeight : keyHeight
                let width = KeyboardLayout.keyWidth(
                    screenWidth: screenWidth,
                    columnCount: row.count,
                    padding: padding,
                    gap: gap
                )
                XCTAssertGreaterThanOrEqual(width, 44.0, "\(page.title) row \(rowIndex) width")
                XCTAssertGreaterThanOrEqual(height, 44.0, "\(page.title) row \(rowIndex) height")
            }
        }
    }
}
