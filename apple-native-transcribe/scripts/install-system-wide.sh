#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PACKAGE_DIR="${REPO_ROOT}/playground/macos-transcribe"
PRODUCT_NAME="macos-transcribe"
INSTALL_NAME="apple-native-transcribe"

source "${SCRIPT_DIR}/lib/platform.sh"

run_swift_build() {
  local build_log
  build_log="$(mktemp)"
  if ! swift build --configuration release --package-path "${PACKAGE_DIR}" >"${build_log}" 2>&1; then
    cat "${build_log}" >&2
    rm -f "${build_log}"
    return 1
  fi
  rm -f "${build_log}"
}

usage() {
  cat <<'EOF'
Usage:
  bash ./apple-native-transcribe/scripts/install-system-wide.sh
  bash ./apple-native-transcribe/scripts/install-system-wide.sh --prefix /custom/prefix
EOF
}

PREFIX=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --prefix)
      shift
      if [[ $# -eq 0 ]]; then
        echo "error: missing value for --prefix" >&2
        exit 64
      fi
      PREFIX="$1"
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $1" >&2
      exit 64
      ;;
  esac
  shift
done

if [[ -z "${PREFIX}" ]]; then
  if command -v brew >/dev/null 2>&1; then
    PREFIX="$(brew --prefix)"
  elif [[ -w /opt/homebrew/bin ]]; then
    PREFIX="/opt/homebrew"
  elif [[ -w /usr/local/bin ]]; then
    PREFIX="/usr/local"
  else
    PREFIX="${HOME}/.local"
  fi
fi

TARGET_BIN_DIR="${PREFIX}/bin"
mkdir -p "${TARGET_BIN_DIR}"

require_macos_26
run_swift_build

BINARY_PATH="${PACKAGE_DIR}/.build/release/${PRODUCT_NAME}"
if [[ ! -x "${BINARY_PATH}" ]]; then
  BINARY_PATH="${PACKAGE_DIR}/.build/arm64-apple-macosx/release/${PRODUCT_NAME}"
fi

if [[ ! -x "${BINARY_PATH}" ]]; then
  echo "error: could not locate built binary for ${PRODUCT_NAME}" >&2
  exit 1
fi

install -m 0755 "${BINARY_PATH}" "${TARGET_BIN_DIR}/${INSTALL_NAME}"
echo "Installed ${INSTALL_NAME} to ${TARGET_BIN_DIR}/${INSTALL_NAME}"
