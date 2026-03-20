#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PACKAGE_DIR="${REPO_ROOT}/playground/macos-transcribe"
PRODUCT_NAME="macos-transcribe"
INSTALL_NAME="apple-native-transcribe"

# Guard packaging against unsupported hosts before invoking SwiftPM.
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
  bash ./apple-native-transcribe/scripts/build-release-archive.sh --version 0.1.0 [--output-dir ./dist]
EOF
}

VERSION=""
OUTPUT_DIR="${REPO_ROOT}/dist"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)
      shift
      if [[ $# -eq 0 ]]; then
        echo "error: missing value for --version" >&2
        exit 64
      fi
      VERSION="$1"
      ;;
    --output-dir)
      shift
      if [[ $# -eq 0 ]]; then
        echo "error: missing value for --output-dir" >&2
        exit 64
      fi
      OUTPUT_DIR="$1"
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

if [[ -z "${VERSION}" ]]; then
  echo "error: --version is required" >&2
  exit 64
fi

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

mkdir -p "${OUTPUT_DIR}"
STAGING_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

cp "${BINARY_PATH}" "${STAGING_DIR}/${INSTALL_NAME}"
chmod 0755 "${STAGING_DIR}/${INSTALL_NAME}"

ARCHIVE_BASENAME="${INSTALL_NAME}-${VERSION}-macos-arm64.tar.gz"
ARCHIVE_PATH="${OUTPUT_DIR}/${ARCHIVE_BASENAME}"
(
  cd "${STAGING_DIR}"
  tar -czf "${ARCHIVE_PATH}" "${INSTALL_NAME}"
)

SHA256_PATH="${ARCHIVE_PATH}.sha256"
shasum -a 256 "${ARCHIVE_PATH}" | awk '{print $1}' > "${SHA256_PATH}"

echo "${ARCHIVE_PATH}"
