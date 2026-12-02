#!/usr/bin/env python3
"""Capture actual Debug app UI without audio/network activity; no scaling or artwork changes."""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parent.parent
DEVICES = {"iphone": "2996E9C1-0B1F-4329-8353-F0BC1E412B79",
           "ipad": "BA14109B-E708-4066-9361-307BE31401A6"}
SIZES = {"iphone": {(1320, 2868), (2868, 1320)},
         "ipad": {(2064, 2752), (2752, 2064)}}


def run(*args, **kwargs):
    return subprocess.check_output(args, text=True, **kwargs).strip()


def dimensions(path):
    lines = run("sips", "-g", "pixelWidth", "-g", "pixelHeight", str(path)).splitlines()
    return tuple(int(line.split(":")[-1]) for line in lines if "pixel" in line)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", required=True, type=Path, help="Built Debug Inkydu.app")
    parser.add_argument("--output", type=Path, default=ROOT / "docs/screenshots/store")
    parser.add_argument("--devices", nargs="+", choices=DEVICES, default=list(DEVICES))
    parser.add_argument("--iphone", default=DEVICES["iphone"])
    parser.add_argument("--ipad", default=DEVICES["ipad"])
    parser.add_argument("--accessibility", action="store_true", help="Layout review at AX5; not Store uploads")
    parser.add_argument("--scenes", nargs="+", choices=["library", "read-along", "bunnyfield", "mountain-music", "find-oinky"],
                        help="Capture only selected scenes into a separate output directory")
    args = parser.parse_args()
    info = plistlib.loads((args.app / "Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != "com.inkydu.app":
        parser.error("Expected the Inkydu app bundle")
    # Preview hooks are deliberately absent from Release. Confirm the supplied
    # executable actually contains the Debug hook before launching any app.
    executable = args.app / info["CFBundleExecutable"]
    if b"INKYDU_PREVIEW_STORY" not in executable.read_bytes() and not any(
            b"INKYDU_PREVIEW_STORY" in path.read_bytes() for path in args.app.glob("*.dylib")):
        parser.error("Supply a Debug build with the no-audio preview hook")
    args.output.mkdir(parents=True, exist_ok=True)
    captures = [("01-library", "library", None, None, False),
                ("02-read-along", None, "story2", "2", False)]
    if args.accessibility:
        captures += [("03-find-oinky", None, "story", "8", True)]
    else:
        captures += [("03-bunnyfield", None, "story", "8", False),
                     ("04-mountain-music", None, "story7", "10", False),
                     ("05-find-oinky", None, "story", "8", True)]
    if args.scenes:
        captures = [capture for capture in captures if capture[0].split("-", 1)[1] in args.scenes]
        if not captures:
            parser.error("No matching scenes for this capture mode")
    records = []
    for device in args.devices:
        device_id = getattr(args, device)
        run("xcrun", "simctl", "bootstatus", device_id, "-b")
        run("xcrun", "simctl", "install", device_id, str(args.app))
        old_size = run("xcrun", "simctl", "ui", device_id, "content_size")
        try:
            run("xcrun", "simctl", "ui", device_id, "content_size",
                "accessibility-extra-extra-extra-large" if args.accessibility else "large")
            for name, stage, story, page, hunt in captures:
                env = {key: value for key, value in os.environ.items()
                       if not key.startswith("SIMCTL_CHILD_INKYDU_PREVIEW_")}
                env.update({"SIMCTL_CHILD_INKYDU_PREVIEW_STAGE": stage or "",
                            "SIMCTL_CHILD_INKYDU_PREVIEW_STORY": story or "",
                            "SIMCTL_CHILD_INKYDU_PREVIEW_PAGE": page or "",
                            "SIMCTL_CHILD_INKYDU_PREVIEW_HUNT": "1" if hunt else "0"})
                run("xcrun", "simctl", "launch", "--terminate-running-process", device_id,
                    "com.inkydu.app", env=env)
                time.sleep(3)  # Allow the requested orientation and SwiftUI layout to settle.
                output = args.output / f"{device}-{name}.png"
                with tempfile.TemporaryDirectory(prefix="inkydu-capture-") as temp:
                    raw = Path(temp) / "capture.png"
                    run("xcrun", "simctl", "io", device_id, "screenshot", str(raw))
                    width, height = dimensions(raw)
                    if story and width < height:
                        run("sips", "-r", "270", str(raw), "--out", str(output))
                    else:
                        output.write_bytes(raw.read_bytes())
                size = dimensions(output)
                if size not in SIZES[device]:
                    raise ValueError(f"Unsupported {device} screenshot dimensions: {size}; use the documented simulators")
                records.append({"file": output.name, "pixels": size, "story": story,
                                "page": page, "huntHint": hunt, "simulatorID": device_id})
                print(f"Captured {output.name}: {size[0]}×{size[1]}", flush=True)
        finally:
            if old_size not in {"unknown", "unsupported"}:
                run("xcrun", "simctl", "ui", device_id, "content_size", old_size)
            subprocess.run(["xcrun", "simctl", "terminate", device_id, "com.inkydu.app"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    manifest = {"capturedUTC": datetime.now(timezone.utc).isoformat(),
                "commit": run("git", "rev-parse", "HEAD", cwd=ROOT),
                "sourceDirty": bool(run("git", "status", "--porcelain", cwd=ROOT)),
                "appVersion": info["CFBundleShortVersionString"],
                "build": info["CFBundleVersion"], "accessibilityReview": args.accessibility,
                "method": "Actual Debug UI; preview hooks suppress narration/microphone/network. Landscape rotation only; no resizing/cropping/compositing.",
                "captures": records}
    (args.output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()
