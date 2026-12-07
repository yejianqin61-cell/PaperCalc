import XCTest
import Foundation
import LibBFBridge
import MathEditorCore
@testable import MathSolverCore

private final class NativeCancellationGate: @unchecked Sendable {
    let started = DispatchSemaphore(value: 0)
    let proceed = DispatchSemaphore(value: 0)
    let finished = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var calls = 0
    private var result: Int32 = 0
    func tick() {
        calls += 1
        if calls == 8 { started.signal(); proceed.wait() }
    }
    func setResult(_ value: Int32) { lock.withLock { result = value } }
    var status: Int32 { lock.withLock { result } }
}

final class CalcEngineTests: XCTestCase {
    func testCancellationDuringSynchronousNativeCallDiscardsResult() throws {
        let gate = NativeCancellationGate()
        let task = Task.detached {
            do {
                let status = try CalcEngine.withNativeCancellation {
                    gate.started.signal()
                    gate.proceed.wait()
                    return 42
                }
                gate.setResult(status)
            } catch is CancellationError {
                gate.setResult(-9)
            } catch { }
            gate.finished.signal()
        }
        defer { gate.proceed.signal() }
        XCTAssertEqual(gate.started.wait(timeout: .now() + 3), .success)
        task.cancel()
        gate.proceed.signal()
        XCTAssertEqual(gate.finished.wait(timeout: .now() + 3), .success)
        XCTAssertEqual(gate.status, -9)
        XCTAssertEqual(try CalcEngine.withNativeCancellation { 42 }, 42)
    }
    func testCancelledTaskDoesNotStartStandaloneNativeCalculations() {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let finished = DispatchSemaphore(value: 0)
        let result = NativeCancellationGate()
        let task = Task.detached {
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            let operations: [() throws -> String] = [
                { try CalcEngine.integerRatioDecimal(numerator: "1", denominator: "2") },
                { try CalcEngine.exponential(base10: false, numerator: "1", denominator: "1") },
                { try CalcEngine.hyperbolic(.sinh, numerator: "1", denominator: "1") },
                { try CalcEngine.trigonometric(.sin, numerator: "1", denominator: "1", degrees: true) },
                { try CalcEngine.logarithm(numerator: "2", denominator: "1", baseNumerator: "3", baseDenominator: "1") },
                { try CalcEngine.logarithm(numerator: "2", denominator: "1", base10: false) },
                { try CalcEngine.rationalPower(baseNumerator: "2", baseDenominator: "1", exponentNumerator: "1", exponentDenominator: "2") },
                { try CalcEngine.nthRoot(numerator: "2", denominator: "1", index: 3) },
                { try CalcEngine.squareRoot(numerator: "2", denominator: "1") },
                { try CalcEngine.squareRoot("2") },
                { try CalcEngine.power(base: "2", exponent: "0.5") }
            ]
            var cancelled: Int32 = 0
            for operation in operations {
                do { _ = try operation() }
                catch is CancellationError { cancelled += 1 }
                catch { }
            }
            result.setResult(cancelled)
            finished.signal()
        }
        task.cancel()
        release.finish()
        XCTAssertEqual(finished.wait(timeout: .now() + 3), .success)
        XCTAssertEqual(result.status, 11)
    }
    func testExactCompoundIntegerProgram() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#10,#100,P,#1,+,#10,#100,P,-"), "1")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#21,F,#1,+"), "51090942171709440001")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#12,#3,/"), "4")
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("#5,#2,/")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .nonIntegerResult) }
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("#1,#0,/")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("#1,N,F")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .undefined) }
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("#2,#1000,P,#1000,P")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .outOfRange) }
    }

    func testIntegerRatioOperationsAgainstPythonReferences() throws {
        struct Example: Decodable { let program: String; let expected: String }
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/integer-ratio-ops.json")
        let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: fixture))
        XCTAssertEqual(examples.count, 264)
        for example in examples {
            XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram(example.program), example.expected, example.program)
        }
    }

    func testIntegerValuedRatiosInIntegerOperations() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#6,#3,/,F,+"), "5/2")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#10,#2,/,#4,#2,/,K,+"), "21/2")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#14,N,#2,/,#6,#2,/,M,+"), "5/2")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#6,#3,/,P"), "1/4")
        for program in ["#1,#2,/,#3,#2,/,F,+", "#1,#2,/,#3,#2,/,#1,K,+", "#1,#2,/,#3,#2,/,#1,M,+"] {
            XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .undefined) }
        }
        XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#1,#0,/,F,+")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
    }

    func testFractionPowersAgainstPythonReferences() throws {
        struct Example: Decodable { let program: String; let expected: String }
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/fraction-powers.json")
        let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: fixture))
        XCTAssertEqual(examples.count, 198)
        for example in examples {
            XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram(example.program), example.expected, example.program)
        }
    }

    func testNativeCancellationPollingDuringRealWork() {
        let callback: @convention(c) (UnsafeMutableRawPointer?) -> Int32 = { raw in
            let count = raw!.assumingMemoryBound(to: Int32.self)
            count.pointee += 1
            return count.pointee >= 8 ? 1 : 0
        }
        func run(_ operation: (UnsafeMutablePointer<CChar>, Int, UnsafeMutableRawPointer) -> Int32) {
            var count: Int32 = 0
            var output = [CChar](repeating: 0, count: 24000)
            let status = withUnsafeMutablePointer(to: &count) { pointer in
                output.withUnsafeMutableBufferPointer { buffer in
                    operation(buffer.baseAddress!, buffer.count, UnsafeMutableRawPointer(pointer))
                }
            }
            XCTAssertEqual(status, -9)
            XCTAssertGreaterThanOrEqual(count, 8)
            XCTAssertEqual(output[0], 0)
        }
        run { output, size, state in papercalc_libbf_factorial_cancellable(1000, output, size, callback, state) }
        run { output, size, state in papercalc_libbf_combinatorial_cancellable(1000, 500, 1, output, size, callback, state) }
        run { output, size, state in papercalc_libbf_integer_power_cancellable("2", 1000, output, size, callback, state) }
        run { output, size, state in papercalc_libbf_integer_program_cancellable("#1000,F", output, size, callback, state) }
        run { output, size, state in papercalc_libbf_program_cancellable("#1000,F", 40, output, size, callback, state) }
        run { output, size, state in papercalc_libbf_integer_ratio_cancellable("354224848179261915075", "218922995834555169026", output, size, callback, state) }
    }

    func testSwiftCancellationInterruptsRunningNativeLoop() {
        let gate = NativeCancellationGate()
        let callback: @convention(c) (UnsafeMutableRawPointer?) -> Int32 = { raw in
            let gate = Unmanaged<NativeCancellationGate>.fromOpaque(raw!).takeUnretainedValue()
            gate.tick()
            return CalcEngine.nativeCancellationCheck(nil)
        }
        let task = Task.detached {
            var output = [CChar](repeating: 0, count: 8192)
            let context = Unmanaged.passUnretained(gate).toOpaque()
            let status = output.withUnsafeMutableBufferPointer {
                papercalc_libbf_factorial_cancellable(1000, $0.baseAddress!, $0.count, callback, context)
            }
            gate.setResult(status)
            gate.finished.signal()
        }
        defer { gate.proceed.signal() }
        XCTAssertEqual(gate.started.wait(timeout: .now() + 3), .success)
        var independent = [CChar](repeating: 0, count: 64)
        let status = independent.withUnsafeMutableBufferPointer { papercalc_libbf_factorial(10, $0.baseAddress!, $0.count) }
        XCTAssertEqual(status, 0)
        XCTAssertEqual(String(cString: independent), "3628800")
        task.cancel()
        gate.proceed.signal()
        XCTAssertEqual(gate.finished.wait(timeout: .now() + 3), .success)
        XCTAssertEqual(gate.status, -9)
    }

    func testCancelledSwiftTaskDoesNotEnterNativeCalculation() {
        final class Box: @unchecked Sendable {
            private let lock = NSLock()
            private var cancelled = false
            func mark() { lock.withLock { cancelled = true } }
            var value: Bool { lock.withLock { cancelled } }
        }
        let (gate, release) = AsyncStream<Void>.makeStream()
        let finished = DispatchSemaphore(value: 0)
        let box = Box()
        let task = Task.detached {
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            do { _ = try CalcEngine.exactIntegerProgram("#1") }
            catch is CancellationError { box.mark() }
            catch { }
            finished.signal()
        }
        task.cancel()
        release.finish()
        XCTAssertEqual(finished.wait(timeout: .now() + 3), .success)
        XCTAssertTrue(box.value)
    }

    func testCancelledSwiftTaskDoesNotReturnIntegerPower() {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let finished = DispatchSemaphore(value: 0)
        let result = NativeCancellationGate()
        let task = Task.detached {
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            do { _ = try CalcEngine.integerPower(base: "2", exponent: 1000) }
            catch is CancellationError { result.setResult(-9) }
            catch { }
            finished.signal()
        }
        task.cancel()
        release.finish()
        XCTAssertEqual(finished.wait(timeout: .now() + 3), .success)
        XCTAssertEqual(result.status, -9)
    }

    func testExactRatioIntegerPowers() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#21,F,#1,+,#2,/,#2,P"), "2610284371992958109371273669457018880001/4")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#2,#3,/,#3,N,P"), "27/8")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#2,N,#3,/,#3,P"), "-8/27")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#2,#1,N,P"), "1/2")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#0,#0,P"), "1")
        XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram("#0,#1,N,P")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
        XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#1001,P")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .outOfRange) }
        for program in ["#1,#0,/,#0,P", "#1,#2,/,#1,#0,/,P"] {
            XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
        }
    }

    func testDecimalMixturesAgainstPythonReferences() throws {
        struct Example: Decodable { let program: String; let expected: String }
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/decimal-mixtures.json")
        let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: fixture))
        XCTAssertEqual(examples.count, 200)
        for example in examples {
            XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram(example.program), example.expected, example.program)
        }
    }

    func testCompoundExactRatiosAgainstPythonReferences() throws {
        struct Example: Decodable { let program: String; let expected: String }
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/compound-fractions.json")
        let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: fixture))
        XCTAssertEqual(examples.count, 1200)
        for example in examples {
            XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram(example.program), example.expected, example.program)
        }
    }

    func testCompoundExactRatios() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#21,F,#1,+,#2,/,#1,#3,/,+"), "153272826515128320005/6")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#21,F,#1,+,#2,/,#3,#4,/,-"), "102181884343418879999/4")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#3,#4,/,*"), "3/8")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#3,#4,/,/"), "2/3")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,N,A"), "1/2")
        for program in ["#1,#2,/,#0,/", "#1,#2,/,#0,#0,/,+", "#1,#2,/,#1,#0,/,/"] {
            XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
        }
        XCTAssertThrowsError(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,F"))
    }

    func testLargeRatioDecimal() throws {
        XCTAssertTrue(try CalcEngine.integerRatioDecimal(numerator: "51090942171709440001", denominator: "2", precision: 40).hasPrefix("25545471085854720000.5"))
        let third = try CalcEngine.integerRatioDecimal(numerator: "1", denominator: "3", precision: 40)
        XCTAssertTrue(third.hasPrefix("0.333333333333333333333333333333333333333"))
        XCTAssertThrowsError(try CalcEngine.integerRatioDecimal(numerator: "1", denominator: "0")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
    }

    func testExactRatioOfCompoundIntegers() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#21,F,#1,+,#2,/"), "51090942171709440001/2")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#21,F,#6,/"), "8515157028618240000")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#21,F,#1,+,N,#2,N,/"), "51090942171709440001/2")
        XCTAssertEqual(try CalcEngine.exactIntegerOrRatioProgram("#1,#2,/,#3,+"), "7/2")
    }

    func testCompoundIntegerAbsoluteValue() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#21,F,N,A,#1,+"), "51090942171709440001")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#0,N,A"), "0")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#5,N,A,N,A"), "5")
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("A"))
    }

    func testCompoundIntegerModulo() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#21,F,#7,M"), "0")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#21,F,N,#7,M"), "0")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#21,F,#1,+,N,#7,M"), "6")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#21,F,#1,+,N,#7,N,M"), "6")
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("#1,#0,M")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
    }

    func testExactIntegerBitLimit() throws {
        let boundary = "#2,#1000,P,#65,P,#2,#535,P,*"
        let value = try CalcEngine.exactIntegerProgram(boundary)
        XCTAssertEqual(value.count, 19729)
        XCTAssertEqual(try CalcEngine.exactIntegerProgram(boundary + ",#1,*"), value)
        XCTAssertEqual(try CalcEngine.exactIntegerProgram(boundary + ",#1,P"), value)
        XCTAssertEqual(try CalcEngine.exactIntegerProgram(boundary + ",#0,*"), "0")
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram(boundary + ",#2,*")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .outOfRange) }
    }

    func testCompoundIntegerCombinatorics() throws {
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#100,#50,K,#1,+"), "100891344545564193334812497257")
        XCTAssertEqual(try CalcEngine.exactIntegerProgram("#100,#2,Q,#1,+"), "9901")
        for program in ["#2,#3,K", "#1,N,#0,Q", "#1,#1,N,K"] {
            XCTAssertThrowsError(try CalcEngine.exactIntegerProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .undefined) }
        }
        XCTAssertThrowsError(try CalcEngine.exactIntegerProgram("#1001,#1,K")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .outOfRange) }
    }

    func testApproximationMarkerPreservesValue() throws {
        XCTAssertTrue(try CalcEngine.approximateProgram("#1.234567890123456789,~,#1,+").hasPrefix("2.234567890123456789"))
        XCTAssertTrue(try CalcEngine.approximateProgram("#1.234,N,#10,#5,N,P,*,~,#1,+").hasPrefix("0.99998766"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("~"))
    }

    func testCompoundPostfixOperationsAndErrors() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,S,#5,F,+"), "121.4142135623730950488016887242096980786")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,S,#50,#100,/,*"), "0.7071067811865475244008443621048490392848")
        for program in ["#1,N,F", "#1.5,F"] {
            XCTAssertThrowsError(try CalcEngine.approximateProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .undefined) }
        }
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#1001,F")) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .outOfRange) }
    }

    func testCompoundNthRootsAndDomains() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#3,#2,R,#1,+"), "2.259921049894873164767210607278228350570")
        XCTAssertEqual(try CalcEngine.approximateProgram("#3,#2,N,R,#1,+"), "-0.2599210498948731647672106072782283505703")
        for program in ["#2,#2,N,R", "#0,#2,R", "#1.5,#2,R", "#3,N,#2,R"] {
            XCTAssertThrowsError(try CalcEngine.approximateProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .undefined) }
        }
    }

    func testCompositeConstants() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,p,*"), "6.283185307179586476925286766559005768394")
        XCTAssertEqual(try CalcEngine.approximateProgram("p"), "3.141592653589793238462643383279502884197")
        XCTAssertEqual(try CalcEngine.approximateProgram("E"), "2.718281828459045235360287471352662497757")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,p,*,E,+"), "9.001467135638631712285574237911668266152")
        XCTAssertEqual(try CalcEngine.approximateProgram("p,#2,/,s"), "1.000000000000000000000000000000000000000")
    }

    func testCompoundErrorsPreserveCategory() throws {
        for program in ["#2,S,#0,/", "#0,#1,N,P"] {
            XCTAssertThrowsError(try CalcEngine.approximateProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .divisionByZero) }
        }
        for program in ["#1,N,S", "#0,L", "#1,#8,B", "#2,I", "#90,w", "#1,g"] {
            XCTAssertThrowsError(try CalcEngine.approximateProgram(program)) { XCTAssertEqual($0 as? CalcEngine.CalculationError, .undefined) }
        }
    }

    func testCompoundHyperbolicAndDomains() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#100,T,#1,-"), "-2.767793053473475061297362913958169370806e-87")
        XCTAssertEqual(try CalcEngine.approximateProgram("#1,h,#1,+"), "1.881373587019543025232609324979792309028")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,f,#1,+"), "2.316957896924816708625046347307968444027")
        XCTAssertEqual(try CalcEngine.approximateProgram("#.5,g,#1,+"), "1.549306144334054845697622618461262852324")
        XCTAssertEqual(try CalcEngine.approximateProgram("#1000,T"), "1.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#0,f"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#1,g"))
    }

    func testCompiledMixedLargeIntegerAndInverseTrigWithRealEngine() throws {
        let integer = FormulaNode.number("9223372036854775808")
        let atan = FormulaNode.function("atan", [.number("1")], close: .real)
        let snapshot = EditorSnapshot(expression: [integer, .operatorSymbol("+"), atan, .operatorSymbol("-"), integer], cursor: Cursor())
        XCTAssertThrowsError(try ExactIntegerProgram.compile(snapshot))
        let degreeProgram = try ApproximateProgram.compile(snapshot, degrees: true)
        let radianProgram = try ApproximateProgram.compile(snapshot, degrees: false)
        XCTAssertEqual(try CalcEngine.approximateProgram(degreeProgram), "45.00000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram(radianProgram), "0.7853981633974483096156608458198757210493")
    }

    func testCompoundInverseTrigonometryAndDomains() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,S,#2,/,j,#1,+"), "1.785398163397448309615660845819875721049")
        XCTAssertEqual(try CalcEngine.approximateProgram("#.5,I,#1,+"), "31.00000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#1,I"), "90.00000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#1,N,J"), "180.0000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#1,K"), "45.00000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#1,k,#1,+"), "1.785398163397448309615660845819875721049")
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#2,I"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#2,N,j"))
    }

    func testCompoundTrigonometryAndDegreePoles() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#30,u,#1,+"), "1.500000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#180,u"), "0.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#90,v"), "0.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#90,w"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#270,N,w"))
        XCTAssertEqual(try CalcEngine.approximateProgram("#1,s,#1,+"), "1.841470984807896506652502321630298999623")
    }

    func testCompoundLogarithms() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,S,L,#1,+"), "1.346573590279972654708616060729088284038")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,L,#1,+"), "1.693147180559945309417232121458176568076")
        XCTAssertEqual(try CalcEngine.approximateProgram("#10,D,#1,+"), "2.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,#8,B,#1,+"), "4.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#1,#8,B"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#0,L"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#2,N,D"))
    }

    func testCompoundPowers() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,#2,S,P,#1,+"), "3.665144142690225188650297249873139848274")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,#.5,P,#1,+"), "2.414213562373095048801688724209698078570")
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,N,#3,P,#1,+"), "-7.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#2,N,#.5,P"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#0,#1,N,P"))
    }

    func testCompoundSquareRootProgram() throws {
        XCTAssertEqual(try CalcEngine.approximateProgram("#2,S,#1,+"), "2.414213562373095048801688724209698078570")
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#2,S,#0,/"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#1,N,S"))
        XCTAssertThrowsError(try CalcEngine.approximateProgram("#1,unknown"))
    }

    func testLargeIntegerPowers() throws {
        XCTAssertEqual(try CalcEngine.integerPower(base: "10", exponent: 20), "100000000000000000000")
        XCTAssertEqual(try CalcEngine.integerPower(base: "-2", exponent: 65), "-36893488147419103232")
        XCTAssertEqual(try CalcEngine.integerPower(base: "2", exponent: 1000), "10715086071862673209484250490600018105614048117055336074437503883703510511249361224931983788156958581275946729175531468251871452856923140435984577574698574803934567774824230985421074605062371141877954182153046474983581941267398767559165543946077062914571196477686542167660429831652624386837205668069376")
        XCTAssertThrowsError(try CalcEngine.integerPower(base: "2", exponent: 1001))
        XCTAssertThrowsError(try CalcEngine.integerPower(base: "2", exponent: -1))
    }

    func testRationalPowerReferencesAndDomains() throws {
        XCTAssertEqual(try CalcEngine.rationalPower(baseNumerator: "2", baseDenominator: "1", exponentNumerator: "1", exponentDenominator: "2"), "1.414213562373095048801688724209698078570")
        XCTAssertEqual(try CalcEngine.rationalPower(baseNumerator: "-2", baseDenominator: "1", exponentNumerator: "2", exponentDenominator: "6"), "-1.259921049894873164767210607278228350570")
        XCTAssertThrowsError(try CalcEngine.rationalPower(baseNumerator: "-2", baseDenominator: "1", exponentNumerator: "1", exponentDenominator: "2"))
        XCTAssertThrowsError(try CalcEngine.rationalPower(baseNumerator: "0", baseDenominator: "1", exponentNumerator: "-1", exponentDenominator: "2"))
    }

    func testNthRootReferencesAndDomain() throws {
        XCTAssertEqual(try CalcEngine.nthRoot(numerator: "2", denominator: "1", index: 3), "1.259921049894873164767210607278228350570")
        XCTAssertEqual(try CalcEngine.nthRoot(numerator: "-2", denominator: "1", index: 3), "-1.259921049894873164767210607278228350570")
        XCTAssertEqual(try CalcEngine.nthRoot(numerator: "2", denominator: "3", index: 3), "0.8735804647362988690472204268139987567465")
        XCTAssertThrowsError(try CalcEngine.nthRoot(numerator: "-2", denominator: "1", index: 2))
        XCTAssertThrowsError(try CalcEngine.nthRoot(numerator: "2", denominator: "0", index: 3))
        XCTAssertThrowsError(try CalcEngine.nthRoot(numerator: "2", denominator: "1", index: 0))
    }

    func testLargeCombinatorialResults() throws {
        XCTAssertEqual(try CalcEngine.combinatorial(n: 100, r: 50, combination: true), "100891344545564193334812497256")
        XCTAssertEqual(try CalcEngine.combinatorial(n: 100, r: 50, combination: false), "3068518756254966037202730459529469739228459721684688959447786986982158958772355072000000000000")
        XCTAssertThrowsError(try CalcEngine.combinatorial(n: 2, r: 3, combination: true))
        XCTAssertThrowsError(try CalcEngine.combinatorial(n: 1001, r: 1, combination: false))
    }

    func testExponentialFunctions() throws {
        XCTAssertEqual(try CalcEngine.exponential(base10: false, numerator: "1", denominator: "1"),
                       "2.718281828459045235360287471352662497757")
        XCTAssertEqual(try CalcEngine.exponential(base10: true, numerator: "1", denominator: "2"),
                       "3.162277660168379331998893544432718533720")
        XCTAssertThrowsError(try CalcEngine.exponential(base10: false, numerator: "1", denominator: "0"))
    }

    func testPowerMatchesFortyDigitSquareRootOfTwoReference() throws {
        let result = try CalcEngine.power(base: "2", exponent: "0.5", precision: 40)
        XCTAssertEqual(result, "1.414213562373095048801688724209698078570")
    }

    func testInverseHyperbolicFunctionsAndDomains() throws {
        XCTAssertEqual(try CalcEngine.hyperbolic(.asinh, numerator: "1", denominator: "1"),
                       "0.8813735870195430252326093249797923090282")
        XCTAssertEqual(try CalcEngine.hyperbolic(.acosh, numerator: "2", denominator: "1"),
                       "1.316957896924816708625046347307968444027")
        XCTAssertEqual(try CalcEngine.hyperbolic(.atanh, numerator: "1", denominator: "2"),
                       "0.5493061443340548456976226184612628523237")
        XCTAssertThrowsError(try CalcEngine.hyperbolic(.acosh, numerator: "0", denominator: "1"))
        XCTAssertThrowsError(try CalcEngine.hyperbolic(.atanh, numerator: "1", denominator: "1"))
        XCTAssertThrowsError(try CalcEngine.hyperbolic(.atanh, numerator: "-1", denominator: "1"))
    }

    func testHyperbolicFunctions() throws {
        XCTAssertEqual(try CalcEngine.hyperbolic(.sinh, numerator: "1", denominator: "1"),
                       "1.175201193643801456882381850595600815156")
        XCTAssertEqual(try CalcEngine.hyperbolic(.cosh, numerator: "1", denominator: "1"),
                       "1.543080634815243778477905620757061682602")
        XCTAssertEqual(try CalcEngine.hyperbolic(.tanh, numerator: "1", denominator: "1"),
                       "0.7615941559557648881194582826047935904128")
        XCTAssertEqual(try CalcEngine.hyperbolic(.tanh, numerator: "1000000", denominator: "1"),
                       "1.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.hyperbolic(.sinh, numerator: "1", denominator: "0"))
    }

    func testInverseTrigonometryAndDomain() throws {
        XCTAssertEqual(try CalcEngine.trigonometric(.asin, numerator: "1", denominator: "1", degrees: true),
                       "90.00000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.trigonometric(.acos, numerator: "0", denominator: "1", degrees: true),
                       "90.00000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.trigonometric(.atan, numerator: "1", denominator: "1", degrees: false),
                       "0.7853981633974483096156608458198757210493")
        XCTAssertThrowsError(try CalcEngine.trigonometric(.asin, numerator: "2", denominator: "1", degrees: true))
        XCTAssertThrowsError(try CalcEngine.trigonometric(.acos, numerator: "-2", denominator: "1", degrees: false))
    }

    func testTangentAndDegreePoles() throws {
        XCTAssertEqual(try CalcEngine.trigonometric(.tan, numerator: "1", denominator: "1", degrees: false),
                       "1.557407724654902230506974807458360173087")
        XCTAssertEqual(try CalcEngine.trigonometric(.tan, numerator: "45", denominator: "1", degrees: true),
                       "1.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.trigonometric(.tan, numerator: "180", denominator: "1", degrees: true), "0")
        for angle in ["90", "-90", "270", "-270"] {
            XCTAssertThrowsError(try CalcEngine.trigonometric(.tan, numerator: angle, denominator: "1", degrees: true))
        }
    }

    func testSineAndCosineInDegreesAndRadians() throws {
        XCTAssertEqual(try CalcEngine.trigonometric(.sin, numerator: "1", denominator: "1", degrees: false),
                       "0.8414709848078965066525023216302989996226")
        XCTAssertEqual(try CalcEngine.trigonometric(.cos, numerator: "1", denominator: "1", degrees: false),
                       "0.5403023058681397174009366074429766037323")
        XCTAssertEqual(try CalcEngine.trigonometric(.sin, numerator: "90", denominator: "1", degrees: true),
                       "1.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.trigonometric(.cos, numerator: "90", denominator: "1", degrees: true),
                       "0")
        XCTAssertEqual(try CalcEngine.trigonometric(.sin, numerator: "-90", denominator: "1", degrees: true),
                       "-1.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.trigonometric(.cos, numerator: "360", denominator: "1", degrees: true),
                       "1.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.trigonometric(.sin, numerator: "1", denominator: "0", degrees: false))
        XCTAssertThrowsError(try CalcEngine.trigonometric(.sin, numerator: "0.5", denominator: "1", degrees: false))
        XCTAssertThrowsError(try CalcEngine.trigonometric(.sin, numerator: "1", denominator: "-1", degrees: false))
    }

    func testArbitraryBaseLogarithm() throws {
        XCTAssertEqual(try CalcEngine.logarithm(numerator: "8", denominator: "1",
                                                 baseNumerator: "2", baseDenominator: "1"),
                       "3.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.logarithm(numerator: "8", denominator: "1",
                                                 baseNumerator: "1", baseDenominator: "2"),
                       "-3.000000000000000000000000000000000000000")
        for base in ["0", "1", "-2"] {
            XCTAssertThrowsError(try CalcEngine.logarithm(numerator: "8", denominator: "1",
                                                           baseNumerator: base, baseDenominator: "1"))
        }
    }

    func testNaturalAndCommonLogarithms() throws {
        XCTAssertEqual(try CalcEngine.logarithm(numerator: "2", denominator: "1", base10: false),
                       "0.6931471805599453094172321214581765680755")
        XCTAssertEqual(try CalcEngine.logarithm(numerator: "10", denominator: "1", base10: true),
                       "1.000000000000000000000000000000000000000")
        XCTAssertEqual(try CalcEngine.logarithm(numerator: "1", denominator: "2", base10: false),
                       "-0.6931471805599453094172321214581765680755")
        XCTAssertThrowsError(try CalcEngine.logarithm(numerator: "-1", denominator: "1", base10: false))
        XCTAssertThrowsError(try CalcEngine.logarithm(numerator: "invalid", denominator: "1", base10: false))
        XCTAssertThrowsError(try CalcEngine.logarithm(numerator: "0", denominator: "1", base10: false))
        XCTAssertThrowsError(try CalcEngine.logarithm(numerator: "1", denominator: "0", base10: false))
    }

    func testLargeFactorialReturnsExactInteger() throws {
        XCTAssertEqual(try CalcEngine.factorial(0), "1")
        XCTAssertEqual(try CalcEngine.factorial(21), "51090942171709440000")
        XCTAssertEqual(try CalcEngine.factorial(25), "15511210043330985984000000")
        XCTAssertThrowsError(try CalcEngine.factorial(-1))
        XCTAssertThrowsError(try CalcEngine.factorial(1001))
    }

    func testSquareRootOfFraction() throws {
        let value = try CalcEngine.squareRoot(numerator: "2", denominator: "3")
        XCTAssertEqual(value, "0.8164965809277260327324280249019637973220")
        XCTAssertThrowsError(try CalcEngine.squareRoot(numerator: "2", denominator: "0"))
    }

    func testSquareRootMatchesFortyDigitReference() throws {
        XCTAssertEqual(try CalcEngine.squareRoot("2"), "1.414213562373095048801688724209698078570")
        XCTAssertEqual(try CalcEngine.squareRoot("4"), "2.000000000000000000000000000000000000000")
        XCTAssertThrowsError(try CalcEngine.squareRoot("-4"))
        XCTAssertThrowsError(try CalcEngine.squareRoot("invalid"))
        XCTAssertThrowsError(try CalcEngine.squareRoot("2", precision: 0))
    }

    func testZeroPrecisionIsRejected() {
        XCTAssertThrowsError(try CalcEngine.power(base: "2", exponent: "0.5", precision: 0))
    }

    func testInvalidDecimalIsRejected() {
        XCTAssertThrowsError(try CalcEngine.power(base: "two", exponent: "0.5", precision: 40))
    }
}
