"""Private-agent signed URLs for adult-provisioned classroom installations.

See README.md for enrollment, revocation, hosting, and secret configuration.
"""
import os
from urllib.parse import urlparse

import httpx
from fastapi import FastAPI, HTTPException, Header
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool
from auth import authorize_session, create_session, enroll

app = FastAPI(title="Inkydu Backend")

ELEVENLABS_BASE_URL = "https://api.elevenlabs.io"


@app.exception_handler(RequestValidationError)
async def invalid_request(request, error):
    # Validation errors normally echo invalid input, which may be a setup secret.
    return JSONResponse({"detail": "Invalid request"}, status_code=422)


@app.middleware("http")
async def no_cache(request, call_next):
    response = await call_next(request)
    response.headers["Cache-Control"] = "no-store"
    response.headers["Pragma"] = "no-cache"
    return response


class EnrollmentRequest(BaseModel):
    code: str = Field(min_length=32, max_length=128, pattern=r"^[A-Za-z0-9_-]+$")


@app.post("/api/auth/enroll")
def enroll_device(body: EnrollmentRequest) -> dict:
    return enroll(body.code)


@app.post("/api/auth/session")
def start_session(authorization: str | None = Header(default=None)) -> dict:
    return create_session(authorization)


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
async def get_signed_url(authorization: str | None = Header(default=None)) -> JSONResponse:
    """Returns only a short-lived signed WebSocket URL — never the permanent key."""
    await run_in_threadpool(authorize_session, authorization)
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

    try:
        signed_url = response.json().get("signed_url")
        parsed = urlparse(signed_url) if isinstance(signed_url, str) else None
        valid = (parsed and parsed.scheme == "wss" and parsed.hostname == "api.elevenlabs.io"
                 and not parsed.username and not parsed.password and parsed.port in (None, 443)
                 and parsed.path == "/v1/convai/conversation" and not parsed.fragment)
    except (ValueError, AttributeError):
        valid = False
    if not valid:
        raise HTTPException(status_code=502, detail="Upstream unavailable")

    return JSONResponse({"signed_url": signed_url}, headers={"Cache-Control": "no-store"})
