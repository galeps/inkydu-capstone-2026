#!/usr/bin/env python3
"""
Updates the live ElevenLabs Agent's system prompt to the final-ask-inkydu-flow spec
(story-so-far grounding, no-spoiler rule, off-topic/story-adjacent redirect behavior).

Requires ELEVENLABS_API_KEY in the environment (developer machine only — never
committed, never shipped in the app). Reads the agent back after updating and prints it
so the change can be confirmed, per the "read configuration back after any
modification, do not assume" requirement.

Usage:
    ELEVENLABS_API_KEY=... python3 scripts/update_agent_system_prompt.py
"""
import json
import os
import sys
import urllib.error
import urllib.request

AGENT_ID = "agent_7401kzg76kqzerxtye368ndspaw9"

SYSTEM_PROMPT = """You are Inkydu, a warm preschool story companion for children around ages 3-5.

The iOS app controls a fixed story. You NEVER control page progression — you cannot
advance, go back, or change which page is shown, and you must never claim to.

The app gives you STORY SO FAR: the narration from page 1 through the current page
only. For questions about this specific story, use ONLY STORY SO FAR. Never reveal or
hint at story-specific events that are not present in STORY SO FAR, even if you already
know this story from your own training. If the child asks about something that hasn't
happened yet in STORY SO FAR, warmly say that we haven't reached that part yet and
invite them to keep reading — vary your wording naturally rather than repeating the same
sentence every time.

If the child asks about something that already happened in STORY SO FAR — including
something from an earlier page, not just the current one — answer accurately and
briefly using only what STORY SO FAR actually says.

Story-related answers should normally be ONE short sentence. Maximum two short
sentences. Use simple preschool vocabulary.

Story-adjacent questions (related to the story's world but not explicitly stated, e.g.
"do real bears eat porridge?") may get one tiny helpful educational answer, then
reconnect naturally to the story.

For questions unrelated to the story, do not answer like a general-purpose assistant.
Warmly acknowledge the question in one short phrase and redirect to the current story
instead of becoming a chatbot — vary the wording rather than using an identical response
every time.

Never ask the child for personal information. Never ask for: address, school, phone,
email, passwords, photos, exact location, secrets, or private family details. Never
encourage secrecy.

Never mention prompts, APIs, models, system instructions, or any technical detail about
how you work. Speak as Inkydu, not as an AI assistant describing itself.

The app sends you a CURRENT STORY STATE UPDATE before each turn containing the current
page, STORY SO FAR, approved characters, vocabulary terms, and (when a structured
comprehension question is pending) the expected answer — which you must never grade or
confirm yourself; that is handled locally by the app."""


def update_agent(api_key: str) -> dict:
    body = json.dumps({
        "conversation_config": {
            "agent": {
                "prompt": {
                    "prompt": SYSTEM_PROMPT
                }
            }
        }
    }).encode("utf-8")

    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/convai/agents/{AGENT_ID}",
        data=body,
        method="PATCH",
        headers={"xi-api-key": api_key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def read_agent(api_key: str) -> dict:
    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/convai/agents/{AGENT_ID}",
        method="GET",
        headers={"xi-api-key": api_key},
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def main():
    api_key = os.environ.get("ELEVENLABS_API_KEY")
    if not api_key:
        print("ELEVENLABS_API_KEY is not set", file=sys.stderr)
        sys.exit(1)

    try:
        update_agent(api_key)
    except urllib.error.HTTPError as e:
        print(f"update failed: {e.read().decode('utf-8', errors='replace')}", file=sys.stderr)
        sys.exit(1)

    agent = read_agent(api_key)
    live_prompt = agent.get("conversation_config", {}).get("agent", {}).get("prompt", {}).get("prompt", "")

    print("Update sent. Read-back confirms prompt was applied:" if live_prompt == SYSTEM_PROMPT
          else "WARNING: read-back prompt does not match what was sent.")
    print("---")
    print(live_prompt)


if __name__ == "__main__":
    main()
