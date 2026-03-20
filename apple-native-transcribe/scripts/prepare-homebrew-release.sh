#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
FORMULA_DIR="${REPO_ROOT}/Formula"
INSTALL_NAME="apple-native-transcribe"

usage() {
  cat <<'EOF'
Usage:
  bash ./apple-native-transcribe/scripts/prepare-homebrew-release.sh \
    --version 0.1.0 \
    --github-owner your-user \
    --github-repo your-repo \
    [--output-dir ./dist]
EOF
}

VERSION=""
GITHUB_OWNER=""
GITHUB_REPO=""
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
    --github-owner)
      shift
      if [[ $# -eq 0 ]]; then
        echo "error: missing value for --github-owner" >&2
        exit 64
      fi
      GITHUB_OWNER="$1"
      ;;
    --github-repo)
      shift
      if [[ $# -eq 0 ]]; then
        echo "error: missing value for --github-repo" >&2
        exit 64
      fi
      GITHUB_REPO="$1"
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

if [[ -z "${VERSION}" || -z "${GITHUB_OWNER}" || -z "${GITHUB_REPO}" ]]; then
  usage >&2
  exit 64
fi

ARCHIVE_PATH="$("${SCRIPT_DIR}/build-release-archive.sh" --version "${VERSION}" --output-dir "${OUTPUT_DIR}")"
SHA256="$(shasum -a 256 "${ARCHIVE_PATH}" | awk '{print $1}')"
ARCHIVE_NAME="$(basename "${ARCHIVE_PATH}")"
URL="https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}/releases/download/v${VERSION}/${ARCHIVE_NAME}"

mkdir -p "${FORMULA_DIR}"
FORMULA_PATH="${FORMULA_DIR}/apple-native-transcribe.rb"

cat > "${FORMULA_PATH}" <<EOF
class AppleNativeTranscribe < Formula
  desc "Native macOS 26+ transcription via Apple's SpeechAnalyzer"
  homepage "https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}"
  url "${URL}"
  sha256 "${SHA256}"
  version "${VERSION}"

  depends_on macos: :tahoe
  depends_on arch: :arm64

  def install
    bin.install "${INSTALL_NAME}"
  end

  test do
    assert_match "Usage:", shell_output("#{bin}/${INSTALL_NAME} --help")
  end
end
EOF

echo "Wrote ${ARCHIVE_PATH}"
echo "Wrote ${ARCHIVE_PATH}.sha256"
echo "Wrote ${FORMULA_PATH}"
