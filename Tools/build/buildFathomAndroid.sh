#!/usr/bin/env bash
set -euo pipefail

# Build Fathom's Syzygy probing code for Android ARM64/API 24.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

if [[ -z "${COMMON_BUILD:-}" ]]; then
    if [[ -n "${ANDROID_NDK_HOME:-}" && -d "${ANDROID_NDK_HOME}" ]]; then
        NDK_ROOT="${ANDROID_NDK_HOME}"
    elif [[ -n "${ANDROID_NDK_LATEST_HOME:-}" && -d "${ANDROID_NDK_LATEST_HOME}" ]]; then
        NDK_ROOT="${ANDROID_NDK_LATEST_HOME}"
    else
        SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/usr/local/lib/android/sdk}}"
        NDK_ROOT="$(find "${SDK_ROOT}/ndk" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -V | tail -n 1)"
    fi
    if [[ -z "${NDK_ROOT:-}" || ! -d "${NDK_ROOT}/toolchains/llvm/prebuilt/linux-x86_64/bin" ]]; then
        echo "ERROR: Android NDK not found. Set ANDROID_NDK_HOME." >&2
        exit 1
    fi
    ANDROID_NDK_PATH="${NDK_ROOT}/toolchains/llvm/prebuilt/linux-x86_64/bin"
    export CXX="${ANDROID_NDK_PATH}/aarch64-linux-android24-clang++"
    export CC="${ANDROID_NDK_PATH}/aarch64-linux-android24-clang"
    source "${SCRIPT_DIR}/common"
    cd_root
fi

if [[ ! -f "${dir}/Fathom/src/tbprobe.c" ]]; then
    echo "ERROR: Fathom source is missing. Initialize the Fathom submodule." >&2
    exit 1
fi

do_title "Building Fathom for Android ARM64 (API 24)"
cd "${dir}/Fathom/src"

LIB="fathom_${v}_android_arm64.o"
OPT="-Wall -Wno-char-subscripts -Wno-unused-function -Wno-deprecated ${d} -DNDEBUG -O3 -march=armv8-a+simd -I."
echo "Building ${LIB}"
"${CC}" -c -std=gnu99 ${OPT} tbprobe.c -o "${LIB}"
[[ -s "${LIB}" ]]
cd "${dir}"
