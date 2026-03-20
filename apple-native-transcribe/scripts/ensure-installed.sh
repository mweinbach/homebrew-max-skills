#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/platform.sh"

require_macos_26

if command -v apple-native-transcribe >/dev/null 2>&1; then
  command -v apple-native-transcribe
  exit 0
fi

if command -v brew >/dev/null 2>&1; then
  if brew install mweinbach/max-skills/apple-native-transcribe; then
    if command -v apple-native-transcribe >/dev/null 2>&1; then
      command -v apple-native-transcribe
      exit 0
    fi

    HOMEBREW_BIN_PATH="$(brew --prefix)/bin/apple-native-transcribe"
    if [[ -x "${HOMEBREW_BIN_PATH}" ]]; then
      echo "${HOMEBREW_BIN_PATH}"
      exit 0
    fi
  fi

  echo "warning: Homebrew install failed; falling back to a repo-local install." >&2
fi

exec bash "${SCRIPT_DIR}/install-system-wide.sh" "$@"
