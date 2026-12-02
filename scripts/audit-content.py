#!/usr/bin/env python3
"""Validate enabled story resources; --release also requires all template recordings."""
import argparse
import hashlib
import json
import math
import re
from story_content import APP_ROOT, story_packs


def art_exists(name):
    if (APP_ROOT / name).is_file():
        return True
    asset = APP_ROOT / "Assets.xcassets" / (name + ".imageset")
    metadata = asset / "Contents.json"
    if not metadata.exists():
        return False
    files = [image["filename"] for image in json.loads(metadata.read_text())["images"] if "filename" in image]
    return bool(files) and all((asset / name).is_file() for name in files)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true")
    args = parser.parse_args()
    errors = []
    enabled = pages = disabled = 0
    for manifest, story in story_packs():
        if not manifest["isAvailable"]:
            disabled += 1
            continue
        enabled += 1
        if not art_exists(manifest["coverImageName"]):
            errors.append(f"Missing cover: {manifest['id']}")
        for page in story["pages"]:
            pages += 1
            if not art_exists(page["imageName"]):
                errors.append(f"Missing art: {manifest['id']}/{page['page_id']}")
            key = hashlib.sha256(page["narration"].strip().encode()).hexdigest()[:20]
            if not (APP_ROOT / "NarrationAudio" / (key + ".mp3")).is_file():
                errors.append(f"Missing narration: {manifest['id']}/{page['page_id']}")
            timing = APP_ROOT / "NarrationTimings" / f"{manifest['id']}_page{page['page_id']}.json"
            if not timing.exists():
                errors.append(f"Missing timing: {timing.name}")
                continue
            previous = 0
            for word in json.loads(timing.read_text()):
                if not (math.isfinite(word["start"]) and math.isfinite(word["end"])
                        and previous <= word["start"] <= word["end"]):
                    errors.append(f"Invalid timing: {timing.name}")
                    break
                previous = word["end"]
    for source in APP_ROOT.rglob("*.swift"):
        if re.search(r"import Speech\b|SFSpeechRecognizer|SFSpeechAudioBufferRecognitionRequest", source.read_text()):
            errors.append(f"Competing Apple speech-recognition pipeline: {source.name}")
    pending = json.loads((APP_ROOT / "NarrationAudio/pending.json").read_text())
    unresolved = [entry for entry in pending if not (APP_ROOT / "NarrationAudio" / (entry["key"] + ".mp3")).exists()]
    print(f"{enabled} enabled packs, {pages} pages, {disabled} unfinished packs hidden, {len(unresolved)} template recordings pending")
    if args.release and unresolved:
        errors.append("Record pending approved lines with scripts/render-narration.py")
    for error in errors:
        print(error)
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
