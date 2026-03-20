#!/usr/bin/env bash
set -euo pipefail

if command -v apple-native-transcribe >/dev/null 2>&1; then
  command -v apple-native-transcribe
  exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash "${SCRIPT_DIR}/install-system-wide.sh" "$@"
