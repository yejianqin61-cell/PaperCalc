import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncDeviceIdentityTests: XCTestCase {
    private func temporaryDirectory() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    func testFileSymlinkIsRejectedButDirectorySymlinkWorks() throws {
        let root = try temporaryDirectory()
        let realDirectory = root.appendingPathComponent("real")
        try FileManager.default.createDirectory(at: realDirectory, withIntermediateDirectories: true)
        let target = realDirectory.appendingPathComponent("identity.json")
        let id = try HistorySyncDeviceIdentity(fileURL: target).loadOrCreate()
        let bytes = try Data(contentsOf: target)
        let alias = root.appendingPathComponent("alias.json")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: target)
        XCTAssertThrowsError(try HistorySyncDeviceIdentity(fileURL: alias).loadOrCreate()) {
            XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink)
        }
        XCTAssertEqual(try Data(contentsOf: target), bytes)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: alias.path), target.path)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("alias.json.sync-lock").path))
        let directoryAlias = root.appendingPathComponent("linked-directory")
        try FileManager.default.createSymbolicLink(at: directoryAlias, withDestinationURL: realDirectory)
        XCTAssertEqual(try HistorySyncDeviceIdentity(fileURL: directoryAlias.appendingPathComponent("identity.json")).loadOrCreate(), id)
        let dangling = root.appendingPathComponent("dangling.json")
        try FileManager.default.createSymbolicLink(at: dangling, withDestinationURL: root.appendingPathComponent("missing.json"))
        XCTAssertThrowsError(try HistorySyncDeviceIdentity(fileURL: dangling).loadOrCreate()) {
            XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("missing.json").path))
    }

    func testHardLinkedLockDoesNotAlterIdentity() throws {
        let root = try temporaryDirectory(), url = root.appendingPathComponent("identity.json")
        let identity = HistorySyncDeviceIdentity(fileURL: url)
        _ = try identity.loadOrCreate()
        let before = try Data(contentsOf: url)
        let lock = root.appendingPathComponent("identity.json.sync-lock")
        try FileManager.default.removeItem(at: lock)
        try FileManager.default.linkItem(at: url, to: lock)
        XCTAssertThrowsError(try identity.loadOrCreate()) {
            XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .overlappingPaths)
        }
        XCTAssertEqual(try Data(contentsOf: url), before)
        XCTAssertEqual(try Data(contentsOf: lock), before)
    }

    func testIdentitySurvivesReopenAndWorksWithReplica() throws {
        let root = try temporaryDirectory()
        let url = root.appendingPathComponent("identity.json")
        let first = try HistorySyncDeviceIdentity(fileURL: url).loadOrCreate()
        let second = try HistorySyncDeviceIdentity(fileURL: url).loadOrCreate()
        XCTAssertEqual(first, second)
        let replicaURL = root.appendingPathComponent("replica.json")
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        try HistorySyncReplicaStore(fileURL: replicaURL, deviceID: first).upsert(entry)
        let reopened = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: second)
        XCTAssertEqual(try reopened.snapshot().first?.entry, entry)
        let another = try HistorySyncDeviceIdentity(fileURL: root.appendingPathComponent("another.json")).loadOrCreate()
        XCTAssertNotEqual(first, another)
    }

    func testConcurrentInstancesReturnTheSameIdentity() async throws {
        let root = try temporaryDirectory()
        let url = root.appendingPathComponent("identity.json")
        let identities = try await withThrowingTaskGroup(of: UUID.self) { group in
            for _ in 0..<40 {
                group.addTask { try HistorySyncDeviceIdentity(fileURL: url).loadOrCreate() }
            }
            var result: [UUID] = []
            for try await id in group { result.append(id) }
            return result
        }
        XCTAssertEqual(identities.count, 40)
        XCTAssertEqual(Set(identities).count, 1)
    }

    func testInvalidOrFutureArchiveIsNotOverwritten() throws {
        let root = try temporaryDirectory(), url = root.appendingPathComponent("identity.json")
        let identity = HistorySyncDeviceIdentity(fileURL: url)
        for content in ["{\"version\":99}", "{\"version\":1,\"deviceID\":\"invalid\"}", "broken"] {
            let original = Data(content.utf8)
            try original.write(to: url)
            XCTAssertThrowsError(try identity.loadOrCreate())
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }
}
