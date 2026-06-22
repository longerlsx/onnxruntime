#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common.sh"

if [[ $# -lt 3 ]]; then
  cat >&2 <<'EOF'
usage: package_outputs.sh <host|android|ios> <build_dir> <out_dir>
EOF
  exit 1
fi

platform="$1"
build_dir="$2"
out_dir="$3"
config_dir="$(config_build_dir "${build_dir}")"

ensure_directory "${build_dir}"
ensure_directory "${config_dir}"

reset_dir "${out_dir}"
copy_public_headers "${out_dir}"
copy_generated_config_header "${build_dir}" "${out_dir}"
mkdir -p "${out_dir}/lib"

case "${platform}" in
  host)
    copy_matching_libraries "${config_dir}" "${out_dir}/lib" "libonnxruntime*.dylib" "libonnxruntime*.so"
    ;;
  android)
    copy_matching_libraries "${config_dir}" "${out_dir}/lib" "libonnxruntime*.so"
    ;;
  ios)
    static_framework="$(find_first_dir "${config_dir}" "*/static_framework/onnxruntime.framework")"
    dynamic_framework="$(find "${config_dir}" -type d -path "*/onnxruntime.framework" -print 2>/dev/null | grep -v '/static_framework/' | head -n 1 || true)"

    if [[ -n "${static_framework}" ]]; then
      mkdir -p "${out_dir}/lib/static_framework"
      cp -R "${static_framework}" "${out_dir}/lib/static_framework/"
      if [[ -f "${static_framework}/onnxruntime" ]]; then
        cp "${static_framework}/onnxruntime" "${out_dir}/lib/libonnxruntime.a"
      fi
    fi

    if [[ -n "${dynamic_framework}" ]]; then
      cp -R "${dynamic_framework}" "${out_dir}/lib/"
    fi

    if [[ -z "${static_framework}" && -z "${dynamic_framework}" ]]; then
      copy_matching_libraries "${config_dir}" "${out_dir}/lib" "libonnxruntime*.a" "libonnxruntime*.dylib"
    fi
    ;;
  *)
    die "unsupported packaging platform: ${platform}"
    ;;
esac

echo "staged ${platform} artifacts to ${out_dir}"
