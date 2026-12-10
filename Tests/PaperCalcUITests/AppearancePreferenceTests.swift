import Foundation
import XCTest
@testable import PaperCalcUI

final class AppearancePreferenceTests: XCTestCase {
    private func withDefaults(_ body: (String, UserDefaults) throws -> Void) throws {
        let suite = "PaperCalc.appearance-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(suite, defaults)
    }

    func testChoicesAreNamedInOrder() {
        XCTAssertEqual(AppearancePreference.allCases.map(\.title), ["跟随系统", "浅色", "深色"])
    }

    func testNothingSavedFollowsTheSystem() throws {
        try withDefaults { _, defaults in
            XCTAssertEqual(AppearancePreference.load(from: defaults), .system)
        }
    }

    func testSavedChoiceSurvivesReload() throws {
        try withDefaults { suite, defaults in
            AppearancePreference.dark.save(to: defaults)
            let reopened = try XCTUnwrap(UserDefaults(suiteName: suite))
            XCTAssertEqual(AppearancePreference.load(from: reopened), .dark)
        }
    }

    func testUnknownSavedValueFollowsTheSystem() throws {
        try withDefaults { _, defaults in
            defaults.set("neon", forKey: "PaperCalc.appearance")
            XCTAssertEqual(AppearancePreference.load(from: defaults), .system)
        }
    }
}
