#!/usr/bin/env bash
set -euo pipefail

# Android ARM64 build for Minic. AArch64 Android guarantees baseline Advanced SIMD/NEON.
# This deliberately targets ARMv8-A only; it does not require optional DotProd instructions.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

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

if [[ ! -x "${CXX}" || ! -x "${CC}" ]]; then
    echo "ERROR: Android ARM64 API 24 Clang toolchain not found." >&2
    exit 1
fi

# Load Minic's current incremental/PCH build system with the NDK compilers.
source "${SCRIPT_DIR}/common"
cd_root

FATHOMLIB=""
FATHOM_INCLUDE=""
if [[ -f "${dir}/Fathom/src/tbprobe.h" ]]; then
    echo "Found Fathom submodule; building its Android ARM64 object."
    "${SCRIPT_DIR}/buildFathomAndroid.sh"
    FATHOMLIB="${dir}/Fathom/src/fathom_${v}_android_arm64.o"
    FATHOM_INCLUDE="-I${dir}/Fathom/src"
    [[ -s "${FATHOMLIB}" ]]
fi

do_title "Building Minic for Android ARM64 NEON (API 24)"

# Minic disables USE_SIMD_INTRIN automatically under __ANDROID__. Enable it explicitly
# now that the ARM NEON kernels are present again in Source/nnue/simd.hpp.
# Keep the ISA at ARMv8-A + SIMD; do not add optional ARMv8.2 DotProd requirements.
OPT="-Wall -Wno-char-subscripts -Wno-reorder -Wno-missing-braces -Wno-constant-logical-operand ${d} -DUSE_SIMD_INTRIN -DNDEBUG -O3 -fno-math-errno ${STDVERSION} ${n} -Wno-unknown-pragmas -fconstexpr-steps=1000000000 -march=armv8-a+simd"
EXE="${e}_${v}_android_arm64"
LDFLAGS="${FATHOMLIB} -s -static-libstdc++"

echo "Building ${EXE}"
echo "Compile flags: ${OPT}"
echo "Link flags: ${LDFLAGS}"

minic_build "${buildDir}/${EXE}" "${OPT} -ISource -ISource/nnue ${FATHOM_INCLUDE}" "${LDFLAGS}" || {
    echo "ERROR: Android ARM64 build failed." >&2
    exit 1
}

ENGINE="${buildDir}/${EXE}"
[[ -s "${ENGINE}" ]]
echo "Built: ${ENGINE}"
file "${ENGINE}"
ls -lh "${ENGINE}"
