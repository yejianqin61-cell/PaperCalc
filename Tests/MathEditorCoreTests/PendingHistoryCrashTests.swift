#if os(Linux)
import Foundation
import Glibc
import XCTest
@testable import MathEditorCore

final class PendingHistoryCrashTests: XCTestCase {
    func testAbruptExitAfterStagingAndDeletionIntent() throws {
        let environment = ProcessInfo.processInfo.environment
        let recordID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        if let rootPath = environment["PAPERCALC_JOURNAL_CRASH_ROOT"], let phase = environment["PAPERCALC_JOURNAL_CRASH_PHASE"] {
            let root = URL(fileURLWithPath: rootPath)
            let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
            if phase == "stage" {
                let entry = CalculationHistoryEntry(id: recordID, snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
                let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
                try PendingHistoryRecovery(journal: journal, destination: store).stage(.init(entry: entry, answer: "7"))
            } else if phase == "write" {
                let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
                if let pending = try journal.load().first { try store.append(pending.entry) }
            } else if phase == "delete" {
                try journal.stageDeletion(id: recordID)
            }
            _exit(73)
        }

        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        func runChild(_ phase: String) throws {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            process.arguments = ["MathEditorCoreTests.PendingHistoryCrashTests/testAbruptExitAfterStagingAndDeletionIntent"]
            var childEnvironment = environment
            childEnvironment["PAPERCALC_JOURNAL_CRASH_ROOT"] = root.path
            childEnvironment["PAPERCALC_JOURNAL_CRASH_PHASE"] = phase
            process.environment = childEnvironment
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            XCTAssertEqual(process.terminationStatus, 73)
        }

        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let recovery = PendingHistoryRecovery(journal: journal, destination: store)
        try runChild("stage")
        XCTAssertEqual(try journal.load().map(\.entry.id), [recordID])
        try runChild("write")
        XCTAssertEqual(try store.load().map(\.result), ["7"])
        XCTAssertEqual(try journal.load().map(\.entry.id), [recordID])
        XCTAssertEqual(try recovery.replayNext()?.entry.id, recordID)
        XCTAssertEqual(try store.load().map(\.result), ["7"])
        try runChild("delete")
        XCTAssertEqual(try journal.pendingDeletions(), [recordID])
        XCTAssertNil(try recovery.replayNext())
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertTrue(try journal.pendingDeletions().isEmpty)
    }
}
#endif
