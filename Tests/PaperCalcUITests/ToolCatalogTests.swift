import XCTest
@testable import PaperCalcUI

final class ToolCatalogTests: XCTestCase {
    private let formulaDependent: Set<String> = [
        "多项式展开", "因式分解", "恒等式化简", "有理式化简", "有限点极限", "零点级数", "不定积分", "函数图像"
    ]

    func testGroupsAppearInTheAgreedOrder() {
        XCTAssertEqual(
            ToolCatalog.sections(includingExpansion: true).map(\.group.title),
            ["方程", "代数", "微积分", "矩阵与向量", "统计与概率", "换算", "图像"]
        )
    }

    func testEachGroupListsItsToolsInOrder() {
        XCTAssertEqual(
            ToolCatalog.sections(includingExpansion: true).map { $0.tools.map(\.title) },
            [
                ["方程组"],
                ["多项式展开", "因式分解", "恒等式化简", "有理式化简", "复数"],
                ["有限点极限", "零点级数", "不定积分"],
                ["矩阵", "向量"],
                ["统计", "二项分布", "几何分布"],
                ["单位换算"],
                ["函数图像"]
            ]
        )
    }

    func testEveryToolAppearsExactlyOnce() {
        let listed = ToolCatalog.sections(includingExpansion: true).flatMap(\.tools)
        XCTAssertEqual(listed.count, 16)
        XCTAssertEqual(Set(listed), Set(CalculatorTool.allCases))
    }

    func testExpansionIsHiddenWithoutAnEngine() {
        let titles = ToolCatalog.sections(includingExpansion: false).flatMap(\.tools).map(\.title)
        XCTAssertEqual(titles.count, 15)
        XCTAssertFalse(titles.contains("多项式展开"))
    }

    func testOnlyFormulaDependentToolsAreDisabledByAnOversizedFormula() {
        let disabled = CalculatorTool.allCases.filter { !$0.isEnabled(formulaTooComplex: true) }
        XCTAssertEqual(Set(disabled.map(\.title)), formulaDependent)
    }

    func testEveryToolIsEnabledForANormalFormula() {
        XCTAssertTrue(CalculatorTool.allCases.allSatisfy { $0.isEnabled(formulaTooComplex: false) })
    }

    func testEveryToolDescribesItself() {
        for tool in CalculatorTool.allCases {
            XCTAssertFalse(tool.summary.isEmpty, tool.title)
            XCTAssertFalse(tool.symbolName.isEmpty, tool.title)
        }
    }
}
