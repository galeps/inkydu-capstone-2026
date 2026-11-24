#!/bin/bash
# Read-only local asset/readiness checks. Does not publish, sign, render paid audio,
# alter provider settings, or replace physical-device acceptance.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -ne 1 ]]; then
  echo "Usage: bash scripts/check-track2.sh /path/to/Inkydu.app-or.xcarchive" >&2
  exit 2
fi
python3 scripts/audit-content.py
python3 scripts/generate_narration_alignments.py --check --available-only
swift scripts/audit-assets.swift
python3 scripts/audit-privacy.py "$1"
echo "Local Track 2 resource checks passed. See docs/TRACK2_STATUS.md for remaining account/device acceptance."
