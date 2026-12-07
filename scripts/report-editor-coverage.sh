#!/usr/bin/env bash
set -euo pipefail

# Run from any directory with Swift and its matching llvm-cov on PATH.
cd "$(dirname "$0")/.."
swift test --enable-code-coverage
build_dir=$(swift build --show-bin-path)
llvm-cov report "$build_dir/MathEditorCorePackageTests.xctest" \
  -instr-profile="$build_dir/codecov/default.profdata" \
  Sources/MathEditorCore/MathEditor.swift
