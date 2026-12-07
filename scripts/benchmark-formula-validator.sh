#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
build_dir="$(mktemp -d)"
trap 'rm -rf "$build_dir"' EXIT
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$build_dir/module-cache}"
cp "$repo_root/tests-spec/performance/FormulaValidatorBenchmark.swift" "$build_dir/main.swift"
swiftc -O "$repo_root"/Sources/MathEditorCore/*.swift "$build_dir/main.swift" -o "$build_dir/validator-benchmark"
"$build_dir/validator-benchmark"
