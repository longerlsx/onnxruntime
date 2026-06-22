#!/usr/bin/env bash

set -euo pipefail

NEW_IME_SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NEW_IME_ORT_ROOT="$(cd -- "${NEW_IME_SCRIPT_DIR}/../.." && pwd)"
NEW_IME_BUILD_CONFIG="${NEW_IME_BUILD_CONFIG:-Release}"
NEW_IME_PARALLEL="${NEW_IME_PARALLEL:-0}"
NEW_IME_OUT_ROOT="${NEW_IME_OUT_ROOT:-${NEW_IME_ORT_ROOT}/out}"
NEW_IME_SKIP_TESTS="${NEW_IME_SKIP_TESTS:-1}"
NEW_IME_ORT_SIZE_PRESET="${NEW_IME_ORT_SIZE_PRESET:-}"
NEW_IME_ORT_ENABLE_LTO="${NEW_IME_ORT_ENABLE_LTO:-0}"

die() {
  echo "error: $*" >&2
  exit 1
}

ensure_command() {
  command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

ensure_directory() {
  [[ -d "$1" ]] || die "required directory does not exist: $1"
}

ensure_file() {
  [[ -f "$1" ]] || die "required file does not exist: $1"
}

reset_dir() {
  local target="$1"
  rm -rf "${target}"
  mkdir -p "${target}"
}

python_bin() {
  local candidates=()
  if [[ -n "${NEW_IME_PYTHON_BIN:-}" ]]; then
    candidates+=("${NEW_IME_PYTHON_BIN}")
  fi

  candidates+=("python3.12" "python3.11" "python3.10" "python3" "python")

  local candidate
  for candidate in "${candidates[@]}"; do
    command -v "${candidate}" >/dev/null 2>&1 || continue
    if "${candidate}" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' >/dev/null 2>&1; then
      echo "${candidate}"
      return
    fi
  done

  die "python 3.10+ is required to invoke tools/ci_build/build.py"
}

run_build_py() {
  local build_dir="$1"
  shift

  local python
  python="$(python_bin)"
  ensure_command "${python}"

  mkdir -p "${build_dir}"

  local python_args=()
  if [[ "${NEW_IME_PYTHON_SKIP_SITE:-1}" == "1" ]]; then
    python_args+=("-S")
  fi

  local fetchcontent_mode="${NEW_IME_FETCHCONTENT_TRY_FIND_PACKAGE_MODE:-NEVER}"
  local build_args=(
    --build_dir "${build_dir}"
    --config "${NEW_IME_BUILD_CONFIG}"
    --update
    --build
    --parallel "${NEW_IME_PARALLEL}"
    --cmake_extra_defines
    "FETCHCONTENT_TRY_FIND_PACKAGE_MODE=${fetchcontent_mode}"
    "onnxruntime_BUILD_UNIT_TESTS=OFF"
  )

  if [[ "${NEW_IME_SKIP_TESTS}" == "1" ]]; then
    build_args+=(--skip_tests)
  fi

  local reduced_ops_config="${NEW_IME_ORT_REDUCED_OPS_CONFIG:-}"
  case "${NEW_IME_ORT_SIZE_PRESET}" in
    ""|"none")
      ;;
    "bert")
      reduced_ops_config="${reduced_ops_config:-${NEW_IME_SCRIPT_DIR}/bert_required_operators.config}"
      build_args+=(
        --disable_ml_ops
        --disable_contrib_ops
        --disable_types optional sparsetensor float8 float4
      )
      ;;
    *)
      die "unsupported NEW_IME_ORT_SIZE_PRESET: ${NEW_IME_ORT_SIZE_PRESET}"
      ;;
  esac

  if [[ -n "${reduced_ops_config}" ]]; then
    ensure_file "${reduced_ops_config}"
    build_args+=(--include_ops_by_config "${reduced_ops_config}")
  fi

  if [[ "${NEW_IME_ORT_ENABLE_LTO}" == "1" ]]; then
    build_args+=(--enable_lto)
  fi

  if [[ -n "${NEW_IME_CMAKE_DEPS_MIRROR_DIR:-}" ]]; then
    build_args+=(--cmake_deps_mirror_dir "${NEW_IME_CMAKE_DEPS_MIRROR_DIR}")
  fi

  local python_cmd=("${python}" "${NEW_IME_ORT_ROOT}/tools/ci_build/build.py")
  if [[ "${#python_args[@]}" -gt 0 ]]; then
    python_cmd=("${python}" "${python_args[@]}" "${NEW_IME_ORT_ROOT}/tools/ci_build/build.py")
  fi

  if [[ -n "${NEW_IME_CMAKE_PATH:-}" ]]; then
    "${python_cmd[@]}" \
      "${build_args[@]}" \
      --cmake_path "${NEW_IME_CMAKE_PATH}" \
      "$@"
    return
  fi

  "${python_cmd[@]}" \
    "${build_args[@]}" \
    "$@"
}

config_build_dir() {
  local build_dir="$1"
  echo "${build_dir}/${NEW_IME_BUILD_CONFIG}"
}

copy_public_headers() {
  local destination_root="$1"
  local include_root="${destination_root}/include"

  mkdir -p "${include_root}"
  cp -R "${NEW_IME_ORT_ROOT}/include/onnxruntime" "${include_root}/"
}

copy_generated_config_header() {
  local build_dir="$1"
  local destination_root="$2"
  local config_header

  config_header="$(find "$(config_build_dir "${build_dir}")" "${build_dir}" -name onnxruntime_config.h -print 2>/dev/null | head -n 1)"
  [[ -n "${config_header}" ]] || die "failed to locate generated onnxruntime_config.h under ${build_dir}"

  mkdir -p "${destination_root}/include"
  cp "${config_header}" "${destination_root}/include/onnxruntime_config.h"
}

copy_matching_libraries() {
  local search_root="$1"
  local destination_dir="$2"
  shift 2

  mkdir -p "${destination_dir}"

  local found=0
  local pattern
  for pattern in "$@"; do
    while IFS= read -r match; do
      [[ -n "${match}" ]] || continue
      cp -R "${match}" "${destination_dir}/$(basename "${match}")"
      found=1
    done < <(find "${search_root}" \( -type f -o -type l \) -name "${pattern}" -print 2>/dev/null | sort)
  done

  [[ "${found}" -eq 1 ]] || die "failed to locate runtime libraries in ${search_root}"
}

find_first_dir() {
  local search_root="$1"
  local pattern="$2"
  find "${search_root}" -type d -path "${pattern}" -print 2>/dev/null | head -n 1
}
