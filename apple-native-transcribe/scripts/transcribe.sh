#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PACKAGE_DIR="${REPO_ROOT}/playground/macos-transcribe"
BINARY_PATH="${PACKAGE_DIR}/.build/debug/macos-transcribe"

source "${SCRIPT_DIR}/lib/platform.sh"
require_macos_26

run_swift_build() {
  local build_log
  build_log="$(mktemp)"
  if ! swift build --package-path "${PACKAGE_DIR}" >"${build_log}" 2>&1; then
    cat "${build_log}" >&2
    rm -f "${build_log}"
    return 1
  fi
  rm -f "${build_log}"
}

if [[ ! -x "${BINARY_PATH}" ]] || [[ -n "$(find "${PACKAGE_DIR}/Package.swift" "${PACKAGE_DIR}/Sources" "${PACKAGE_DIR}/Tests" -newer "${BINARY_PATH}" -print -quit 2>/dev/null)" ]]; then
  run_swift_build
fi

exec "${BINARY_PATH}" "$@"
