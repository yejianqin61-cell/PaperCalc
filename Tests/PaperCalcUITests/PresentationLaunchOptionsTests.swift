import XCTest
import Foundation
@testable import PaperCalcUI
import MathEditorCore

final class PresentationLaunchOptionsTests: XCTestCase, @unchecked Sendable {
    func testDefaultArgumentsKeepProbesOff() {
        let options = PresentationLaunchOptions(arguments: ["PaperCalcApp"])
        XCTAssertFalse(options.isCleanPresentation)
        XCTAssertFalse(options.forcesDarkAppearance)
        XCTAssertFalse(options.showsEngineProbe)
        XCTAssertFalse(options.showsUIDiagnostics)
    }

    func testCleanPresentationSuppressesDiagnosticsAndEngineProbe() {
        let options = PresentationLaunchOptions(
            arguments: ["PaperCalcApp", "--clean-demo", "--ui-diagnostics", "--engine-demo", "--dark-mode"]
        )
        XCTAssertTrue(options.isCleanPresentation)
        XCTAssertTrue(options.forcesDarkAppearance)
        XCTAssertFalse(options.showsEngineProbe)
        XCTAssertFalse(options.showsUIDiagnostics)
    }

    func testDiagnosticsAndEngineProbeStillWorkWithoutCleanFlag() {
        let options = PresentationLaunchOptions(arguments: ["PaperCalcApp", "--ui-diagnostics", "--engine-demo"])
        XCTAssertFalse(options.isCleanPresentation)
        XCTAssertTrue(options.showsEngineProbe)
        XCTAssertTrue(options.showsUIDiagnostics)
    }

    func testResetCleanStateRemovesPersistedFilesAndResetsAppearance() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("papercalc-clean-\(UUID().uuidString)", isDirectory: true)
        let appFolder = tempRoot.appendingPathComponent("PaperCalc", isDirectory: true)
        try FileManager.default.createDirectory(at: appFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        for name in ["history.json", "pending-history.json", "variables.json"] {
            try Data("{}".utf8).write(to: appFolder.appendingPathComponent(name))
        }

        let suiteName = "papercalc.clean.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("rad", forKey: "PaperCalc.angleUnit")
        AppearancePreference.dark.save(to: defaults)

        PresentationLaunchOptions.resetCleanState(applicationSupportDirectory: tempRoot, defaults: defaults)

        for name in ["history.json", "pending-history.json", "variables.json"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: appFolder.appendingPathComponent(name).path))
        }
        XCTAssertNil(defaults.string(forKey: "PaperCalc.angleUnit"))
        XCTAssertEqual(AppearancePreference.load(from: defaults), .system)
    }

    @MainActor
    func testMainScreenSquareRootOfEightShowsExactRootAndTogglesDecimal() async {
        let model = CalculatorScreenModel(
            enableAnimation: false,
            squareRoot: { argument in
                XCTAssertEqual(argument, "8")
                return "2.82842712474619"
            }
        )
        model.setDisplayPrecision(10)
        model.sendKey("√")
        model.sendKey("8")
        model.sendKey("=")
        XCTAssertEqual(model.calculationResult, "√8")
        XCTAssertEqual(ResultTypesetter.latex(for: "√8"), #"\sqrt{8}"#)
        XCTAssertTrue(model.canToggleCalculationFormat)
        model.toggleCalculationFormat()
        XCTAssertEqual(model.calculationResult, "2.828427125")
        model.toggleCalculationFormat()
        XCTAssertEqual(model.calculationResult, "√8")

        let simplified = try? ConstantRadicalSimplifier.simplify(model.snapshot)
        XCTAssertEqual(simplified, "(2)×sqrt(2)")
        XCTAssertEqual(ResultTypesetter.latex(for: "(2)×sqrt(2)"), #"\left(2\right)\sqrt{2}"#)
    }
}
