"""Adult-provisioned installation credentials; never receives child identity or speech.

Only SHA-256 digests of high-entropy bearer credentials are stored. SQLite must be
on a private persistent volume shared by this service's workers (one host).
"""
import hashlib
import os
import secrets
import sqlite3
import time
from contextlib import contextmanager

from fastapi import HTTPException

SESSION_SECONDS = 300
DEVICE_SECONDS = 90 * 24 * 3600


def digest(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


@contextmanager
def database():
    path = os.environ.get("INKYDU_AUTH_DB")
    if not path:
        raise HTTPException(503, "Server is not configured")
    db = sqlite3.connect(path, timeout=10, isolation_level=None)
    try:
        db.execute("PRAGMA foreign_keys = ON")
        db.executescript("""
            CREATE TABLE IF NOT EXISTS enrollment (hash TEXT PRIMARY KEY, expires INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS devices (id TEXT PRIMARY KEY, hash TEXT UNIQUE NOT NULL,
                                               expires INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS sessions (hash TEXT PRIMARY KEY, device TEXT NOT NULL
                REFERENCES devices(id) ON DELETE CASCADE, expires INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS limits (key TEXT PRIMARY KEY, count INTEGER NOT NULL,
                                               expires INTEGER NOT NULL);
        """)
        db.execute("BEGIN IMMEDIATE")
        now = int(time.time())
        for table in ("enrollment", "sessions", "devices", "limits"):
            db.execute(f"DELETE FROM {table} WHERE expires <= ?", (now,))
        yield db
        db.commit()
    except Exception:
        if db.in_transaction:
            db.rollback()
        raise
    finally:
        db.close()


def bearer(authorization: str | None) -> str:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(401, "Unauthorized", headers={"WWW-Authenticate": "Bearer"})
    token = authorization[7:]
    if not 32 <= len(token) <= 128 or not token.isascii():
        raise HTTPException(401, "Unauthorized")
    return token


def throttle(key: str, maximum: int) -> None:
    now = int(time.time())
    # Counters expire within a minute. No IP addresses, child identity, or content.
    with database() as db:
        row = db.execute("SELECT count FROM limits WHERE key = ?", (key,)).fetchone()
        if row and row[0] >= maximum:
            raise HTTPException(429, "Try again later", headers={"Retry-After": "60"})
        db.execute("""INSERT INTO limits VALUES (?, 1, ?) ON CONFLICT(key)
                   DO UPDATE SET count = count + 1""", (key, now + 60))


def issue_enrollment() -> str:
    token = secrets.token_urlsafe(32)
    with database() as db:
        db.execute("INSERT INTO enrollment VALUES (?, ?)", (digest(token), int(time.time()) + 900))
    return token


def enroll(code: str) -> dict:
    throttle("enrollment", 30)
    with database() as db:
        result = db.execute("DELETE FROM enrollment WHERE hash = ?", (digest(code),))
        if result.rowcount != 1:
            raise HTTPException(401, "Invalid or expired setup code")
        token = secrets.token_urlsafe(32)
        device = secrets.token_hex(16)
        db.execute("INSERT INTO devices VALUES (?, ?, ?)",
                   (device, digest(token), int(time.time()) + DEVICE_SECONDS))
    return {"device_id": device, "device_credential": token, "expires_in": DEVICE_SECONDS}


def create_session(authorization: str | None) -> dict:
    token = bearer(authorization)
    throttle("session-global", 120)
    with database() as db:
        row = db.execute("SELECT id FROM devices WHERE hash = ?", (digest(token),)).fetchone()
        if not row:
            raise HTTPException(401, "Unauthorized")
        device = row[0]
    throttle("session:" + device, 10)
    with database() as db:
        # Recheck in the same transaction as issuance so revocation cannot race it.
        if not db.execute("SELECT 1 FROM devices WHERE id = ?", (device,)).fetchone():
            raise HTTPException(401, "Unauthorized")
        access = secrets.token_urlsafe(32)
        db.execute("INSERT INTO sessions VALUES (?, ?, ?)",
                   (digest(access), device, int(time.time()) + SESSION_SECONDS))
    return {"access_token": access, "token_type": "bearer", "expires_in": SESSION_SECONDS}


def authorize_session(authorization: str | None) -> None:
    token = bearer(authorization)
    with database() as db:
        row = db.execute("SELECT device FROM sessions WHERE hash = ?", (digest(token),)).fetchone()
        if not row:
            raise HTTPException(401, "Unauthorized")
    throttle("signed:" + row[0], 12)
    throttle("signed-global", 240)


def revoke(device: str) -> bool:
    with database() as db:
        return db.execute("DELETE FROM devices WHERE id = ?", (device,)).rowcount == 1
