> Historical design/snapshot: see [current release readiness](RELEASE_READINESS.md) and
> [story-pack format](STORY_PACK_FORMAT.md). Live agent answers described below have
> been replaced by locally selected approved templates; remote audio output is disabled.

# ElevenLabs Agent Configuration — Inkydu Story Companion

Verified live against the account tied to `ELEVENLABS_API_KEY` on 2026-08-08. Every
field below was set via a real `POST /v1/convai/agents/create` call and confirmed by
reading the agent back and successfully generating a signed URL for it — not guessed.

**The API key itself is never recorded here or anywhere in this repo.**

## Identity

- **Agent name:** `Inkydu Story Companion`
- **Agent ID:** `agent_7401kzg76kqzerxtye368ndspaw9`
- **Main branch ID:** `agtbrch_4701kzg76mbcff1ayjbe5rxe2dty`
- **Created:** 2026-08-08, via this work. Discovery step (`GET /v1/convai/agents`)
  confirmed zero pre-existing agents on this account, so this is a new agent, not a
  reused one.
- The Agent ID is configuration, not a secret — it's read by the backend
  (`backend/.env` → `ELEVENLABS_AGENT_ID`) and never needs to reach the iOS client
  directly (the client only ever receives a short-lived signed URL from the backend).

## Model

- **LLM:** `gpt-4o-mini`, accessed through ElevenLabs' native integration — no separate
  OpenAI API key is supplied or required by this app. Confirmed available for this
  account via `GET /v1/convai/llm/list` before selecting it (not assumed from the task
  prompt's suggestions).
- **Why this model:** of the confirmed-available low-latency tier
  (`gpt-4o-mini`, `gemini-2.0-flash-lite`, `claude-haiku-4-5`, etc.), `gpt-4o-mini` has
  the strongest track record for reliably following a strict behavioral system prompt
  (short replies, hard topic boundaries, no page-navigation authority) at low latency
  and low cost — matches the stated priorities (latency, instruction-following, cost)
  better than a larger/slower model, and this app needs boundary-following far more than
  creative reasoning depth.
- **Temperature:** `0.4` — low-moderate, favors consistent, on-brief, non-rambling
  replies over creative variation. Deliberately not a "large reasoning budget."

## Voice

- **Voice ID:** `EXAVITQu4vr4xnSDxMaL` ("Sarah — Mature, Reassuring, Confident")
- **Not a new/guessed voice.** This is the same voice already in use for all 361
  pre-rendered narration lines (`scripts/render-narration.py`), confirmed still valid
  via `GET /v1/voices/{id}` before reuse. Chosen originally to match CLAUDE.md's "calm
  teacher voice" description — reusing it here keeps the live Agent's voice consistent
  with the narration the child already hears on every page.
- **TTS model:** `eleven_flash_v2` (ElevenLabs' low-latency conversational TTS tier).
- **Stability:** `0.35` (matches the expressive, non-flat tuning already used for
  pre-rendered narration).

## ASR / turn-taking

- **ASR provider:** `scribe_realtime` (ElevenLabs' current recommended realtime ASR for
  Agents, confirmed via the create-agent schema's own documented default — not assumed).
- **ASR quality:** `high`.
- **Turn timeout:** `15` seconds (API-enforced range is 1-30s; well above the API
  default of 7s, deliberately patient — young children pause, hesitate, and take longer
  to answer than an adult conversational partner).
- **Turn eagerness:** `patient` (confirmed enum value: `patient` / `normal` / `eager`).
  Prevents the Agent from jumping in during a mid-sentence pause.

## System prompt

**Updated 2026-08-08 (final-ask-inkydu-flow) — APPLIED and confirmed live** via
`scripts/update_agent_system_prompt.py` (developer-provided `ELEVENLABS_API_KEY`, used
only in-memory for that one run — never committed or logged). The script re-reads the
agent back after updating and confirmed the live prompt matches exactly what was sent.
The PATCH endpoint/body shape (`PATCH /v1/convai/agents/{id}` with
`conversation_config.agent.prompt.prompt`) was verified against ElevenLabs' current API
reference before use, not guessed.

Also re-verified the rest of the live config in the same session (not assumed):
voice `EXAVITQu4vr4xnSDxMaL`, LLM `gpt-4o-mini`, ASR `scribe_realtime`, 15s turn
timeout, and — importantly — `platform_settings.auth.enable_auth` is still `false`,
which is required for the app's no-backend direct public-agent connection to keep
working. Nothing had drifted from what's documented below.

The new prompt adds explicit story-so-far grounding and a no-spoiler rule (task spec
§11/§12/§15) on top of the original behavioral contract: one-sentence replies by
default (max two), never claims to control story navigation, never invents plot or
characters, grounds story-question answers only in supplied STORY SO FAR context (not
just the current page), explicitly refuses to reveal events beyond STORY SO FAR even if
the underlying LLM already knows the story, gives one brief varied redirect for
off-topic questions, allows one tiny educational answer for story-adjacent questions,
and never solicits personal information or encourages secrecy. Full text is in
`scripts/update_agent_system_prompt.py`'s `SYSTEM_PROMPT` constant — not duplicated here
to avoid two sources of truth drifting apart; that script IS the source of truth for
what should be live.

## Story context injection

Per task spec §14/§15 — implemented via the SDK's dynamic-variables/context-update
mechanism (see `Inkydu/LiveConversation/ElevenLabsConversationProvider.swift`), sending
only: `story_title`, `story_id`, `page_number`, `current_narration`, `current_prompt`,
`approved_characters`, `vocabulary_terms`, `expected_answer`/`accepted_aliases` (when a
structured interaction is pending), and `interaction_mode`
(`free_story_question` / `scheduled_comprehension` / `story_comment`). No child personal
data is ever included.

## Decision: scheduled comprehension questions stay locally *graded* (task spec §18)

The Agent is never given authority to grade a structured comprehension answer or decide
`shouldAdvance` — that evaluation (does the child's answer match `expectedAnswer`/
`answerAliases`?) always stays on the deterministic `InkyduEngine` path. Rationale,
per the spec's own instruction ("Correctness > cleverness"): the ElevenLabs Swift SDK's
confirmed API surface (`Documentation/Usage.md`, verified live) exposes conversation
state, agent state, and a `$messages`/transcript stream, but does not document a
guaranteed, low-latency mechanism to gate the Agent's spoken response behind a
synchronous local-evaluation client tool call before it speaks. Building a race between
"local engine finishes grading" and "Agent already started speaking" would be exactly
the fragile architecture the spec explicitly warns against.

**Updated (2026-08-08, later same day):** this was originally read as "the Agent
connection is never opened for scheduled questions at all," with `MicManager`/on-device
speech recognition doing capture instead. That capture mechanism turned out to be the
actual, confirmed cause of spurious "I didn't hear you" failures and has been removed.
Scheduled questions now *also* open the same live ElevenLabs conversation as "Ask
Inkydu," but purely for speech capture: the session is torn down the instant a
transcript arrives, before the Agent can compose or speak a reply, and that transcript
is handed to the exact same local `InkyduEngine` grading path as before. The
never-grades-and-never-decides-`shouldAdvance` guarantee this decision exists to make is
unchanged; only the audio capture mechanism moved off on-device speech recognition.
See `StoryExperienceViewModel.beginListening(for:)`.
