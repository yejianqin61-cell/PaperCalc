#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
# Keep this pinned revision aligned with build-symengine-xcframework.sh.
symengine_revision="2f6f98537d0575b08f46a40b8065d145a23bc890"
if ! grep -Fxq "symengine_revision=\"$symengine_revision\"" "$repo_root/scripts/build-symengine-xcframework.sh"; then
  echo "SymEngine revisions differ between Linux CI and Apple builds" >&2
  exit 1
fi
work_dir="$(mktemp -d "${TMPDIR:-/tmp}/papercalc-symengine-ci.XXXXXXXX")"
trap 'rm -rf "$work_dir"' EXIT
source_dir="$work_dir/source"
build_dir="$work_dir/build"

git init -q "$source_dir"
git -C "$source_dir" remote add origin https://github.com/symengine/symengine.git
git -C "$source_dir" fetch --depth 1 origin "$symengine_revision"
git -C "$source_dir" checkout -q --detach FETCH_HEAD
test "$(git -C "$source_dir" rev-parse HEAD)" = "$symengine_revision"
cmake -S "$source_dir" -B "$build_dir" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON \
  -DBUILD_TESTS=OFF \
  -DBUILD_BENCHMARKS=OFF \
  -DINTEGER_CLASS=gmp \
  -DWITH_FLINT=OFF -DWITH_ARB=OFF -DWITH_MPFR=OFF -DWITH_MPC=OFF
cmake --build "$build_dir" --parallel 2
SYMENGINE_SOURCE_DIR="$source_dir" SYMENGINE_BUILD_DIR="$build_dir" \
  bash "$repo_root/scripts/test-symengine-linux.sh"
