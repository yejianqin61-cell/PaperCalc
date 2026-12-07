import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncActivationTests: XCTestCase {
    private func root() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
    private func activation(_ root: URL) -> HistorySyncActivation {
        HistorySyncActivation(legacyURL: root.appendingPathComponent("legacy"), identityURL: root.appendingPathComponent("identity"), replicaURL: root.appendingPathComponent("replica"), markerURL: root.appendingPathComponent("activated"))
    }
    private func entry(_ id: UUID, _ result: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: 10), snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: result, angleUnit: "DEG", displayPrecision: 10)
    }

    func testHardLinkedMarkerLockIsRejectedBeforeActivation() throws {
        let directory = try root()
        let legacy = directory.appendingPathComponent("legacy")
        let bytes = Data("original history bytes".utf8)
        try bytes.write(to: legacy)
        try FileManager.default.linkItem(at: legacy, to: directory.appendingPathComponent("activated.sync-lock"))
        let target = activation(directory)
        for operation in [{ _ = try target.activateAfterQuiescingLegacyWrites() }, { _ = try target.reopen() }] {
            XCTAssertThrowsError(try operation()) {
                XCTAssertEqual($0 as? HistorySyncActivation.Failure, .overlappingPaths)
            }
            XCTAssertEqual(try Data(contentsOf: legacy), bytes)
            XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("activated").path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("identity").path))
        }
    }

    func testActivationReopensReplicaWithoutReimportingLegacy() throws {
        let directory = try root(), id = UUID()
        let legacyURL = directory.appendingPathComponent("legacy")
        let legacy = CalculationHistoryStore(fileURL: legacyURL)
        try legacy.append(entry(id, "old"))
        let original = try Data(contentsOf: legacyURL)
        let activation = activation(directory)
        XCTAssertThrowsError(try activation.reopen()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .notActivated) }
        let store = try activation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try store.load().map(\.result), ["old"])
        try store.upsert(entry(id, "new"))
        let reopened = try self.activation(directory).reopen()
        XCTAssertEqual(try reopened.load().map(\.result), ["new"])
        let repeated = try activation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try repeated.load().map(\.result), ["new"])
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
    }

    func testEmptyActivationAndMissingReplicaFailClosed() throws {
        let directory = try root()
        let activation = activation(directory)
        _ = try activation.activateAfterQuiescingLegacyWrites()
        XCTAssertTrue(try activation.reopen().load().isEmpty)
        try FileManager.default.removeItem(at: directory.appendingPathComponent("replica"))
        XCTAssertThrowsError(try activation.reopen()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .missingFiles) }
        XCTAssertThrowsError(try activation.activateAfterQuiescingLegacyWrites()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .missingFiles) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("replica").path))
    }

    func testCorruptMarkerAndChangedPathsDoNotFallback() throws {
        let directory = try root()
        let markerURL = directory.appendingPathComponent("activated")
        let activation = activation(directory)
        _ = try activation.activateAfterQuiescingLegacyWrites()
        let marker = try Data(contentsOf: markerURL)
        let changed = HistorySyncActivation(legacyURL: directory.appendingPathComponent("legacy"), identityURL: directory.appendingPathComponent("identity"), replicaURL: directory.appendingPathComponent("other"), markerURL: markerURL)
        XCTAssertThrowsError(try changed.reopen()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .pathsChanged) }
        let unsupported = Data("{\"version\":99}".utf8)
        try unsupported.write(to: markerURL)
        XCTAssertThrowsError(try activation.reopen()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .unsupportedVersion(99)) }
        XCTAssertEqual(try Data(contentsOf: markerURL), unsupported)
        try marker.write(to: markerURL)
        try FileManager.default.removeItem(at: directory.appendingPathComponent("identity"))
        XCTAssertThrowsError(try activation.reopen()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .missingFiles) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("identity").path))
    }

    func testConcurrentActivationIsIdempotent() async throws {
        let directory = try root(), id = UUID()
        try CalculationHistoryStore(fileURL: directory.appendingPathComponent("legacy")).append(entry(id, "1"))
        let activation = activation(directory)
        try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0..<12 { group.addTask { try activation.activateAfterQuiescingLegacyWrites().load().count } }
            for try await count in group { XCTAssertEqual(count, 1) }
        }
        XCTAssertEqual(try activation.reopen().load().count, 1)
    }

    func testOverlappingPathsFailBeforeChanges() throws {
        let directory = try root()
        let same = directory.appendingPathComponent("same")
        let invalid = HistorySyncActivation(legacyURL: same, identityURL: same, replicaURL: directory.appendingPathComponent("replica"), markerURL: directory.appendingPathComponent("marker"))
        XCTAssertThrowsError(try invalid.activateAfterQuiescingLegacyWrites()) { XCTAssertEqual($0 as? HistorySyncActivation.Failure, .overlappingPaths) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: same.path))
    }
}
