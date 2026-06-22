#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common.sh"

deploy_target="${NEW_IME_IOS_DEPLOY_TARGET:-14.4}"
simulator_arch="${NEW_IME_IOS_SIM_ARCH:-arm64}"
ios_toolchain_file="${NEW_IME_IOS_TOOLCHAIN_FILE:-${NEW_IME_ORT_ROOT}/cmake/onnxruntime_ios.toolchain.cmake}"
disable_sve="${NEW_IME_IOS_DISABLE_SVE:-1}"
disable_kleidiai="${NEW_IME_IOS_DISABLE_KLEIDIAI:-1}"
targets=("$@")
if [[ ${#targets[@]} -eq 0 ]]; then
  targets=("device" "simulator")
fi

ensure_file "${ios_toolchain_file}"

extra_build_args=()
if [[ "${disable_sve}" == "1" ]]; then
  extra_build_args+=(--no_sve)
fi
if [[ "${disable_kleidiai}" == "1" ]]; then
  extra_build_args+=(--no_kleidiai)
fi

for target in "${targets[@]}"; do
  case "${target}" in
    device)
      apple_sysroot="iphoneos"
      osx_arch="arm64"
      build_dir="${NEW_IME_ORT_ROOT}/build/ios-device-arm64-ios${deploy_target}-release"
      out_dir="${NEW_IME_OUT_ROOT}/ios/device-arm64-ios${deploy_target}"
      ;;
    simulator)
      apple_sysroot="iphonesimulator"
      osx_arch="${simulator_arch}"
      case "${osx_arch}" in
        arm64|x86_64)
          ;;
        *)
          die "unsupported iOS simulator arch for M1: ${osx_arch}"
          ;;
      esac
      build_dir="${NEW_IME_ORT_ROOT}/build/ios-sim-${osx_arch}-ios${deploy_target}-release"
      out_dir="${NEW_IME_OUT_ROOT}/ios/sim-${osx_arch}-ios${deploy_target}"
      ;;
    *)
      die "unsupported iOS target for M1: ${target}"
      ;;
  esac

  run_build_py "${build_dir}" \
    --ios \
    --use_xcode \
    --ios_toolchain_file "${ios_toolchain_file}" \
    --apple_sysroot "${apple_sysroot}" \
    --osx_arch "${osx_arch}" \
    --apple_deploy_target "${deploy_target}" \
    "${extra_build_args[@]}" \
    --build_apple_framework

  "${SCRIPT_DIR}/package_outputs.sh" ios "${build_dir}" "${out_dir}"
done
