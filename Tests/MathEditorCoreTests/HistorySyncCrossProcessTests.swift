#if os(Linux)
import Foundation
import Glibc
import XCTest
@testable import MathEditorCore

final class HistorySyncCrossProcessTests: XCTestCase {
    func testUnrelatedFilesDoNotBlockAndSameFileWaitCanCancel() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let firstURL = root.appendingPathComponent("first.json")
        let fd = open(root.appendingPathComponent("first.json.sync-lock").path, O_CREAT | O_RDWR | O_CLOEXEC, mode_t(0o600))
        XCTAssertGreaterThanOrEqual(fd, 0)
        guard fd >= 0 else { return }
        XCTAssertEqual(flock(fd, LOCK_EX), 0)
        defer { _ = flock(fd, LOCK_UN); _ = close(fd) }
        let first = Task.detached { try HistorySyncDeviceIdentity(fileURL: firstURL).loadOrCreate() }
        try await Task.sleep(for: .milliseconds(50))
        let waiterFinished = DispatchSemaphore(value: 0)
        let waiter = Task.detached { () -> Bool in
            defer { waiterFinished.signal() }
            do { _ = try HistorySyncDeviceIdentity(fileURL: firstURL).loadOrCreate(); return false }
            catch is CancellationError { return true }
            catch { return false }
        }
        let otherFinished = DispatchSemaphore(value: 0)
        let other = Task.detached { () throws -> UUID in
            defer { otherFinished.signal() }
            return try HistorySyncDeviceIdentity(fileURL: root.appendingPathComponent("other.json")).loadOrCreate()
        }
        try await Task.sleep(for: .milliseconds(50))
        waiter.cancel()
        let otherStatus = otherFinished.wait(timeout: .now() + 1)
        let waiterStatus = waiterFinished.wait(timeout: .now() + 1)
        first.cancel()
        _ = flock(fd, LOCK_UN)
        _ = try? await first.value
        let wasCancelled = await waiter.value
        _ = try await other.value
        XCTAssertEqual(otherStatus, .success, "unrelated file was blocked")
        XCTAssertEqual(waiterStatus, .success, "cancelled same-file waiter was blocked")
        XCTAssertTrue(wasCancelled)
    }

    func testSameProcessConcurrentReplicaWritesArePreserved() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: UUID())
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<40 {
                group.addTask {
                    let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: String(index), result: String(index), angleUnit: "DEG", displayPrecision: 10)
                    try store.append(entry)
                }
            }
            try await group.waitForAll()
        }
        XCTAssertEqual(Set(try store.load().map(\.result)), Set((0..<40).map(String.init)))
    }

    func testIndependentProcessesCoordinate() throws {
        let env = ProcessInfo.processInfo.environment
        if let path = env["PAPERCALC_SYNC_CHILD_ROOT"], let number = env["PAPERCALC_SYNC_CHILD_NUMBER"], let index = Int(number) {
            let root = URL(fileURLWithPath: path)
            let id = try HistorySyncDeviceIdentity(fileURL: root.appendingPathComponent("identity.json")).loadOrCreate()
            let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: id)
            let recordID = UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", index + 1))!
            let entry = CalculationHistoryEntry(id: recordID, snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: number, result: number, angleUnit: "DEG", displayPrecision: 10)
            try store.append(entry)
            return
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        var children: [(Process, Pipe)] = []
        for index in 0..<12 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            process.arguments = ["MathEditorCoreTests.HistorySyncCrossProcessTests/testIndependentProcessesCoordinate"]
            var childEnvironment = env
            childEnvironment["PAPERCALC_SYNC_CHILD_ROOT"] = root.path
            childEnvironment["PAPERCALC_SYNC_CHILD_NUMBER"] = String(index)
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
        let id = try HistorySyncDeviceIdentity(fileURL: root.appendingPathComponent("identity.json")).loadOrCreate()
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: id)
        XCTAssertEqual(try store.load().count, 12)
        XCTAssertEqual(Set(try store.load().map(\.result)), Set((0..<12).map(String.init)))
    }

    func testCancellationWhileWaitingForFileLock() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let lockURL = root.appendingPathComponent("identity.json.sync-lock")
        let fd = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC, mode_t(0o600))
        XCTAssertGreaterThanOrEqual(fd, 0)
        guard fd >= 0 else { return }
        XCTAssertEqual(flock(fd, LOCK_EX), 0)
        defer { _ = flock(fd, LOCK_UN); _ = close(fd) }
        let identity = HistorySyncDeviceIdentity(fileURL: root.appendingPathComponent("identity.json"))
        let task = Task.detached { try identity.loadOrCreate() }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("identity.json").path))
    }
}
#endif
