import Foundation
import XCTest
import SymEngineBridge
@testable import MathSolverCore

final class SymEngineDifferentiatorTests: XCTestCase {
    func testExpansionPrecancelledTaskReturnsCancellation() {
        final class Flag: @unchecked Sendable {
            private let lock = NSLock()
            private var cancelled = false
            func mark() { lock.withLock { cancelled = true } }
            var value: Bool { lock.withLock { cancelled } }
        }
        let (gate, release) = AsyncStream<Void>.makeStream()
        let finished = DispatchSemaphore(value: 0)
        let flag = Flag()
        let task = Task.detached {
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            do { _ = try SymEngineExpander.expand("(x+1)^2") }
            catch is CancellationError { flag.mark() }
            catch { }
            finished.signal()
        }
        task.cancel()
        release.finish()
        XCTAssertEqual(finished.wait(timeout: .now() + 3), .success)
        XCTAssertTrue(flag.value)
    }
    func testExpansionThroughRealKernel() throws {
        XCTAssertEqual(try SymEngineExpander.expand("(x+1)^2"), "1 + 2*x + x**2")
        XCTAssertEqual(try SymEngineExpander.expand("(x-1)*(x+1)"), "-1 + x**2")
        XCTAssertEqual(try SymEngineExpander.expand("7"), "7")
        for invalid in ["", "x\0+1", String(repeating: "x", count: 8193)] {
            XCTAssertThrowsError(try SymEngineExpander.expand(invalid)) {
                XCTAssertEqual($0 as? SymEngineExpander.ExpansionError, .invalidInput)
            }
        }
        XCTAssertThrowsError(try SymEngineExpander.expand("foo("))
        var output: [CChar] = [65, 65]
        let status = output.withUnsafeMutableBufferPointer { papercalc_expand("(x+1)^2", $0.baseAddress, $0.count) }
        XCTAssertEqual(status, -1)
        XCTAssertEqual(output[0], 0)
    }
    func testConcurrentDifferentiationAndPolynomialSolving() {
        final class Failures: @unchecked Sendable {
            private let lock = NSLock()
            private var count = 0
            func record() { lock.withLock { count += 1 } }
            var value: Int { lock.withLock { count } }
        }
        let failures = Failures()
        DispatchQueue.concurrentPerform(iterations: 80) { index in
            do {
                if index % 3 == 0 {
                    if try SymEngineDifferentiator.differentiate("x^3", order: 2) != "6*x" { failures.record() }
                } else if index % 3 == 1 {
                    if try Set(SymEnginePolynomialSolver.solveRealPolynomial("x^2-5*x+6")) != Set(["2", "3"]) { failures.record() }
                } else {
                    if try SymEngineExpander.expand("(x+1)^2") != "1 + 2*x + x**2" { failures.record() }
                }
            } catch { failures.record() }
        }
        XCTAssertEqual(failures.value, 0)
    }
    func testPrecancelledTaskReturnsCancellation() {
        final class Flag: @unchecked Sendable {
            private let lock = NSLock()
            private var cancelled = false
            func mark() { lock.withLock { cancelled = true } }
            var value: Bool { lock.withLock { cancelled } }
        }
        let (gate, release) = AsyncStream<Void>.makeStream()
        let finished = DispatchSemaphore(value: 0)
        let flag = Flag()
        let task = Task.detached {
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            do { _ = try SymEngineDifferentiator.differentiate("x^3") }
            catch is CancellationError { flag.mark() }
            catch { }
            finished.signal()
        }
        task.cancel()
        release.finish()
        XCTAssertEqual(finished.wait(timeout: .now() + 3), .success)
        XCTAssertTrue(flag.value)
    }
    func testBasicAndHigherOrderDerivatives() throws {
        XCTAssertEqual(try SymEngineDifferentiator.differentiate("x^3", order: 2), "6*x")
        XCTAssertEqual(try SymEngineDifferentiator.differentiate("sin(x)"), "cos(x)")
        XCTAssertEqual(try SymEngineDifferentiator.differentiate("t^2", variable: "t"), "2*t")
        XCTAssertEqual(try SymEngineDifferentiator.differentiate("7"), "0")
        XCTAssertEqual(try SymEngineDifferentiator.differentiate("x^16", order: 16), "20922789888000")
    }

    func testInvalidInputsAndParseErrors() {
        for order in [0, 17, -1] {
            XCTAssertThrowsError(try SymEngineDifferentiator.differentiate("x", order: order)) {
                XCTAssertEqual($0 as? SymEngineDifferentiator.DifferentiationError, .invalidInput)
            }
        }
        for variable in ["", "1x", "x+y", "x\0y"] {
            XCTAssertThrowsError(try SymEngineDifferentiator.differentiate("x", variable: variable)) {
                XCTAssertEqual($0 as? SymEngineDifferentiator.DifferentiationError, .invalidInput)
            }
        }
        for expression in ["", "x\0+1", String(repeating: "x", count: 8193)] {
            XCTAssertThrowsError(try SymEngineDifferentiator.differentiate(expression)) {
                XCTAssertEqual($0 as? SymEngineDifferentiator.DifferentiationError, .invalidInput)
            }
        }
        XCTAssertThrowsError(try SymEngineDifferentiator.differentiate("foo(")) {
            guard case .symEngine = $0 as? SymEngineDifferentiator.DifferentiationError else { return XCTFail("expected parse error: \($0)") }
        }
    }

    func testBridgeRejectsSmallOutputWithoutPartialResult() {
        var output: [CChar] = [65, 65]
        let status = output.withUnsafeMutableBufferPointer { buffer in
            papercalc_differentiate("x^3", "x", 1, buffer.baseAddress, buffer.count)
        }
        XCTAssertEqual(status, -1)
        XCTAssertEqual(output[0], 0)
    }
}
