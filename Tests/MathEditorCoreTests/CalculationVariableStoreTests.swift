import Foundation
import XCTest
@testable import MathEditorCore

final class CalculationVariableStoreTests: XCTestCase {
    func testConcurrentInstancesPreserveDistinctSlots() throws {
        final class Errors: @unchecked Sendable {
            private let lock = NSLock()
            private var failures: [String] = []
            func record(_ error: Error) { lock.withLock { failures.append(String(describing: error)) } }
            var all: [String] { lock.withLock { failures } }
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("variables.json")
        let names = ["A", "B", "C", "D", "E", "F"]
        let errors = Errors()
        DispatchQueue.concurrentPerform(iterations: names.count) { index in
            do { try CalculationVariableStore(fileURL: url).set(names[index], value: String(index + 1)) }
            catch { errors.record(error) }
        }
        XCTAssertEqual(errors.all, [])
        XCTAssertEqual(try CalculationVariableStore(fileURL: url).load(),
                       Dictionary(uniqueKeysWithValues: names.enumerated().map { ($0.element, String($0.offset + 1)) }))
    }
}
