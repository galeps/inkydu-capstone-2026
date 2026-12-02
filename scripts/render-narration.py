#!/usr/bin/env python3
"""
Pre-renders every child-facing line of narration as expressive ElevenLabs audio.

Every line Inkydu ever speaks comes from either InkyduEngine's fixed approved-line
template library (invariant 1 — no freeform generation ever reaches the child) or a
story JSON's own fixed narration/interaction text. Both are finite and enumerable ahead
of time, so instead of live-synthesizing speech at runtime, every possible line is
rendered once here and bundled as an audio asset. NarrationManager.swift looks up a
bundled file by hashing whatever text it's about to speak (same hash scheme as
`audio_key` below); if nothing matches — e.g. a line added since the last render pass —
it falls back to live on-device synthesis rather than stalling (invariant 5).

Usage:
    ELEVENLABS_API_KEY=... python3 scripts/render-narration.py

Re-run any time template or story content changes — already-rendered files (by hash)
are skipped, so this only pays for genuinely new/changed lines.
"""
import hashlib
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import argparse
import shutil
from story_content import story_packs

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENGINE_DIR = os.path.join(REPO_ROOT, "InkyduEngine")
OUT_DIR = os.path.join(REPO_ROOT, "Inkydu", "NarrationAudio")

# Sarah - Mature, Reassuring, Confident: a licensed premade ElevenLabs library voice
# matching CLAUDE.md's "calm teacher voice" description. Never point this at a cloned
# voice of a real identifiable person (see project decision — right-of-publicity risk).
VOICE_ID = "EXAVITQu4vr4xnSDxMaL"


def export_engine_texts():
    """Dumps every ApprovedLine's exact text from InkyduEngine via the
    ExportTemplateManifest tool, run inside the same swift:6.0 container as
    scripts/test-engine.sh — no local Swift toolchain required."""
    command = (["swift", "run", "--package-path", ENGINE_DIR, "ExportTemplateManifest"]
               if shutil.which("swift") else [
            "docker", "run", "--rm",
            "-v", f"{ENGINE_DIR}:/pkg",
            "-w", "/pkg",
            "swift:6.0",
            "swift", "run", "ExportTemplateManifest",
        ])
    result = subprocess.run(
        command,
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(result.stdout)


def collect_story_texts():
    texts = set()
    for _, data in story_packs():
        for page in data["pages"]:
            narration = page.get("narration")
            if narration:
                texts.add(narration.strip())

            interaction = page.get("interaction")
            if not interaction:
                continue
            for field in ("prompt", "hint", "answerReveal"):
                value = interaction.get(field)
                if value:
                    texts.add(value.strip())
    return texts


def audio_key(text: str) -> str:
    return hashlib.sha256(text.strip().encode("utf-8")).hexdigest()[:20]


def render(api_key: str, text: str) -> bool:
    key = audio_key(text)
    out_path = os.path.join(OUT_DIR, f"{key}.mp3")
    if os.path.exists(out_path):
        print(f"skip (exists): {key}", flush=True)
        return True

    body = json.dumps({
        "text": text,
        "model_id": "eleven_multilingual_v2",
        "voice_settings": {
            # Lower stability + style exaggeration = varied, emotive intonation
            # instead of flat/one-note delivery.
            "stability": 0.35,
            "similarity_boost": 0.75,
            "style": 0.45,
            "use_speaker_boost": True,
        },
    }).encode("utf-8")

    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE_ID}",
        data=body,
        method="POST",
        headers={
            "xi-api-key": api_key,
            "Content-Type": "application/json",
            "Accept": "audio/mpeg",
        },
    )

    last_err = None
    for attempt in range(1, 4):
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                audio = resp.read()
            temporary = out_path + ".tmp"
            with open(temporary, "wb") as f:
                f.write(audio)
            os.replace(temporary, out_path)
            print(f"saved: {key} ({len(audio)} bytes) <- {text[:50]!r}", flush=True)
            return True
        except urllib.error.HTTPError as e:
            last_err = e.read().decode("utf-8", errors="replace")
        except Exception as e:
            last_err = str(e)
        print(f"attempt {attempt} failed for {key}: {last_err[:200]}", flush=True)
        time.sleep(2)

    print(f"FAILED: {key} <- {text[:50]!r}: {last_err}", flush=True)
    return False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="List missing recordings without calling ElevenLabs")
    args = parser.parse_args()
    texts = set(export_engine_texts()) | collect_story_texts()
    texts.discard("")
    if args.check:
        missing = [text for text in sorted(texts) if not os.path.exists(os.path.join(OUT_DIR, f"{audio_key(text)}.mp3"))]
        for text in missing:
            print(f"MISSING AUDIO: {audio_key(text)} {text}")
        print(f"{len(texts) - len(missing)}/{len(texts)} lines have recordings")
        return 1 if missing else 0
    api_key = os.environ.get("ELEVENLABS_API_KEY")
    if not api_key:
        print("ELEVENLABS_API_KEY is not set", file=sys.stderr)
        sys.exit(1)

    os.makedirs(OUT_DIR, exist_ok=True)

    sorted_texts = sorted(texts)
    print(f"{len(sorted_texts)} unique lines to render", flush=True)

    failures = 0
    for i, text in enumerate(sorted_texts):
        if not render(api_key, text):
            failures += 1
        if (i + 1) % 20 == 0:
            print(f"--- progress: {i + 1}/{len(sorted_texts)} ---", flush=True)

    print("done", flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main() or 0)
