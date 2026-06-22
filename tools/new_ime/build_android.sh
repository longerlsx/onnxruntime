#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common.sh"

android_api="${NEW_IME_ANDROID_API:-21}"
android_sdk_path="${NEW_IME_ANDROID_SDK_PATH:-${ANDROID_HOME:-}}"
android_ndk_path="${NEW_IME_ANDROID_NDK_PATH:-${ANDROID_NDK_HOME:-}}"
disable_sve="${NEW_IME_ANDROID_DISABLE_SVE:-1}"
disable_kleidiai="${NEW_IME_ANDROID_DISABLE_KLEIDIAI:-1}"

[[ -n "${android_sdk_path}" ]] || die "ANDROID_HOME or NEW_IME_ANDROID_SDK_PATH must be set"
[[ -n "${android_ndk_path}" ]] || die "ANDROID_NDK_HOME or NEW_IME_ANDROID_NDK_PATH must be set"
ensure_directory "${android_sdk_path}"
ensure_directory "${android_ndk_path}"

extra_build_args=()
if [[ "${disable_sve}" == "1" ]]; then
  extra_build_args+=(--no_sve)
fi
if [[ "${disable_kleidiai}" == "1" ]]; then
  extra_build_args+=(--no_kleidiai)
fi

abis=("$@")
if [[ ${#abis[@]} -eq 0 ]]; then
  abis=("armeabi-v7a" "arm64-v8a")
fi

for abi in "${abis[@]}"; do
  case "${abi}" in
    armeabi-v7a|arm64-v8a)
      ;;
    *)
      die "unsupported Android ABI for M1: ${abi}"
      ;;
  esac

  build_dir="${NEW_IME_ORT_ROOT}/build/android-${abi}-api${android_api}-release"
  out_dir="${NEW_IME_OUT_ROOT}/android/${abi}-api${android_api}"

  run_build_py "${build_dir}" \
    --android \
    --android_abi "${abi}" \
    --android_api "${android_api}" \
    --android_sdk_path "${android_sdk_path}" \
    --android_ndk_path "${android_ndk_path}" \
    --build_shared_lib \
    "${extra_build_args[@]}"

  "${SCRIPT_DIR}/package_outputs.sh" android "${build_dir}" "${out_dir}"
done
