#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Select a simulator actually installed on this runner, rather than guessing a
# device name tied to one Xcode image. Explicit destination IDs also avoid ambiguity.
device_id=${INKYDU_SIMULATOR_ID:-$(xcrun simctl list devices available --json | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
phones = [(runtime, d["udid"]) for runtime, values in devices.items()
          if "iOS" in runtime for d in values
          if d["isAvailable"] and d["name"].startswith("iPhone")]
if not phones: sys.exit("No available iOS phone simulator")
print(sorted(phones)[-1][1])
')}
# Wait for the selected runtime to finish booting before XCTest launches its host.
xcrun simctl bootstatus "$device_id" -b
# Unique bundles allow repeated local runs. CI uses a fixed artifact location.
result_path=${INKYDU_TEST_RESULT_PATH:-${RUNNER_TEMP:-/private/tmp}/InkyduTests-$(date +%s).xcresult}
xcodebuild test \
  -project Inkydu.xcodeproj -scheme Inkydu \
  -destination "platform=iOS Simulator,id=$device_id" \
  -parallel-testing-enabled NO \
  -test-timeouts-enabled YES \
  -default-test-execution-time-allowance 30 \
  -maximum-test-execution-time-allowance 60 \
  -resultBundlePath "$result_path" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" "$@"
