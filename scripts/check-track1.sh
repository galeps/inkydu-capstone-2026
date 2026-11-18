#!/usr/bin/env bash
# Local Track 1 verification. Does not push, publish, or contact a live voice agent.
set -euo pipefail
cd "$(dirname "$0")/.."
results_dir=$(mktemp -d "${TMPDIR:-/tmp}/inkydu-track1.XXXXXX")
export INKYDU_TEST_RESULT_PATH="$results_dir/InkyduTests.xcresult"
printf 'Track 1 results: %s\n' "$results_dir"
bash scripts/test-engine.sh
python3 scripts/audit-content.py
python3 scripts/generate_narration_alignments.py --check --available-only
swift run --package-path InkyduEngine ExportTemplateManifest --audit > "$results_dir/template-audit.json"
python3 - "$results_dir/template-audit.json" <<'PY'
import json, sys
buckets = json.load(open(sys.argv[1]))
assert buckets and all(bucket['count'] >= 3 for bucket in buckets), 'Thin template bucket'
print(f"Template audit: {len(buckets)} populated buckets, all with at least three variants")
PY
bash scripts/test-ios.sh "$@"
printf 'Local Track 1 checks passed. Results: %s\n' "$results_dir"
