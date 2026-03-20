#!/usr/bin/env bash
set -euo pipefail

require_macos_26() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "error: apple-native-transcribe only supports macOS 26 or newer." >&2
    exit 1
  fi

  local major_version
  major_version="$(sw_vers -productVersion | awk -F. '{print $1}')"
  if [[ -z "${major_version}" || ! "${major_version}" =~ ^[0-9]+$ ]]; then
    echo "error: could not determine the current macOS version." >&2
    exit 1
  fi

  if (( major_version < 26 )); then
    echo "error: apple-native-transcribe requires macOS 26 or newer." >&2
    exit 1
  fi
}
