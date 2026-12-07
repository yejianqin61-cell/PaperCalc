import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncBootstrapTests: XCTestCase {
    private func temporaryDirectory() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    func testHardLinkedDataAndLocksAreRejectedBeforeWrites() throws {
        for alias in ["identity.json", "identity.json.sync-lock", "identity.json.bootstrap.sync-lock"] {
            let root = try temporaryDirectory()
            let legacy = root.appendingPathComponent("legacy.json")
            let identity = root.appendingPathComponent("identity.json")
            let replica = root.appendingPathComponent("replica.json")
            let bytes = Data("original history bytes".utf8)
            try bytes.write(to: legacy)
            try FileManager.default.linkItem(at: legacy, to: root.appendingPathComponent(alias))
            XCTAssertThrowsError(try HistorySyncBootstrap.prepare(legacyURL: legacy, identityURL: identity, replicaURL: replica)) {
                XCTAssertEqual($0 as? HistorySyncBootstrap.Failure, .overlappingPaths)
            }
            XCTAssertEqual(try Data(contentsOf: legacy), bytes)
            XCTAssertEqual(try Data(contentsOf: root.appendingPathComponent(alias)), bytes)
            XCTAssertFalse(FileManager.default.fileExists(atPath: replica.path))
        }
    }

    func testConcurrentPrepareImportsOnce() async throws {
        let root = try temporaryDirectory()
        let legacyURL = root.appendingPathComponent("legacy.json"), identityURL = root.appendingPathComponent("identity.json"), replicaURL = root.appendingPathComponent("replica.json")
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("2")], cursor: Cursor()), formulaText: "2", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try CalculationHistoryStore(fileURL: legacyURL).append(entry)
        let counts = try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0..<12 {
                group.addTask {
                    try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL).imported.imported
                }
            }
            var result: [Int] = []
            for try await count in group { result.append(count) }
            return result
        }
        XCTAssertEqual(counts.reduce(0, +), 1)
        let identity = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
        XCTAssertEqual(try HistorySyncReplicaStore(fileURL: replicaURL, deviceID: identity).load(), [entry])
    }

    func testPrepareIsRepeatableAndPreservesLegacy() throws {
        let root = try temporaryDirectory()
        let legacyURL = root.appendingPathComponent("legacy.json")
        let identityURL = root.appendingPathComponent("identity.json")
        let replicaURL = root.appendingPathComponent("replica.json")
        let legacy = CalculationHistoryStore(fileURL: legacyURL)
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("2")], cursor: Cursor()), formulaText: "2", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try legacy.append(entry)
        let original = try Data(contentsOf: legacyURL)
        let first = try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL)
        XCTAssertEqual(first.imported.imported, 1)
        XCTAssertEqual(try first.store.load(), [entry])
        let identity = try Data(contentsOf: identityURL)
        let second = try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL)
        XCTAssertEqual(second.imported.imported, 0)
        XCTAssertEqual(second.imported.alreadyPresent, 1)
        XCTAssertEqual(try Data(contentsOf: identityURL), identity)
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
        try second.store.delete(id: entry.id)
        let third = try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL)
        XCTAssertEqual(third.imported.tombstonesPreserved, 1)
        XCTAssertTrue(try third.store.load().isEmpty)
    }

    func testMissingIdentityDoesNotReplaceOrCreateData() throws {
        let root = try temporaryDirectory()
        let legacyURL = root.appendingPathComponent("legacy.json"), identityURL = root.appendingPathComponent("identity.json"), replicaURL = root.appendingPathComponent("replica.json")
        let store = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: UUID())
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        try store.append(entry)
        let before = try Data(contentsOf: replicaURL)
        XCTAssertThrowsError(try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL)) {
            XCTAssertEqual($0 as? HistorySyncBootstrap.Failure, .missingIdentity)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: identityURL.path))
        XCTAssertEqual(try Data(contentsOf: replicaURL), before)
    }

    func testBadLegacyAndOverlappingPathsAreRejected() throws {
        let root = try temporaryDirectory()
        let legacyURL = root.appendingPathComponent("legacy.json"), identityURL = root.appendingPathComponent("identity.json"), replicaURL = root.appendingPathComponent("replica.json")
        let invalid = Data("{\"version\":99}".utf8)
        try invalid.write(to: legacyURL)
        XCTAssertThrowsError(try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL))
        XCTAssertFalse(FileManager.default.fileExists(atPath: identityURL.path))
        XCTAssertEqual(try Data(contentsOf: legacyURL), invalid)
        XCTAssertThrowsError(try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: identityURL)) {
            XCTAssertEqual($0 as? HistorySyncBootstrap.Failure, .overlappingPaths)
        }
        let lockCollision = root.appendingPathComponent("identity.json.sync-lock")
        XCTAssertThrowsError(try HistorySyncBootstrap.prepare(legacyURL: lockCollision, identityURL: identityURL, replicaURL: replicaURL)) {
            XCTAssertEqual($0 as? HistorySyncBootstrap.Failure, .overlappingPaths)
        }
    }
}
