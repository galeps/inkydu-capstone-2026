#!/usr/bin/env bash
# Prefer native Swift; retain the official Swift 6.0 Docker path when unavailable.
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v swift >/dev/null 2>&1; then
  swift test --package-path InkyduEngine "$@"
else
  docker run --rm -v "$PWD:/repo" -w /repo/InkyduEngine swift:6.0 swift test "$@"
fi
