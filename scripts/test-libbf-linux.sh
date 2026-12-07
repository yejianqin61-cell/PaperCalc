#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
build_dir="$(mktemp -d)"
trap 'rm -rf "$build_dir"' EXIT

archive="${PAPERCALC_LIBBF_ARCHIVE:-$build_dir/libbf.tar.gz}"
if [[ -z "${PAPERCALC_LIBBF_ARCHIVE:-}" ]]; then
  curl --fail --location --silent --show-error \
    https://bellard.org/libbf/libbf-2025-06-03.tar.gz --output "$archive"
fi
printf '%s  %s\n' \
  4b23394d67a4a3c3266a38b66831094523fffb5d01974a5c05a0327b36b0a340 "$archive" | sha256sum -c -
mkdir "$build_dir/source" "$build_dir/module"
tar -xzf "$archive" -C "$build_dir/source" --strip-components=1
cp "$repo_root/Sources/LibBFBridge/include/LibBFBridge.h" "$build_dir/module/"
cat > "$build_dir/module/module.modulemap" <<'MODULE'
module LibBFBridge {
    header "LibBFBridge.h"
    link "bfbridge"
    export *
}
MODULE

cc -shared -fPIC -O2 -I "$build_dir/source" -I "$build_dir/module" \
  "$repo_root/Sources/LibBFBridge/LibBFBridge.c" \
  "$build_dir/source/libbf.c" "$build_dir/source/cutils.c" \
  -lm -o "$build_dir/libbfbridge.so"

