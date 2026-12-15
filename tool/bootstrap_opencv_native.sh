#!/usr/bin/env bash
# Seeds the macOS SDK location into dartcv4's native-assets build
# cache.
#
# Why: native_toolchain_cmake 0.4.0-beta.3 (what opencv_dart pins)
# locates the macOS SDK by shelling out to `xcodebuild`, which only
# exists with a full Xcode install. On Command-Line-Tools-only
# machines the lookup fails silently, the toolchain's SDK variable
# comes up empty, and the CMake configure dies inside
# ios.toolchain.cmake with "get_filename_component called with an
# incorrect number of arguments". The toolchain honors a cached
# CMAKE_OSX_SYSROOT_INT, so seeding the build cache with the SDK
# path (from `xcrun`, which CLT does provide) fixes it.
#
# When: after `flutter clean`, fresh clones, or dependency changes —
# anything that wipes .dart_tool. Idempotent and safe to run any
# time; no-op on non-macOS and on machines with full Xcode.
#
# Delete this script once native_toolchain_cmake ships an
# xcrun/xcodebuild-tolerant SDK lookup.
set -euo pipefail

cd "$(dirname "$0")/.."

# Only macOS needs this, and only without a full Xcode.
[ "$(uname -s)" = "Darwin" ] || exit 0
if xcodebuild -version >/dev/null 2>&1; then
  echo "Full Xcode present — the dartcv4 build needs no seeding."
  exit 0
fi

smoke_test=test/recognition/opencv_load_test.dart
sdk="$(xcrun --sdk macosx --show-sdk-path)"

seed_caches() {
  for cache in .dart_tool/hooks_runner/shared/dartcv4/build/*/CMakeCache.txt; do
    # A failed configure leaves an EMPTY CMAKE_OSX_SYSROOT_INT line
    # behind, so presence alone is not enough — replace it wholesale.
    if [ -f "$cache" ] && ! grep -q "^CMAKE_OSX_SYSROOT_INT:INTERNAL=$sdk\$" "$cache"; then
      echo "Seeding $cache"
      sed -i '' '/^CMAKE_OSX_SYSROOT_INT:INTERNAL=/d' "$cache"
      echo "CMAKE_OSX_SYSROOT_INT:INTERNAL=$sdk" >>"$cache"
    fi
  done
}

if flutter test "$smoke_test" >/dev/null 2>&1; then
  echo "opencv_dart native assets already build fine."
  exit 0
fi

# The failed run above has created the build cache (if it did not
# exist yet); seed it and verify.
seed_caches
flutter test "$smoke_test"
