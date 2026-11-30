#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
build_root="$repo_root/.build/libbf"
source_dir="$build_root/libbf-2025-06-03"
archive="$build_root/libbf-2025-06-03.tar.gz"
output="$repo_root/.build/LibBF.xcframework"
url="https://bellard.org/libbf/libbf-2025-06-03.tar.gz"
archive_sha256="4B23394D67A4A3C3266A38B66831094523FFFB5D01974A5C05A0327B36B0A340"

mkdir -p "$build_root"
curl --fail --location --silent --show-error "$url" --output "$archive"
actual_sha256="$(shasum -a 256 "$archive" | awk '{print toupper($1)}')"
if [[ "$actual_sha256" != "$archive_sha256" ]]; then
  echo "libbf gzip archive SHA-256 mismatch: $actual_sha256" >&2
  exit 1
fi

mkdir -p "$source_dir"
tar -xzf "$archive" --strip-components=1 -C "$source_dir"

build_slice() {
  local name="$1"
  local sdk="$2"
  local target="$3"
  local arch="$4"
  local output_dir="$build_root/$name"
  mkdir -p "$output_dir/headers"
  cp "$source_dir/libbf.h" "$output_dir/headers/libbf.h"
  cat > "$output_dir/headers/module.modulemap" <<'MODULE'
module LibBF {
  header "libbf.h"
  link "bf"
  export *
}
MODULE
  xcrun --sdk "$sdk" clang -O2 -fPIC -arch "$arch" -target "$target" -c \
    "$source_dir/libbf.c" -o "$output_dir/libbf.o"
  xcrun --sdk "$sdk" clang -O2 -fPIC -arch "$arch" -target "$target" -c \
    "$source_dir/cutils.c" -o "$output_dir/cutils.o"
  xcrun --sdk "$sdk" libtool -static -o "$output_dir/libbf.a" \
    "$output_dir/libbf.o" "$output_dir/cutils.o"
}

build_slice macos-arm64 macosx arm64-apple-macosx14.0 arm64
build_slice macos-x86_64 macosx x86_64-apple-macosx14.0 x86_64
mkdir -p "$build_root/macos/headers"
cp "$build_root/macos-arm64/headers/libbf.h" "$build_root/macos/headers/libbf.h"
cp "$build_root/macos-arm64/headers/module.modulemap" "$build_root/macos/headers/module.modulemap"
lipo -create "$build_root/macos-arm64/libbf.a" "$build_root/macos-x86_64/libbf.a" \
  -output "$build_root/macos/libbf.a"
build_slice simulator iphonesimulator arm64-apple-ios17.0-simulator arm64
build_slice device iphoneos arm64-apple-ios17.0 arm64

rm -rf "$output"
xcodebuild -create-xcframework \
  -library "$build_root/macos/libbf.a" -headers "$build_root/macos/headers" \
  -library "$build_root/simulator/libbf.a" -headers "$build_root/simulator/headers" \
  -library "$build_root/device/libbf.a" -headers "$build_root/device/headers" \
  -output "$output"
