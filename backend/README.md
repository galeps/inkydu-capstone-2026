# Inkydu Backend

A minimal FastAPI proxy with exactly one job: hold `ELEVENLABS_API_KEY` server-side and
hand the iOS app a short-lived signed WebSocket URL instead. The permanent API key never
ships inside the compiled iOS app — anything embedded in an app binary can be extracted
by anyone who downloads it.

## Endpoints

- `GET /health` — liveness check.
- `GET /api/elevenlabs/signed-url` — calls ElevenLabs' `get-signed-url` endpoint
  server-side and returns only `{"signed_url": "wss://..."}`. Never returns the API key,
  and never forwards upstream error details (HTTP codes, JSON bodies, provider names) to
  the caller — any failure surfaces as a generic 502, matching the app's "never show a
  raw error to a child" requirement.

## Run locally

```
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
export ELEVENLABS_API_KEY=...       # the key you already have
export ELEVENLABS_AGENT_ID=agent_7401kzg76kqzerxtye368ndspaw9
uvicorn main:app --host 0.0.0.0 --port 8000
```

`.env.example` documents the two required variables — copy it to `.env` for your own
local reference if you want, but `.env` is gitignored and this app reads real
environment variables directly (no `.env`-file-loading library is wired in on purpose,
to keep the dependency footprint minimal).

## Testing from a physical iPhone

The iOS app needs an HTTPS URL to reach this backend from a real device (Apple's App
Transport Security blocks plain HTTP by default, and disabling ATS globally is a real
security regression — don't do that). Two reasonable options, in order of preference:

1. **Deploy to a real HTTPS host** (Fly.io, Render, Railway, a small VPS with a real
   TLS cert, etc.) — the right answer once this moves past your own local testing.
2. **A development HTTPS tunnel** (e.g. `ngrok http 8000`) pointed at your local
   `uvicorn` process, for testing against your own iPhone over the internet without
   deploying anywhere yet.

Either way, set the resulting HTTPS base URL as `INKYDU_BACKEND_BASE_URL` in your local
Xcode scheme's environment variables (Product → Scheme → Edit Scheme → Run → Arguments),
not hardcoded in source — this keeps a developer's personal tunnel/LAN URL out of
committed code, the same way the ElevenLabs key itself is kept out of the app.

## Not done here

- No authentication in front of `/api/elevenlabs/signed-url` — anyone who can reach this
  server can mint a signed URL for your Agent. Fine for local/personal testing; add auth
  (e.g. a shared app-level token, or real user auth) before any wider distribution.
- No deployment config (Dockerfile, Procfile, etc.) — add one for whichever host you
  pick when you're ready to deploy past local testing.
