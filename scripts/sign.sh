#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="dist/Hacker News.app"
args=()
if [[ -n "${SIGNING_KEYCHAIN:-}" ]]; then
  args+=(--keychain "$SIGNING_KEYCHAIN")
fi
codesign --force --options runtime --timestamp --sign "${SIGNING_IDENTITY:-Developer ID Application}" "${args[@]}" "$app"
codesign --verify --deep --strict --verbose=2 "$app"
