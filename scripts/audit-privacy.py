#!/usr/bin/env python3
"""Inventory privacy manifests from an actual .app or .xcarchive, without asserting compliance."""
import argparse
import json
import plistlib
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    app = args.bundle
    if app.suffix == ".xcarchive":
        apps = list((app / "Products/Applications").glob("*.app"))
        if len(apps) != 1:
            parser.error("Expected exactly one app in the archive")
        app = apps[0]
    if not (app / "Info.plist").is_file():
        parser.error("Supply a built .app or .xcarchive")
    errors, manifests = [], []
    for path in sorted(app.rglob("PrivacyInfo.xcprivacy")):
        data = plistlib.loads(path.read_bytes())
        location = str(path.relative_to(app))
        manifests.append({"path": location, "declarations": data})
        if data.get("NSPrivacyTracking") or data.get("NSPrivacyTrackingDomains"):
            errors.append(f"Tracking declared in {location}")
        for entry in data.get("NSPrivacyAccessedAPITypes", []):
            if not entry.get("NSPrivacyAccessedAPITypeReasons"):
                errors.append(f"Missing required API reason in {location}")
    locations = [entry["path"] for entry in manifests]
    for required in ("PrivacyInfo.xcprivacy", "ElevenLabs_ElevenLabs.bundle/PrivacyInfo.xcprivacy",
                     "LiveKit_LiveKit.bundle/PrivacyInfo.xcprivacy",
                     "Frameworks/LiveKitWebRTC.framework/PrivacyInfo.xcprivacy",
                     "Frameworks/RustLiveKitFFI.framework/PrivacyInfo.xcprivacy"):
        if required not in locations:
            errors.append(f"Missing bundled privacy manifest: {required}")
    info = plistlib.loads((app / "Info.plist").read_bytes())
    if not info.get("NSMicrophoneUsageDescription"):
        errors.append("Missing microphone permission explanation")
    report = {"bundleID": info.get("CFBundleIdentifier"), "minimumOS": info.get("MinimumOSVersion"),
              "manifests": manifests, "errors": errors,
              "limit": "Manifest inventory only. Provider retention, collection disclosures, legal review, and final signed archive review remain required."}
    if args.json:
        print(json.dumps(report, indent=2, sort_keys=True))
    else:
        print(f"{len(manifests)} bundled privacy manifests; {len(errors)} structural issues")
        print("\n".join(errors))
        print(report["limit"])
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
