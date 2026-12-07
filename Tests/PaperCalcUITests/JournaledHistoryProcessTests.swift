#if os(Linux)
import Foundation
import Glibc
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class JournaledHistoryProcessTests: XCTestCase {
    func testCommittedHistoryBeforeJournalRemovalSurvivesAbruptExit() async throws {
        let environment = ProcessInfo.processInfo.environment
        if let path = environment["PAPERCALC_MODEL_COMMITTED_CRASH_ROOT"] {
            let root = URL(fileURLWithPath: path)
            let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
            let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
            let store = JournaledHistoryStore(journal: journal, destination: ExitAfterHistoryCommit(base: disk))
            await MainActor.run {
                let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
                for key in ["7", "="] { model.sendKey(key) }
            }
            _exit(74)
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let historyURL = root.appendingPathComponent("history.json")
        let journalURL = root.appendingPathComponent("pending.json")
        let disk = CalculationHistoryStore(fileURL: historyURL)
        let old = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("5")], cursor: Cursor()), formulaText: "5", result: "5", angleUnit: "DEG", displayPrecision: 10)
        try disk.append(old)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        process.arguments = ["PaperCalcUITests.JournaledHistoryProcessTests/testCommittedHistoryBeforeJournalRemovalSurvivesAbruptExit"]
        var childEnvironment = environment
        childEnvironment["PAPERCALC_MODEL_COMMITTED_CRASH_ROOT"] = root.path
        process.environment = childEnvironment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 75)
        let committed = try disk.load()
        let staged = try PendingHistoryJournal(fileURL: journalURL).load()
        XCTAssertEqual(committed.map(\.result), ["7", "5"])
        XCTAssertEqual(staged.map(\.entry.id), [try XCTUnwrap(committed.first).id])
        let store = RetryableLocalHistoryStore(historyURL: historyURL, journalURL: journalURL)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        XCTAssertEqual(try store.load().map(\.id), committed.map(\.id))
        XCTAssertTrue(try PendingHistoryJournal(fileURL: journalURL).load().isEmpty)
        try store.recover()
        XCTAssertEqual(try store.load().map(\.id), committed.map(\.id))
    }

    func testModelRecoversStagedResultAfterAbruptExit() async throws {
        let environment = ProcessInfo.processInfo.environment
        if let path = environment["PAPERCALC_MODEL_CRASH_ROOT"] {
            let root = URL(fileURLWithPath: path)
            let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
            let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
            let store = JournaledHistoryStore(journal: journal, destination: ModelFailingHistoryStore(base: disk))
            let pending = await MainActor.run {
                let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
                for key in ["7", "="] { model.sendKey(key) }
                return model.pendingHistoryCount
            }
            _exit(pending == 1 ? 73 : 74)
        }

        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let historyURL = root.appendingPathComponent("history.json")
        let journalURL = root.appendingPathComponent("pending.json")
        let disk = CalculationHistoryStore(fileURL: historyURL)
        let old = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("5")], cursor: Cursor()), formulaText: "5", result: "5", angleUnit: "DEG", displayPrecision: 10)
        try disk.append(old)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        process.arguments = ["PaperCalcUITests.JournaledHistoryProcessTests/testModelRecoversStagedResultAfterAbruptExit"]
        var childEnvironment = environment
        childEnvironment["PAPERCALC_MODEL_CRASH_ROOT"] = root.path
        process.environment = childEnvironment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 73)
        XCTAssertEqual(try disk.load().map(\.result), ["5"])
        XCTAssertEqual(try PendingHistoryJournal(fileURL: journalURL).load().map(\.entry.result), ["7"])

        let store = RetryableLocalHistoryStore(historyURL: historyURL, journalURL: journalURL)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        XCTAssertEqual(try store.load().map(\.result), ["7", "5"])
        XCTAssertTrue(try PendingHistoryJournal(fileURL: journalURL).load().isEmpty)
    }
}

private final class ExitAfterHistoryCommit: CalculationHistoryAccess, @unchecked Sendable {
    private let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func append(_ entry: CalculationHistoryEntry) throws {
        try base.append(entry)
        _exit(75)
    }
    func delete(id: UUID) throws { try base.delete(id: id) }
}

private final class ModelFailingHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    private let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func append(_ entry: CalculationHistoryEntry) throws { throw Failure.unavailable }
    func delete(id: UUID) throws { try base.delete(id: id) }
}
#endif
