import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncFileCASBackendTests: XCTestCase {
    private func root() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
    private func record(_ suffix: Int) -> HistorySyncRecord {
        let id = UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", suffix))!
        let device = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let entry = CalculationHistoryEntry(id: id, snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: String(suffix), result: String(suffix), angleUnit: "DEG", displayPrecision: 10)
        return HistorySyncRecord(id: id, version: HistorySyncVersion(counter: 1, deviceID: device), entry: entry)
    }

    func testFileSymlinkCannotRedirectCASWrites() async throws {
        let directory = try root(), target = directory.appendingPathComponent("remote.json")
        let backend = try HistorySyncFileCASBackend(fileURL: target)
        let original = record(1)
        let created = try await backend.compareAndSwap(expectedRevision: nil, records: [original])
        XCTAssertTrue(created)
        let revision = try await backend.read().revision
        let bytes = try Data(contentsOf: target)
        let alias = directory.appendingPathComponent("alias.json")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: target)
        let aliasedBackend = try HistorySyncFileCASBackend(fileURL: alias)
        do {
            _ = try await aliasedBackend.read()
            XCTFail("expected symbolic link rejection on read")
        } catch HistorySyncFileLock.Failure.symbolicLink { }
        let transport = try HistorySyncCASTransport(backend: aliasedBackend)
        do {
            _ = try await transport.exchange([original])
            XCTFail("expected symbolic link rejection for no-op sync")
        } catch HistorySyncFileLock.Failure.symbolicLink { }
        let dangling = directory.appendingPathComponent("dangling.json")
        try FileManager.default.createSymbolicLink(at: dangling, withDestinationURL: directory.appendingPathComponent("absent.json"))
        do {
            _ = try await HistorySyncFileCASBackend(fileURL: dangling).read()
            XCTFail("expected dangling symbolic link rejection")
        } catch HistorySyncFileLock.Failure.symbolicLink { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("absent.json").path))
        do {
            _ = try await aliasedBackend.compareAndSwap(expectedRevision: revision, records: [record(2)])
            XCTFail("expected symbolic link rejection")
        } catch HistorySyncFileLock.Failure.symbolicLink { }
        XCTAssertEqual(try Data(contentsOf: target), bytes)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: alias.path), target.path)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("alias.json.sync-lock").path))
    }

    func testHardLinkedLockDoesNotOverwriteCASArchive() async throws {
        let directory = try root(), url = directory.appendingPathComponent("remote.json")
        let backend = try HistorySyncFileCASBackend(fileURL: url)
        let original = record(1)
        let created = try await backend.compareAndSwap(expectedRevision: nil, records: [original])
        XCTAssertTrue(created)
        let revision = try await backend.read().revision
        let before = try Data(contentsOf: url)
        let lock = directory.appendingPathComponent("remote.json.sync-lock")
        try FileManager.default.removeItem(at: lock)
        try FileManager.default.linkItem(at: url, to: lock)
        do {
            _ = try await backend.compareAndSwap(expectedRevision: revision, records: [record(2)])
            XCTFail("expected hard-linked lock rejection")
        } catch HistorySyncFileLock.Failure.overlappingPaths { }
        XCTAssertEqual(try Data(contentsOf: url), before)
        XCTAssertEqual(try Data(contentsOf: lock), before)
        let after = try await backend.read()
        XCTAssertEqual(after.revision, revision)
        XCTAssertEqual(after.records, [original])
    }

    func testConditionalWriteAndInvalidFilesFailClosed() async throws {
        let directory = try root(), url = directory.appendingPathComponent("remote.json")
        let first = try HistorySyncFileCASBackend(fileURL: url)
        let second = try HistorySyncFileCASBackend(fileURL: url)
        let absent = try await first.read()
        XCTAssertNil(absent.revision)
        let saved = try await first.compareAndSwap(expectedRevision: nil, records: [record(1)])
        XCTAssertTrue(saved)
        let stale = try await second.compareAndSwap(expectedRevision: nil, records: [record(2)])
        XCTAssertFalse(stale)
        let snapshot = try await second.read()
        XCTAssertEqual(snapshot.records.count, 1)
        let updated = try await second.compareAndSwap(expectedRevision: snapshot.revision, records: [record(1), record(2)])
        XCTAssertTrue(updated)
        let after = try await first.read()
        XCTAssertNotEqual(snapshot.revision, after.revision)
        XCTAssertEqual(after.records.count, 2)
        let unsupported = Data("{\"version\":99}".utf8)
        try unsupported.write(to: url)
        do { _ = try await first.compareAndSwap(expectedRevision: nil, records: []); XCTFail("expected unsupported archive") }
        catch HistorySyncFileCASBackend.Failure.unsupportedVersion(99) { }
        XCTAssertEqual(try Data(contentsOf: url), unsupported)
    }

    func testCapacityFailureDoesNotCreateArchive() async throws {
        let directory = try root(), url = directory.appendingPathComponent("remote.json")
        let backend = try HistorySyncFileCASBackend(fileURL: url, maxArchiveBytes: 64)
        do { _ = try await backend.compareAndSwap(expectedRevision: nil, records: [record(1)]); XCTFail("expected capacity error") }
        catch HistorySyncFileCASBackend.Failure.capacityExceeded { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    #if os(Linux)
    func testIndependentProcessesMergeWithoutLostRecords() async throws {
        let env = ProcessInfo.processInfo.environment
        if let path = env["PAPERCALC_CAS_CHILD_ROOT"], let text = env["PAPERCALC_CAS_CHILD_NUMBER"], let index = Int(text) {
            let backend = try HistorySyncFileCASBackend(fileURL: URL(fileURLWithPath: path).appendingPathComponent("remote.json"))
            let transport = try HistorySyncCASTransport(backend: backend, maxAttempts: 16)
            _ = try await transport.exchange([record(index + 1)])
            return
        }
        let directory = try root()
        var children: [(Process, Pipe)] = []
        for index in 0..<8 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            process.arguments = ["MathEditorCoreTests.HistorySyncFileCASBackendTests/testIndependentProcessesMergeWithoutLostRecords"]
            var childEnvironment = env
            childEnvironment["PAPERCALC_CAS_CHILD_ROOT"] = directory.path
            childEnvironment["PAPERCALC_CAS_CHILD_NUMBER"] = String(index)
            process.environment = childEnvironment
            let output = Pipe()
            process.standardOutput = output
            process.standardError = output
            try process.run()
            children.append((process, output))
        }
        for (process, output) in children {
            process.waitUntilExit()
            let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            XCTAssertEqual(process.terminationStatus, 0, text)
        }
        let backend = try HistorySyncFileCASBackend(fileURL: directory.appendingPathComponent("remote.json"))
        let result = try await backend.read()
        XCTAssertEqual(Set(result.records.compactMap { $0.entry?.result }), Set((1...8).map(String.init)))
    }
    #endif
}
