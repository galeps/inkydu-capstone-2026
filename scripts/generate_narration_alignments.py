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
import mimetypes
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(REPO_ROOT, "Inkydu", "NarrationAudio")
OUT_DIR = os.path.join(REPO_ROOT, "Inkydu", "NarrationTimings")

# The three stories in this demo release — page narration only (the text actually
# read aloud and highlighted while a page displays), not every possible template/
# feedback line.
STORY_FILES = ["story.json", "story2.json", "story7.json"]


def audio_key(text: str) -> str:
    return hashlib.sha256(text.strip().encode("utf-8")).hexdigest()[:20]


def collect_pages():
    pages = []
    for filename in STORY_FILES:
        story_id = os.path.splitext(filename)[0]
        path = os.path.join(REPO_ROOT, "Inkydu", filename)
        with open(path) as f:
            data = json.load(f)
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
    api_key = os.environ.get("ELEVENLABS_API_KEY")
    if not api_key:
        print("ELEVENLABS_API_KEY is not set", file=sys.stderr)
        sys.exit(1)

    os.makedirs(OUT_DIR, exist_ok=True)

    pages = collect_pages()
    print(f"{len(pages)} pages to align", flush=True)

    for i, (story_id, page_id, text) in enumerate(pages):
        out_path = os.path.join(OUT_DIR, f"{story_id}_page{page_id}.json")
        if os.path.exists(out_path):
            print(f"skip (exists): {out_path}", flush=True)
            continue

        key = audio_key(text)
        audio_path = os.path.join(AUDIO_DIR, f"{key}.mp3")
        if not os.path.exists(audio_path):
            print(f"MISSING AUDIO for {story_id} page {page_id} (hash {key}) — skipping", flush=True)
            continue

        try:
            result = align(api_key, audio_path, text)
        except RuntimeError as e:
            print(f"FAILED {story_id} page {page_id}: {e}", flush=True)
            continue

        words = [
            {"word": w["text"], "start": w["start"], "end": w["end"]}
            for w in result.get("words", [])
            if w["text"].strip()
        ]

        with open(out_path, "w") as f:
            json.dump(words, f, indent=2)

        print(f"saved: {out_path} ({len(words)} words)", flush=True)

        if (i + 1) % 10 == 0:
            print(f"--- progress: {i + 1}/{len(pages)} ---", flush=True)

    print("done", flush=True)


if __name__ == "__main__":
    main()
