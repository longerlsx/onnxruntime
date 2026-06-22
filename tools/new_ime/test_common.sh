#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

FAKE_PYTHON="${TMP_DIR}/python3"
CAPTURE="${TMP_DIR}/args.txt"
cat > "${FAKE_PYTHON}" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == "-c" ]]; then
  exit 0
fi
if [[ "${1:-}" == "-S" ]]; then
  shift
fi
printf '%s\n' "$@" > "${NEW_IME_ARG_CAPTURE}"
EOF
chmod +x "${FAKE_PYTHON}"

export NEW_IME_PYTHON_BIN="${FAKE_PYTHON}"
export NEW_IME_ARG_CAPTURE="${CAPTURE}"
export NEW_IME_BUILD_CONFIG=MinSizeRel
export NEW_IME_ORT_SIZE_PRESET=bert
export NEW_IME_ORT_ENABLE_LTO=1
export NEW_IME_CMAKE_DEPS_MIRROR_DIR="${TMP_DIR}/cmake-mirror"

source "${SCRIPT_DIR}/common.sh"

run_build_py "${TMP_DIR}/build" --build_shared_lib

grep -qx -- "--include_ops_by_config" "${CAPTURE}"
grep -qx -- "${SCRIPT_DIR}/bert_required_operators.config" "${CAPTURE}"
grep -qx -- "--disable_ml_ops" "${CAPTURE}"
grep -qx -- "--disable_contrib_ops" "${CAPTURE}"
grep -qx -- "--disable_types" "${CAPTURE}"
grep -qx -- "optional" "${CAPTURE}"
grep -qx -- "sparsetensor" "${CAPTURE}"
grep -qx -- "float8" "${CAPTURE}"
grep -qx -- "float4" "${CAPTURE}"
grep -qx -- "--enable_lto" "${CAPTURE}"
grep -qx -- "--cmake_deps_mirror_dir" "${CAPTURE}"
grep -qx -- "${TMP_DIR}/cmake-mirror" "${CAPTURE}"
grep -qx -- "--build_shared_lib" "${CAPTURE}"

export NEW_IME_PYTHON_SKIP_SITE=0
: > "${CAPTURE}"

run_build_py "${TMP_DIR}/build-no-skip-site" --build_shared_lib

grep -qx -- "--include_ops_by_config" "${CAPTURE}"
grep -qx -- "--build_shared_lib" "${CAPTURE}"

echo "ok"
