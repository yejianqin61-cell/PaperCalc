import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncAccountBindingStoreTests: XCTestCase {
    private func root() -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return directory
    }
    func testExplicitBindingSurvivesReopenAndRejectsDifferentAccount() throws {
        let root = root(), binding = root.appendingPathComponent("binding.json"), replica = root.appendingPathComponent("replica.json")
        let first = try HistorySyncAccountBindingStore(bindingURL: binding, replicaURL: replica)
        XCTAssertThrowsError(try first.verify(accountIdentifier: "A")) { XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .notInitialized) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: binding.path))
        try first.initialize(accountIdentifier: "A")
        let bytes = try Data(contentsOf: binding)
        let reopened = try HistorySyncAccountBindingStore(bindingURL: binding, replicaURL: replica)
        try reopened.verify(accountIdentifier: "A")
        try reopened.initialize(accountIdentifier: "A")
        XCTAssertThrowsError(try reopened.verify(accountIdentifier: "B")) { XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .accountMismatch) }
        XCTAssertThrowsError(try reopened.initialize(accountIdentifier: "B")) { XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .accountMismatch) }
        XCTAssertEqual(try Data(contentsOf: binding), bytes)
        let otherReplica = try HistorySyncAccountBindingStore(bindingURL: binding, replicaURL: root.appendingPathComponent("other.json"))
        XCTAssertThrowsError(try otherReplica.verify(accountIdentifier: "A")) { XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .replicaChanged) }
        try FileManager.default.removeItem(at: binding)
        XCTAssertThrowsError(try reopened.verify(accountIdentifier: "A")) { XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .notInitialized) }
    }
    func testInvalidArchiveAndOverlappingPathsFailWithoutOverwrite() throws {
        let root = root()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent("binding.json"), replica = root.appendingPathComponent("replica.json")
        let store = try HistorySyncAccountBindingStore(bindingURL: file, replicaURL: replica)
        for text in ["{\"version\":99}", "not-json", String(repeating: "x", count: 4097)] {
            let bytes = Data(text.utf8)
            try bytes.write(to: file)
            XCTAssertThrowsError(try store.initialize(accountIdentifier: "A"))
            XCTAssertEqual(try Data(contentsOf: file), bytes)
        }
        XCTAssertThrowsError(try HistorySyncAccountBindingStore(bindingURL: replica, replicaURL: replica))
        XCTAssertThrowsError(try HistorySyncAccountBindingStore(bindingURL: URL(string: "https://example.com/binding")!, replicaURL: replica))
    }
    func testConcurrentDifferentInitializationsOnlyOneWins() async throws {
        let root = root(), file = root.appendingPathComponent("binding.json"), replica = root.appendingPathComponent("replica.json")
        let store = try HistorySyncAccountBindingStore(bindingURL: file, replicaURL: replica)
        let results = await withTaskGroup(of: String?.self) { group in
            for account in ["A", "B"] {
                group.addTask { do { try store.initialize(accountIdentifier: account); return account } catch { return nil } }
            }
            var values: [String] = []
            for await value in group { if let value { values.append(value) } }
            return values
        }
        XCTAssertEqual(results.count, 1)
        try store.verify(accountIdentifier: try XCTUnwrap(results.first))
        XCTAssertThrowsError(try store.verify(accountIdentifier: results.first == "A" ? "B" : "A"))
    }
}
