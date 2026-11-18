> Historical design/snapshot: see [current release readiness](RELEASE_READINESS.md) and
> [story-pack format](STORY_PACK_FORMAT.md). Live agent answers described below have
> been replaced by locally selected approved templates; remote audio output is disabled.

# ElevenLabs Privacy & Safety Configuration

Every value below was read back from the live agent (`agent_7401kzg76kqzerxtye368ndspaw9`)
after applying it via `PATCH /v1/convai/agents/{id}`, on 2026-08-08 — not assumed, not
"should be enabled," actually confirmed live.

**This document does not, and should not be read to, claim COPPA/FERPA/Head Start legal
compliance.** It describes what was technically configured and what could not be. Legal
review is still required before any claim of compliance is made — per the task's own
instruction, that determination is explicitly out of scope here.

## What ElevenLabs receives

- The child's spoken audio during an active "Ask Inkydu" conversation only (never
  during normal narration — the microphone is muted/inactive outside an explicit
  conversation turn; see `AudioConversationCoordinator`).
- Story context text: title, page number, current narration, current prompt, character
  names, vocabulary terms, and (when a comprehension question is pending) the expected
  answer/aliases — sent so the Agent can ground its replies, per
  `docs/ELEVENLABS_AGENT_CONFIG.md`. No child name, no device identifier, no location,
  and no other personal data is ever included in this context.

## What is disabled / minimized (confirmed live)

| Setting | Value | Meaning |
|---|---|---|
| `record_voice` | `false` | Voice recordings are not retained. |
| `retention_days` | `0` | No retention window — data is not kept. |
| `delete_transcript_and_pii` | `true` | Transcripts and detected PII are deleted. |
| `delete_audio` | `true` | Audio is deleted. |

## What could NOT be enabled, and why

- **`zero_retention_mode`: not enabled.** Attempting this returned a real, documented
  API rejection: *"This workspace is configured to use zero data retention, with which
  this LLM isn't compatible"* (`non_compliant_llm_cannot_be_used_in_hipaa_mode`).
  `gpt-4o-mini` — chosen for latency/instruction-following/cost, see
  `ELEVENLABS_AGENT_CONFIG.md` — is not on this workspace's zero-retention-compatible
  model list. The four settings above were applied instead as the strongest
  *compatible* combination. **If full zero-retention mode is a hard requirement,** the
  trade-off is switching to whichever LLM this workspace's zero-retention mode does
  support (not yet identified — would need its own verification pass), possibly at the
  cost of latency or instruction-following quality. Flagging this as a real, unresolved
  product decision rather than silently picking one side.
- **Local: no child transcript is ever logged or persisted by this app.**
  `ElevenLabsConversationProvider` deliberately does not subscribe to the SDK's
  `$messages`/transcript stream — the Agent needs the transcript to converse; this app
  does not need to see, log, or store it, matching invariant 3 (no child audio,
  transcripts, or voiceprints ever persisted, by this app, under any circumstance).

## Additional safety hardening applied (beyond what the task spec explicitly asked for)

Discovered while inspecting the agent's actual configuration: every content-safety
guardrail category (`sexual`, `violence`, `harassment`, `self_harm`, `profanity`,
`religion_or_politics`, `medical_and_legal_information`) was **disabled by default** on
agent creation, as was prompt-injection protection. Both are now enabled
(`threshold: low`, `trigger_action: end_call` — the conversation ends rather than
continuing if a guardrail trips). This is a real defense-in-depth layer on top of the
system prompt's own behavioral constraints, not a substitute for them.

## Still requires legal/privacy review before any wider deployment

- Whether this configuration, combined with the backend's current lack of
  authentication (see `backend/README.md`), is adequate for the product's actual
  regulatory posture (COPPA/FERPA or otherwise) given the answer to "who is the
  audience" from `docs/ELEVENLABS_INTEGRATION_AUDIT.md`'s own flagged discrepancy.
- Whether ElevenLabs' own data processing agreement/terms need review for this use case.
- Whether the zero-retention-mode trade-off above should be resolved by changing the LLM.
