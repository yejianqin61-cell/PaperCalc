#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' "Usage: bash scripts/run-ios.sh [--check]" >&2
}

print_steps() {
  printf '%s\n' \
    "1. Check required macOS tools (xcodebuild, xcrun, xcodegen, cmake)" \
    "2. Build .build/LibBF.xcframework if missing" \
    "3. Build .build/SymEngine.xcframework if missing" \
    "4. Generate ios/PaperCalcApp.xcodeproj with xcodegen" \
    "5. Select and boot an iPhone Simulator" \
    "6. Build PaperCalcApp for iOS Simulator" \
    "7. Install and launch com.papercalc.app"
}

check_tools() {
  local missing=0
  if ! command -v xcodebuild >/dev/null 2>&1; then
    printf '%s\n' "missing: xcodebuild — install Xcode from the Mac App Store and run: sudo xcode-select -s /Applications/Xcode.app" >&2
    missing=1
  fi
  if ! command -v xcrun >/dev/null 2>&1; then
    printf '%s\n' "missing: xcrun — install Xcode Command Line Tools with: xcode-select --install" >&2
    missing=1
  fi
  if ! command -v xcodegen >/dev/null 2>&1; then
    printf '%s\n' "missing: xcodegen — install with Homebrew: brew install xcodegen" >&2
    missing=1
  fi
  if ! command -v cmake >/dev/null 2>&1; then
    printf '%s\n' "missing: cmake — install with Homebrew: brew install cmake" >&2
    missing=1
  fi
  return "$missing"
}

check_only=0
if [ "$#" -gt 1 ]; then
  usage
  exit 2
elif [ "$#" -eq 1 ]; then
  if [ "$1" = "--check" ]; then
    check_only=1
  else
    usage
    exit 2
  fi
fi

if ! check_tools; then
  exit 1
fi

if [ "$check_only" -eq 1 ]; then
  print_steps
  exit 0
fi

script_path="$0"
case "$script_path" in
  */*) script_dir="${script_path%/*}" ;;
  *) script_dir="." ;;
esac
repo_root="$(cd "$script_dir/.." && pwd)"

if [ ! -d "$repo_root/.build/LibBF.xcframework" ]; then
  printf '%s\n' "==> Building LibBF.xcframework..."
  bash "$repo_root/scripts/build-libbf-xcframework.sh"
fi

if [ ! -d "$repo_root/.build/SymEngine.xcframework" ]; then
  printf '%s\n' "==> Building SymEngine.xcframework..."
  bash "$repo_root/scripts/build-symengine-xcframework.sh"
fi

printf '%s\n' "==> Generating Xcode project..."
xcodegen generate --spec "$repo_root/ios/project.yml" --project "$repo_root/ios"

printf '%s\n' "==> Selecting iPhone Simulator..."
sim_info="$(python3 "$repo_root/scripts/select_ios_simulator.py")"
sim_udid="${sim_info%%|*}"
rest="${sim_info#*|}"
sim_name="${rest%%|*}"
sim_runtime="${rest#*|}"
printf '%s\n' "==> Booting $sim_name ($sim_udid) [$sim_runtime]..."
xcrun simctl boot "$sim_udid" 2>/dev/null || true
xcrun simctl bootstatus "$sim_udid" -b
if command -v open >/dev/null 2>&1; then
  open -a Simulator || true
fi

derived_data="$repo_root/.build/ios-derived"
printf '%s\n' "==> Building PaperCalcApp..."
xcodebuild \
  -project "$repo_root/ios/PaperCalcApp.xcodeproj" \
  -scheme PaperCalcApp \
  -destination "platform=iOS Simulator,id=$sim_udid" \
  -configuration Debug \
  -derivedDataPath "$derived_data" \
  build \
  CODE_SIGNING_ALLOWED=NO

app_path="$derived_data/Build/Products/Debug-iphonesimulator/PaperCalcApp.app"
printf '%s\n' "==> Installing and launching com.papercalc.app..."
xcrun simctl install "$sim_udid" "$app_path"
xcrun simctl launch "$sim_udid" com.papercalc.app
