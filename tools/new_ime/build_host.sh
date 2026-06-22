#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/common.sh"

build_dir="${NEW_IME_ORT_ROOT}/build/host-macos-release"
out_dir="${NEW_IME_OUT_ROOT}/host"

run_build_py "${build_dir}" --build_shared_lib "$@"
"${SCRIPT_DIR}/package_outputs.sh" host "${build_dir}" "${out_dir}"
