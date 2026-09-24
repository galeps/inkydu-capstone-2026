#!/usr/bin/env bash
# Runs InkyduEngine's test suite inside the official swift:6.0 Docker image, so it can be
# verified on Linux without any local Swift toolchain (see CLAUDE.md's Linux workflow).
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm -v "$PWD/InkyduEngine:/pkg" -w /pkg swift:6.0 swift test
