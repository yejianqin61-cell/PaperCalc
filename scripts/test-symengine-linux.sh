#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
: "${SYMENGINE_SOURCE_DIR:?Set SYMENGINE_SOURCE_DIR to the fixed-version SymEngine source}"
: "${SYMENGINE_BUILD_DIR:?Set SYMENGINE_BUILD_DIR to its Linux CMake build}"
build_dir="$(mktemp -d)"
trap 'rm -rf "$build_dir"' EXIT
mkdir "$build_dir/module"
cp "$repo_root/Sources/SymEngineBridge/include/SymEngineBridge.h" "$build_dir/module/"
cat > "$build_dir/module/module.modulemap" <<'MODULE'
module SymEngineBridge {
    header "SymEngineBridge.h"
    link "PaperCalcSymEngine"
    export *
}
MODULE
g++ -std=c++17 -Wall -Wextra -Werror -fPIC -shared -I "$build_dir/module" \
  -I "$SYMENGINE_SOURCE_DIR" -I "$SYMENGINE_BUILD_DIR" \
  "$repo_root/Sources/SymEngineBridge/SymEngineBridge.cpp" \
  -L "$SYMENGINE_BUILD_DIR/symengine" -Wl,-rpath,"$SYMENGINE_BUILD_DIR/symengine" -lsymengine \
  -o "$build_dir/libPaperCalcSymEngine.so"
