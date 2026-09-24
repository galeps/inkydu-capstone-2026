"""
Inkydu signed-URL backend.

Holds ELEVENLABS_API_KEY server-side so it never ships inside the iOS app bundle
(anything embedded in a compiled app binary can be extracted). The iOS client only ever
receives a short-lived (~15 minute) signed WebSocket URL, never the permanent API key.

Run locally:
    cd backend
    python3 -m venv .venv && source .venv/bin/activate
    pip install -r requirements.txt
    export ELEVENLABS_API_KEY=...   # already in your shell per the task's setup
    export ELEVENLABS_AGENT_ID=agent_7401kzg76kqzerxtye368ndspaw9
    uvicorn main:app --host 0.0.0.0 --port 8000
"""
import os

import httpx
from fastapi import FastAPI, HTTPException
from fastapi.responses import JSONResponse

app = FastAPI(title="Inkydu Backend")

ELEVENLABS_BASE_URL = "https://api.elevenlabs.io"


def _get_api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        # Never expose *why* in detail to a client — this message only ever reaches
        # server logs / a developer, not the child-facing app.
        raise HTTPException(status_code=500, detail="Server is not configured")
    return key


def _get_agent_id() -> str:
    agent_id = os.environ.get("ELEVENLABS_AGENT_ID")
    if not agent_id:
        raise HTTPException(status_code=500, detail="Server is not configured")
    return agent_id


@app.get("/health")
async def health() -> JSONResponse:
    return JSONResponse({"status": "ok"})


@app.get("/api/elevenlabs/signed-url")
async def get_signed_url() -> JSONResponse:
    """Returns only a short-lived signed WebSocket URL — never the permanent key."""
    api_key = _get_api_key()
    agent_id = _get_agent_id()

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{ELEVENLABS_BASE_URL}/v1/convai/conversation/get-signed-url",
                params={"agent_id": agent_id},
                headers={"xi-api-key": api_key},
            )
    except httpx.RequestError:
        # No upstream error detail (HTTP codes, JSON bodies, provider names) ever
        # reaches the client — the iOS app treats any non-200 here as "network
        # unavailable" and falls back to the child-friendly local behavior.
        raise HTTPException(status_code=502, detail="Upstream unavailable")

    if response.status_code != 200:
        raise HTTPException(status_code=502, detail="Upstream unavailable")

    signed_url = response.json().get("signed_url")
    if not signed_url:
        raise HTTPException(status_code=502, detail="Upstream unavailable")

    return JSONResponse({"signed_url": signed_url})
