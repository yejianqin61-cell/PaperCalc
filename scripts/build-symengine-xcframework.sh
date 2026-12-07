#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
build_root="$repo_root/.build/symengine"
source_dir="$build_root/source"
install_root="$build_root/install"
output="$repo_root/.build/SymEngine.xcframework"
symengine_revision="2f6f98537d0575b08f46a40b8065d145a23bc890"

mkdir -p "$build_root" "$install_root"
if [ ! -d "$source_dir/.git" ]; then
  git clone --filter=blob:none https://github.com/symengine/symengine.git "$source_dir"
fi
bash "$repo_root/scripts/require-clean-source.sh" "$source_dir"
git -C "$source_dir" fetch --depth 1 origin "$symengine_revision"
git -C "$source_dir" checkout --detach "$symengine_revision"

build_symengine() {
  local name="$1"
  shift
  local build_dir="$build_root/$name"
  local prefix="$install_root/$name"
  cmake -S "$source_dir" -B "$build_dir" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$prefix" \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_TESTS=OFF \
    -DBUILD_BENCHMARKS=OFF \
    -DINTEGER_CLASS=boostmp \
    -DUSE_SYSTEM_BOOSTMP=OFF \
    -DWITH_FLINT=OFF \
    -DWITH_ARB=OFF \
    -DWITH_MPFR=OFF \
    -DWITH_MPC=OFF \
    -DWITH_PIRANHA=OFF \
    "$@"
  cmake --build "$build_dir" --parallel 3
  cmake --install "$build_dir"
  # SymEngine installs its own headers but leaves the pinned Boost headers in the build tree.
  cmake -E copy_directory "$build_dir/boost_multiprecision/include/boost" "$prefix/include/boost"
  cat > "$prefix/include/module.modulemap" <<'MODULE'
module SymEngine {
  header "symengine/cwrapper.h"
  export *
}
MODULE
}

build_symengine macos
for sdk in iphonesimulator iphoneos; do
  build_symengine "$sdk" \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_SYSROOT="$sdk" \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY
done

rm -rf "$output"
xcodebuild -create-xcframework \
  -library "$install_root/macos/lib/libsymengine.a" \
  -headers "$install_root/macos/include" \
  -library "$install_root/iphonesimulator/lib/libsymengine.a" \
  -headers "$install_root/iphonesimulator/include" \
  -library "$install_root/iphoneos/lib/libsymengine.a" \
  -headers "$install_root/iphoneos/include" \
  -output "$output"
