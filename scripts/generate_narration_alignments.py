#!/usr/bin/env python3
"""
Generates real word-level timing metadata for pre-rendered Sarah narration, using
ElevenLabs' Forced Alignment API against the actual bundled audio + its exact source
text. This is real measured timing, not estimated from character/word count or a
speaking-rate guess.

Usage:
    ELEVENLABS_API_KEY=... python3 scripts/generate_narration_alignments.py

Re-run any time narration audio changes — already-aligned pages (by output path) are
skipped, so this only pays for genuinely new/changed lines.

Output: Inkydu/NarrationTimings/<story>_page<N>.json, each an array of
{"word": ..., "start": ..., "end": ...} — bundled as a local resource, read at runtime
by ReadAlongTextView. Runtime highlighting never calls ElevenLabs; only this
development-time script does.
"""
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
import argparse
import re
from story_content import story_packs

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(REPO_ROOT, "Inkydu", "NarrationAudio")
OUT_DIR = os.path.join(REPO_ROOT, "Inkydu", "NarrationTimings")

# Discover every story pack. Only actual page narration receives word alignment.


def audio_key(text: str) -> str:
    return hashlib.sha256(text.strip().encode("utf-8")).hexdigest()[:20]


def collect_pages(available_only=False):
    pages = []
    for manifest, data in story_packs(available_only=available_only):
        story_id = manifest["id"]
        for page in data["pages"]:
            narration = page.get("narration")
            if narration:
                pages.append((story_id, page["page_id"], narration.strip()))
    return pages


def align(api_key: str, audio_path: str, text: str) -> dict:
    boundary = uuid.uuid4().hex
    with open(audio_path, "rb") as f:
        audio_bytes = f.read()

    parts = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="text"\r\n\r\n{text}\r\n'.encode(),
        f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="audio.mp3"\r\n'
        f'Content-Type: audio/mpeg\r\n\r\n'.encode(),
        audio_bytes,
        f"\r\n--{boundary}--\r\n".encode(),
    ]
    body = b"".join(parts)

    req = urllib.request.Request(
        "https://api.elevenlabs.io/v1/forced-alignment",
        data=body,
        method="POST",
        headers={
            "xi-api-key": api_key,
            "Content-Type": f"multipart/form-data; boundary={boundary}",
        },
    )

    last_err = None
    for attempt in range(1, 4):
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            last_err = e.read().decode("utf-8", errors="replace")
        except Exception as e:
            last_err = str(e)
        time.sleep(2)
    raise RuntimeError(f"alignment failed after retries: {last_err}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Report missing alignment without network calls")
    parser.add_argument("--available-only", action="store_true", help="Only enabled story packs")
    parser.add_argument("--force", action="store_true", help="Regenerate existing timings")
    args = parser.parse_args()
    pages = collect_pages(available_only=args.available_only)
    if args.check:
        missing = []
        for story, page, text in pages:
            try:
                with open(os.path.join(OUT_DIR, f"{story}_page{page}.json")) as timing_file:
                    words = json.load(timing_file)
                normalize = lambda value: re.findall(r"\w+", value.casefold())
                if normalize(" ".join(word["word"] for word in words)) != normalize(text):
                    missing.append((story, page))
            except (OSError, ValueError, KeyError, TypeError):
                missing.append((story, page))
        for story, page in missing:
            print(f"MISSING ALIGNMENT: {story} page {page}")
        print(f"{len(pages) - len(missing)}/{len(pages)} pages have alignment")
        return 1 if missing else 0
    api_key = os.environ.get("ELEVENLABS_API_KEY")
    if not api_key:
        print("ELEVENLABS_API_KEY is not set", file=sys.stderr)
        sys.exit(1)

    os.makedirs(OUT_DIR, exist_ok=True)

    print(f"{len(pages)} pages to align", flush=True)
    failures = 0

    for i, (story_id, page_id, text) in enumerate(pages):
        out_path = os.path.join(OUT_DIR, f"{story_id}_page{page_id}.json")
        fingerprint_path = out_path + ".source.json"
        audio_path = os.path.join(AUDIO_DIR, f"{audio_key(text)}.mp3")
        fingerprint = {
            "text_sha256": hashlib.sha256(text.encode()).hexdigest(),
            "audio_sha256": hashlib.sha256(open(audio_path, "rb").read()).hexdigest()
                if os.path.exists(audio_path) else None,
        }
        unchanged = False
        if os.path.exists(fingerprint_path):
            with open(fingerprint_path) as source_file:
                unchanged = json.load(source_file) == fingerprint
        if os.path.exists(out_path) and not args.force and unchanged:
            print(f"skip (exists): {out_path}", flush=True)
            continue

        key = audio_key(text)
        audio_path = os.path.join(AUDIO_DIR, f"{key}.mp3")
        if not os.path.exists(audio_path):
            print(f"MISSING AUDIO for {story_id} page {page_id} (hash {key}) — skipping", flush=True)
            failures += 1
            continue

        try:
            result = align(api_key, audio_path, text)
        except RuntimeError as e:
            print(f"FAILED {story_id} page {page_id}: {e}", flush=True)
            failures += 1
            continue

        words = [
            {"word": w["text"], "start": w["start"], "end": w["end"]}
            for w in result.get("words", [])
            if w["text"].strip()
        ]
        if not words or any(w["start"] < 0 or w["end"] < w["start"] for w in words):
            print(f"INVALID ALIGNMENT: {story_id} page {page_id}", flush=True)
            failures += 1
            continue

        with open(out_path, "w") as f:
            json.dump(words, f, indent=2)
        with open(fingerprint_path, "w") as f:
            json.dump(fingerprint, f, indent=2)

        print(f"saved: {out_path} ({len(words)} words)", flush=True)

        if (i + 1) % 10 == 0:
            print(f"--- progress: {i + 1}/{len(pages)} ---", flush=True)

    print("done", flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main() or 0)