swiftc -emit-library -emit-module -module-name MathEditorCore \
  "$repo_root"/Sources/MathEditorCore/*.swift \
  -emit-module-path "$build_dir/MathEditorCore.swiftmodule" -o "$build_dir/libMathEditorCore.so"
swiftc -emit-library -emit-module -enable-testing -module-name MathSolverCore \
  -I "$build_dir/module" -L "$build_dir" -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/Sources/MathSolverCore/SymEngineDifferentiator.swift" \
  "$repo_root/Sources/MathSolverCore/SymEngineExpander.swift" \
  "$repo_root/Sources/MathSolverCore/SymEnginePolynomialSolver.swift" \
  -emit-module-path "$build_dir/MathSolverCore.swiftmodule" -o "$build_dir/libMathSolverCore.so"
cat > "$build_dir/main.swift" <<'RUNNER'
import XCTest
XCTMain([testCase([
    ("testExpansionPrecancelledTaskReturnsCancellation", SymEngineDifferentiatorTests.testExpansionPrecancelledTaskReturnsCancellation),
    ("testExpansionThroughRealKernel", SymEngineDifferentiatorTests.testExpansionThroughRealKernel),
    ("testBasicAndHigherOrderDerivatives", SymEngineDifferentiatorTests.testBasicAndHigherOrderDerivatives),
    ("testPrecancelledTaskReturnsCancellation", SymEngineDifferentiatorTests.testPrecancelledTaskReturnsCancellation),
    ("testConcurrentDifferentiationAndPolynomialSolving", SymEngineDifferentiatorTests.testConcurrentDifferentiationAndPolynomialSolving),
    ("testInvalidInputsAndParseErrors", SymEngineDifferentiatorTests.testInvalidInputsAndParseErrors),
    ("testBridgeRejectsSmallOutputWithoutPartialResult", SymEngineDifferentiatorTests.testBridgeRejectsSmallOutputWithoutPartialResult),
]), testCase([
    ("testBridgeRejectsInvalidInputsAndClearsOutput", SymEnginePolynomialSolverTests.testBridgeRejectsInvalidInputsAndClearsOutput),
    ("testVerifiedIntegerRootCubicFallback", SymEnginePolynomialSolverTests.testVerifiedIntegerRootCubicFallback),
    ("testVerifiedRationalRootCubicFallback", SymEnginePolynomialSolverTests.testVerifiedRationalRootCubicFallback),
    ("testFactorsIntoTwoRealRoots", SymEnginePolynomialSolverTests.testFactorsIntoTwoRealRoots),
    ("testRepeatedRootIsReportedOnce", SymEnginePolynomialSolverTests.testRepeatedRootIsReportedOnce),
    ("testNonRealRootsAreOmittedInRealMode", SymEnginePolynomialSolverTests.testNonRealRootsAreOmittedInRealMode),
    ("testLinearEquationRequestsMatchRealKernel", SymEnginePolynomialSolverTests.testLinearEquationRequestsMatchRealKernel),
    ("testLinearEquationsWithoutConstantMatchRealKernel", SymEnginePolynomialSolverTests.testLinearEquationsWithoutConstantMatchRealKernel),
    ("testTwoDigitLinearEquationsMatchRealKernel", SymEnginePolynomialSolverTests.testTwoDigitLinearEquationsMatchRealKernel),
    ("testFractionLinearReferencesMatchRealKernel", SymEnginePolynomialSolverTests.testFractionLinearReferencesMatchRealKernel),
    ("testScaledLinearReferencesMatchRealKernel", SymEnginePolynomialSolverTests.testScaledLinearReferencesMatchRealKernel),
    ("testQuadraticReferencesMatchRealKernel", SymEnginePolynomialSolverTests.testQuadraticReferencesMatchRealKernel),
    ("testAllBoundedIntegerRadicalsMatchRealKernel", SymEnginePolynomialSolverTests.testAllBoundedIntegerRadicalsMatchRealKernel),
    ("testBoundedRationalRadicalsMatchRealKernel", SymEnginePolynomialSolverTests.testBoundedRationalRadicalsMatchRealKernel),
    ("testQuadraticRequestsMatchRealKernel", SymEnginePolynomialSolverTests.testQuadraticRequestsMatchRealKernel),
    ("testFourDigitLinearEquationsMatchRealKernel", SymEnginePolynomialSolverTests.testFourDigitLinearEquationsMatchRealKernel),
    ("testTwoSidedEquationsMatchRealKernel", SymEnginePolynomialSolverTests.testTwoSidedEquationsMatchRealKernel),
    ("testRightConstantFirstMatchesRealKernel", SymEnginePolynomialSolverTests.testRightConstantFirstMatchesRealKernel),
    ("testLeftConstantFirstMatchesRealKernel", SymEnginePolynomialSolverTests.testLeftConstantFirstMatchesRealKernel),
    ("testScalarLeftEquationsMatchRealKernel", SymEnginePolynomialSolverTests.testScalarLeftEquationsMatchRealKernel),
    ("testHundredthsIndependentReferencesMatchRealKernel", SymEnginePolynomialSolverTests.testHundredthsIndependentReferencesMatchRealKernel),
    ("testTwoDigitDecimalsMatchRealKernel", SymEnginePolynomialSolverTests.testTwoDigitDecimalsMatchRealKernel),
    ("testHundredthsEquationsMatchRealKernel", SymEnginePolynomialSolverTests.testHundredthsEquationsMatchRealKernel),
    ("testTenthsEquationsMatchRealKernel", SymEnginePolynomialSolverTests.testTenthsEquationsMatchRealKernel),
]), testCase([
    ("testPolynomialAntiderivativeDifferentiatesToInput", SymbolicDerivativeIntegrationTests.testPolynomialAntiderivativeDifferentiatesToInput),
    ("testCancelledConstantDivisorMatchesRealKernel", SymbolicDerivativeIntegrationTests.testCancelledConstantDivisorMatchesRealKernel),
    ("testQuadraticFactorizationExpandsToInput", SymbolicDerivativeIntegrationTests.testQuadraticFactorizationExpandsToInput),
    ("testHigherDegreeFactorizationExpandsToInput", SymbolicDerivativeIntegrationTests.testHigherDegreeFactorizationExpandsToInput),
    ("testThreeHundredQuadraticFactorizationsAgainstRealKernel", SymbolicDerivativeIntegrationTests.testThreeHundredQuadraticFactorizationsAgainstRealKernel),
    ("testThreeHundredLinearAntiderivativesAgainstRealKernel", SymbolicDerivativeIntegrationTests.testThreeHundredLinearAntiderivativesAgainstRealKernel),
    ("testTrigonometricAntiderivativesMatchRealKernel", SymbolicDerivativeIntegrationTests.testTrigonometricAntiderivativesMatchRealKernel),
    ("testAdditiveAntiderivativesMatchRealKernel", SymbolicDerivativeIntegrationTests.testAdditiveAntiderivativesMatchRealKernel),
    ("testDegreeSixteenImplicitProductExpansionThroughRealKernel", SymbolicDerivativeIntegrationTests.testDegreeSixteenImplicitProductExpansionThroughRealKernel),
    ("testPolynomialExpansionRequestThroughRealKernel", SymbolicDerivativeIntegrationTests.testPolynomialExpansionRequestThroughRealKernel),
    ("testEditorPolynomialThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testEditorPolynomialThroughRealSymEngine),
    ("testPolynomialSemanticsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testPolynomialSemanticsThroughRealSymEngine),
    ("testTrigonometricAnglesThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testTrigonometricAnglesThroughRealSymEngine),
    ("testEntireFunctionsAndExponentialsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testEntireFunctionsAndExponentialsThroughRealSymEngine),
    ("testPiExpressionsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testPiExpressionsThroughRealSymEngine),
    ("testPositiveLogarithmsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testPositiveLogarithmsThroughRealSymEngine),
    ("testPositiveVariableDenominatorsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testPositiveVariableDenominatorsThroughRealSymEngine),
    ("testPositiveRootsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testPositiveRootsThroughRealSymEngine),
    ("testPositiveBasePowersThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testPositiveBasePowersThroughRealSymEngine),
    ("testConstantBaseLogsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testConstantBaseLogsThroughRealSymEngine),
    ("testNegativeVariableDenominatorsThroughRealSymEngine", SymbolicDerivativeIntegrationTests.testNegativeVariableDenominatorsThroughRealSymEngine),
    ("testTwoDigitPositiveQuadraticLogExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testTwoDigitPositiveQuadraticLogExplanationsMatchRealKernel),
    ("testEveryPowerExplanationMatchesRealKernel", SymbolicDerivativeIntegrationTests.testEveryPowerExplanationMatchesRealKernel),
    ("testSignedConstantExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testSignedConstantExplanationsMatchRealKernel),
    ("testVariableAndConstantExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testVariableAndConstantExplanationsMatchRealKernel),
    ("testTrigonometricExplanationsMatchRealKernelInBothModes", SymbolicDerivativeIntegrationTests.testTrigonometricExplanationsMatchRealKernelInBothModes),
    ("testExponentialExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testExponentialExplanationsMatchRealKernel),
    ("testPositiveQuadraticLogExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testPositiveQuadraticLogExplanationsMatchRealKernel),
    ("testPositiveQuadraticRootExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testPositiveQuadraticRootExplanationsMatchRealKernel),
    ("testTwoDigitLinearExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testTwoDigitLinearExplanationsMatchRealKernel),
    ("testConstantFirstLinearExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testConstantFirstLinearExplanationsMatchRealKernel),
    ("testImplicitLinearExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testImplicitLinearExplanationsMatchRealKernel),
    ("testScaledVariableExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testScaledVariableExplanationsMatchRealKernel),
    ("testLinearExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testLinearExplanationsMatchRealKernel),
    ("testPowerPlusConstantExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testPowerPlusConstantExplanationsMatchRealKernel),
    ("testTwoDigitPowerExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testTwoDigitPowerExplanationsMatchRealKernel),
    ("testNegativePowerExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testNegativePowerExplanationsMatchRealKernel),
    ("testScaledPowerExplanationsMatchRealKernel", SymbolicDerivativeIntegrationTests.testScaledPowerExplanationsMatchRealKernel),
])])
RUNNER
python3 "$repo_root/scripts/check-swift-test-registration.py" "$build_dir/main.swift" \
  "$repo_root/Tests/MathSolverCoreTests/SymEngineDifferentiatorTests.swift" \
  "$repo_root/Tests/MathSolverCoreTests/SymEnginePolynomialSolverTests.swift" \
  "$repo_root/Tests/MathSolverCoreTests/SymbolicDerivativeIntegrationTests.swift"
swiftc -I "$build_dir" -I "$build_dir/module" -L "$build_dir" -lMathSolverCore -lMathEditorCore \
  -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/Tests/MathSolverCoreTests/SymEngineDifferentiatorTests.swift" \
  "$repo_root/Tests/MathSolverCoreTests/SymEnginePolynomialSolverTests.swift" \
  "$repo_root/Tests/MathSolverCoreTests/SymbolicDerivativeIntegrationTests.swift" \
  "$build_dir/main.swift" -o "$build_dir/symengine-tests"
"$build_dir/symengine-tests"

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
  "$repo_root/tests-spec/integration/RealEquationModelIntegration.swift" \
  -o "$build_dir/real-equation-model-integration"
"$build_dir/real-equation-model-integration"
swiftc -parse-as-library -I "$build_dir" -I "$build_dir/module" -L "$build_dir" \
  -lPaperCalcUI -lMathEditorCore -lMathSolverCore \
  -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/tests-spec/integration/RealExpansionIntegration.swift" \
  -o "$build_dir/real-expansion-integration"
"$build_dir/real-expansion-integration"
swiftc -parse-as-library -I "$build_dir" -I "$build_dir/module" -L "$build_dir" \
  -lPaperCalcUI -lMathEditorCore -lMathSolverCore \
  -Xlinker -rpath -Xlinker "$build_dir" \
  "$repo_root/tests-spec/integration/RealDerivativeModelIntegration.swift" \
  -o "$build_dir/real-derivative-model-integration"
"$build_dir/real-derivative-model-integration"
