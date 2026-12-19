#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
platform=${PLATFORM_NAME:-iphonesimulator}
configuration=${CONFIGURATION:-Debug}
archs=${ARCHS:-arm64}
deployment=${IPHONEOS_DEPLOYMENT_TARGET:-17.0}
case "$configuration" in
    Release) type=Release ;;
    *) type=Debug ;;
esac
build="$root/build-ios/$platform-$type"

cmake=""
for candidate in "$(command -v cmake || true)" /opt/homebrew/bin/cmake /usr/local/bin/cmake /opt/local/bin/cmake \
        /Applications/CMake.app/Contents/bin/cmake; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
        cmake=$candidate
        break
    fi
done
if [ -z "$cmake" ]; then
    echo "error: building the C++ core needs CMake 3.25 or newer (brew install cmake)" >&2
    exit 1
fi

clean_env() {
    if [ -n "${DEVELOPER_DIR:-}" ]; then
        env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin:$(dirname "$cmake")" HOME="$HOME" DEVELOPER_DIR="$DEVELOPER_DIR" "$@"
    else
        env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin:$(dirname "$cmake")" HOME="$HOME" "$@"
    fi
}

cached() {
    [ -f "$build/CMakeCache.txt" ] && grep -q "^$1:[A-Z]*=$2\$" "$build/CMakeCache.txt"
}

toolchain="$(clean_env xcrun --sdk "$platform" --show-sdk-path) $(clean_env xcrun --sdk "$platform" --show-sdk-build-version) $(clean_env xcrun clang --version | head -n 1)"
stamp="$build/toolchain.txt"
fresh=""
if [ ! -f "$stamp" ] || [ "$(cat "$stamp")" != "$toolchain" ]; then
    fresh="--fresh"
fi

arch_list=$(echo "$archs" | tr ' ' ';')
if [ -n "$fresh" ] || ! cached CMAKE_OSX_ARCHITECTURES "$arch_list" || ! cached CMAKE_OSX_DEPLOYMENT_TARGET "$deployment"; then
    clean_env "$cmake" $fresh -S "$root" -B "$build" -G "Unix Makefiles" -DCMAKE_SYSTEM_NAME=iOS \
        -DCMAKE_OSX_SYSROOT="$platform" -DCMAKE_OSX_ARCHITECTURES="$arch_list" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$deployment" -DCMAKE_BUILD_TYPE="$type"
    echo "$toolchain" > "$stamp"
fi
clean_env "$cmake" --build "$build" --target BMusicKit -- -j"$(sysctl -n hw.ncpu)"