swiftc -emit-library -emit-module -module-name MathEditorCore \
  "$repo_root"/Sources/MathEditorCore/*.swift \
  -emit-module-path "$build_dir/MathEditorCore.swiftmodule" \
  -o "$build_dir/libMathEditorCore.so"

swiftc -emit-library -emit-module -enable-testing -module-name MathSolverCore \
  -I "$build_dir/module" -L "$build_dir" \
  -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/Sources/MathSolverCore/CalcEngine.swift" \
  -emit-module-path "$build_dir/MathSolverCore.swiftmodule" \
  -o "$build_dir/libMathSolverCore.so"

cat > "$build_dir/main.swift" <<'RUNNER'
import XCTest

XCTMain([
    testCase([
        ("testIntegerRatioOperationsAgainstPythonReferences", CalcEngineTests.testIntegerRatioOperationsAgainstPythonReferences),
        ("testIntegerValuedRatiosInIntegerOperations", CalcEngineTests.testIntegerValuedRatiosInIntegerOperations),
        ("testFractionPowersAgainstPythonReferences", CalcEngineTests.testFractionPowersAgainstPythonReferences),
        ("testNativeCancellationPollingDuringRealWork", CalcEngineTests.testNativeCancellationPollingDuringRealWork),
        ("testCancelledTaskDoesNotStartStandaloneNativeCalculations", CalcEngineTests.testCancelledTaskDoesNotStartStandaloneNativeCalculations),
        ("testCancellationDuringSynchronousNativeCallDiscardsResult", CalcEngineTests.testCancellationDuringSynchronousNativeCallDiscardsResult),
        ("testCancelledSwiftTaskDoesNotReturnIntegerPower", CalcEngineTests.testCancelledSwiftTaskDoesNotReturnIntegerPower),
        ("testSwiftCancellationInterruptsRunningNativeLoop", CalcEngineTests.testSwiftCancellationInterruptsRunningNativeLoop),
        ("testCancelledSwiftTaskDoesNotEnterNativeCalculation", CalcEngineTests.testCancelledSwiftTaskDoesNotEnterNativeCalculation),
        ("testExactRatioIntegerPowers", CalcEngineTests.testExactRatioIntegerPowers),
        ("testDecimalMixturesAgainstPythonReferences", CalcEngineTests.testDecimalMixturesAgainstPythonReferences),
        ("testCompoundExactRatiosAgainstPythonReferences", CalcEngineTests.testCompoundExactRatiosAgainstPythonReferences),
        ("testCompoundExactRatios", CalcEngineTests.testCompoundExactRatios),
        ("testLargeRatioDecimal", CalcEngineTests.testLargeRatioDecimal),
        ("testExactRatioOfCompoundIntegers", CalcEngineTests.testExactRatioOfCompoundIntegers),
        ("testCompoundIntegerAbsoluteValue", CalcEngineTests.testCompoundIntegerAbsoluteValue),
        ("testCompoundIntegerModulo", CalcEngineTests.testCompoundIntegerModulo),
        ("testExactIntegerBitLimit", CalcEngineTests.testExactIntegerBitLimit),
        ("testCompoundIntegerCombinatorics", CalcEngineTests.testCompoundIntegerCombinatorics),
        ("testExactCompoundIntegerProgram", CalcEngineTests.testExactCompoundIntegerProgram),
        ("testApproximationMarkerPreservesValue", CalcEngineTests.testApproximationMarkerPreservesValue),
        ("testCompoundPostfixOperationsAndErrors", CalcEngineTests.testCompoundPostfixOperationsAndErrors),
        ("testCompoundNthRootsAndDomains", CalcEngineTests.testCompoundNthRootsAndDomains),
        ("testCompositeConstants", CalcEngineTests.testCompositeConstants),
        ("testCompoundErrorsPreserveCategory", CalcEngineTests.testCompoundErrorsPreserveCategory),
        ("testCompoundHyperbolicAndDomains", CalcEngineTests.testCompoundHyperbolicAndDomains),
        ("testCompiledMixedLargeIntegerAndInverseTrigWithRealEngine", CalcEngineTests.testCompiledMixedLargeIntegerAndInverseTrigWithRealEngine),
        ("testCompoundInverseTrigonometryAndDomains", CalcEngineTests.testCompoundInverseTrigonometryAndDomains),
        ("testCompoundTrigonometryAndDegreePoles", CalcEngineTests.testCompoundTrigonometryAndDegreePoles),
        ("testCompoundLogarithms", CalcEngineTests.testCompoundLogarithms),
        ("testCompoundPowers", CalcEngineTests.testCompoundPowers),
        ("testCompoundSquareRootProgram", CalcEngineTests.testCompoundSquareRootProgram),
        ("testLargeIntegerPowers", CalcEngineTests.testLargeIntegerPowers),
        ("testRationalPowerReferencesAndDomains", CalcEngineTests.testRationalPowerReferencesAndDomains),
        ("testNthRootReferencesAndDomain", CalcEngineTests.testNthRootReferencesAndDomain),
        ("testLargeCombinatorialResults", CalcEngineTests.testLargeCombinatorialResults),
        ("testExponentialFunctions", CalcEngineTests.testExponentialFunctions),
        ("testPowerMatchesFortyDigitSquareRootOfTwoReference", CalcEngineTests.testPowerMatchesFortyDigitSquareRootOfTwoReference),
        ("testInverseHyperbolicFunctionsAndDomains", CalcEngineTests.testInverseHyperbolicFunctionsAndDomains),
        ("testHyperbolicFunctions", CalcEngineTests.testHyperbolicFunctions),
        ("testInverseTrigonometryAndDomain", CalcEngineTests.testInverseTrigonometryAndDomain),
        ("testTangentAndDegreePoles", CalcEngineTests.testTangentAndDegreePoles),
        ("testSineAndCosineInDegreesAndRadians", CalcEngineTests.testSineAndCosineInDegreesAndRadians),
        ("testArbitraryBaseLogarithm", CalcEngineTests.testArbitraryBaseLogarithm),
        ("testNaturalAndCommonLogarithms", CalcEngineTests.testNaturalAndCommonLogarithms),
        ("testLargeFactorialReturnsExactInteger", CalcEngineTests.testLargeFactorialReturnsExactInteger),
        ("testSquareRootOfFraction", CalcEngineTests.testSquareRootOfFraction),
        ("testSquareRootMatchesFortyDigitReference", CalcEngineTests.testSquareRootMatchesFortyDigitReference),
        ("testZeroPrecisionIsRejected", CalcEngineTests.testZeroPrecisionIsRejected),
        ("testInvalidDecimalIsRejected", CalcEngineTests.testInvalidDecimalIsRejected),
    ])
])
RUNNER
swiftc -I "$build_dir" -I "$build_dir/module" -L "$build_dir" \
  -lMathSolverCore -lMathEditorCore -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/Tests/MathSolverCoreTests/CalcEngineTests.swift" \
  "$build_dir/main.swift" -o "$build_dir/libbf-tests"
"$build_dir/libbf-tests"

mapfile -t ui_sources < <(find "$repo_root/Sources/PaperCalcUI" -name '*.swift' -type f | sort)
swiftc -emit-library -emit-module -module-name PaperCalcUI \
  -I "$build_dir" -L "$build_dir" -lMathEditorCore \
  -Xlinker -rpath -Xlinker "$build_dir" \
  "${ui_sources[@]}" \
  -emit-module-path "$build_dir/PaperCalcUI.swiftmodule" \
  -o "$build_dir/libPaperCalcUI.so"
swiftc -parse-as-library -I "$build_dir" -I "$build_dir/module" -L "$build_dir" \
  -lPaperCalcUI -lMathEditorCore -lMathSolverCore \
  -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/tests-spec/integration/RealEngineModelIntegration.swift" \
  -o "$build_dir/real-engine-model-integration"
"$build_dir/real-engine-model-integration" write "$build_dir/history.json"
"$build_dir/real-engine-model-integration" read "$build_dir/history.json"
