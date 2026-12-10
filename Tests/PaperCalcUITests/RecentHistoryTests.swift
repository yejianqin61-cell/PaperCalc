import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class RecentHistoryTests: XCTestCase {
    func testWithoutAHistoryStoreTheListIsEmpty() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            XCTAssertTrue(model.recentHistory(limit: 3).isEmpty)
            computeDoubles(["1", "2"], in: model)
            XCTAssertTrue(model.recentHistory(limit: 3).isEmpty)
            XCTAssertNil(model.historyError)
        }
    }

    func testFiveCalculationsListTheThreeNewestFirst() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let recent = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            computeDoubles(["1", "2", "3", "4", "5"], in: model)
            return model.recentHistory(limit: 3)
        }
        XCTAssertEqual(recent.map(\.result), ["10", "8", "6"])
        let stored = try store.load()
        XCTAssertEqual(recent, Array(stored.prefix(3)))
    }

    func testASingleEntryIsListedOnce() async {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            computeDoubles(["7"], in: model)
            XCTAssertEqual(model.recentHistory(limit: 3).map(\.result), ["14"])
        }
    }

    func testZeroLimitGivesAnEmptyList() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5", "4"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertTrue(model.recentHistory(limit: 0).isEmpty)
        }
    }

    func testReadFailureGivesAnEmptyListAndRaisesNoError() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertNil(model.historyError)
            store.failsReads = true
            XCTAssertTrue(model.recentHistory(limit: 3).isEmpty)
            XCTAssertNil(model.historyError)
            XCTAssertFalse(model.needsHistoryReadRetry)
        }
    }

    func testReadFailureKeepsTheExistingErrorText() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: UnavailableHistoryStore())
            let before = model.historyError
            XCTAssertNotNil(before)
            XCTAssertTrue(model.recentHistory(limit: 3).isEmpty)
            XCTAssertEqual(model.historyError, before)
        }
    }

    func testSuccessfulReadDoesNotClearAnEarlierSearchFailure() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            store.failsSearch = true
            XCTAssertTrue(model.historySearch("").isEmpty)
            let before = model.historyError
            XCTAssertNotNil(before)
            store.failsSearch = false
            XCTAssertEqual(model.recentHistory(limit: 3).map(\.result), ["5"])
            XCTAssertEqual(model.historyError, before)
            XCTAssertTrue(model.needsHistoryReadRetry)
        }
    }

    func testReadingNeitherClearsNorRetriesAFailedSave() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5"])
            store.failsAppend = true
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            computeDoubles(["1"], in: model)
            let before = model.historyError
            XCTAssertNotNil(before)
            XCTAssertEqual(model.pendingHistoryCount, 1)
            let attempts = store.appendAttempts
            _ = model.recentHistory(limit: 3)
            XCTAssertEqual(model.historyError, before)
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertEqual(store.appendAttempts, attempts)
        }
    }

    func testReadingIsNotAHistoryChange() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5", "4"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            let revision = model.historyRevision
            _ = model.recentHistory(limit: 3)
            _ = model.recentHistory(limit: 3)
            XCTAssertEqual(model.historyRevision, revision)
            XCTAssertEqual(store.appendAttempts, 0)
            XCTAssertNil(model.historyError)
        }
    }

    func testNegativeLimitsGiveAnEmptyListInsteadOfCrashing() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5", "4"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for limit in [-1, -3, Int.min] {
                XCTAssertTrue(model.recentHistory(limit: limit).isEmpty, "limit \(limit)")
            }
        }
    }

    func testSmallerLimitsKeepTheNewestEntries() async {
        await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["9", "8", "7"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertEqual(model.recentHistory(limit: 1).map(\.result), ["9"])
            XCTAssertEqual(model.recentHistory(limit: 2).map(\.result), ["9", "8"])
        }
    }

    func testOversizedLimitsStayInNewestFirstOrder() async {
        await MainActor.run {
            let all = ["9", "8", "7", "6", "5"]
            let store = RecentHistoryProbeStore(results: all)
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for limit in [10, Int.max] {
                let results = model.recentHistory(limit: limit).map(\.result)
                XCTAssertGreaterThanOrEqual(results.count, 3, "limit \(limit)")
                XCTAssertEqual(results, Array(all.prefix(results.count)), "limit \(limit)")
            }
        }
    }

    func testDeletedEntryDropsOutAndTheNextOneMovesUp() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            computeDoubles(["1", "2", "3", "4"], in: model)
            let newest = try XCTUnwrap(model.recentHistory(limit: 3).first)
            XCTAssertTrue(model.deleteHistory(id: newest.id))
            XCTAssertEqual(model.recentHistory(limit: 3).map(\.result), ["6", "4", "2"])
        }
    }

    func testEntriesWrittenElsewhereAreSeen() async throws {
        try await MainActor.run {
            let store = RecentHistoryProbeStore(results: ["5"])
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertEqual(model.recentHistory(limit: 3).map(\.result), ["5"])
            try store.append(RecentHistoryProbeStore.entry("42"))
            XCTAssertEqual(model.recentHistory(limit: 3).map(\.result), ["42", "5"])
        }
    }

    func testHistoryFromAnEarlierLaunchIsListed() async {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("history.json")
        await MainActor.run {
            let first = CalculatorScreenModel(enableAnimation: false, historyStore: CalculationHistoryStore(fileURL: file))
            computeDoubles(["1", "2"], in: first)
            let second = CalculatorScreenModel(enableAnimation: false, historyStore: CalculationHistoryStore(fileURL: file))
            XCTAssertEqual(second.recentHistory(limit: 3).map(\.result), ["4", "2"])
        }
    }

    func testSyncReplicaStoreAlsoListsNewestFirst() async {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: UUID())
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: replica)
            computeDoubles(["1", "2", "3", "4"], in: model)
            XCTAssertEqual(model.recentHistory(limit: 3).map(\.result), ["8", "6", "4"])
        }
    }

    func testARecentEntryCanBePutBackIntoTheEditor() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            computeDoubles(["1", "2"], in: model)
            model.sendKey("AC")
            let older = try XCTUnwrap(model.recentHistory(limit: 3).last)
            model.restoreHistory(older)
            XCTAssertEqual(model.snapshot.expression, older.snapshot.expression)
            XCTAssertEqual(model.calculationPreview, "2")
        }
    }

    private func temporaryRoot() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }
}

@MainActor
private func computeDoubles(_ digits: [String], in model: CalculatorScreenModel) {
    for digit in digits {
        for key in ["AC", digit, "+", digit, "="] { model.sendKey(key) }
    }
}

private final class RecentHistoryProbeStore: CalculationHistoryAccess, @unchecked Sendable {
    struct Failure: Error {}

    var entries: [CalculationHistoryEntry]
    var failsReads = false
    var failsSearch = false
    var failsAppend = false
    private(set) var appendAttempts = 0

    init(results: [String]) {
        entries = results.map { Self.entry($0) }
    }

    static func entry(_ result: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number(result)], cursor: Cursor()),
                                formulaText: result, result: result, angleUnit: "deg", displayPrecision: 10)
    }

    func load() throws -> [CalculationHistoryEntry] {
        if failsReads { throw Failure() }
        return entries
    }

    func search(_ query: String) throws -> [CalculationHistoryEntry] {
        if failsReads || failsSearch { throw Failure() }
        return entries
    }

    func append(_ entry: CalculationHistoryEntry) throws {
        appendAttempts += 1
        if failsAppend { throw Failure() }
        entries.insert(entry, at: 0)
    }

    func delete(id: UUID) throws {
        entries.removeAll { $0.id == id }
    }
}
