import os
import tempfile
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from unittest.mock import patch, AsyncMock

import httpx
from fastapi import HTTPException
from auth import authorize_session, bearer, database, digest, enroll, issue_enrollment, revoke, SESSION_SECONDS
from main import app, get_signed_url


class BackendTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.environment = patch.dict(os.environ, {
            "INKYDU_AUTH_DB": self.directory.name + "/auth.sqlite3",
            "ELEVENLABS_API_KEY": "server-secret", "ELEVENLABS_AGENT_ID": "test-agent",
        }, clear=True)
        self.environment.start()

    async def asyncTearDown(self):
        self.environment.stop()
        self.directory.cleanup()

    async def request(self, path, token=None, body=None):
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="https://test") as client:
            headers = {"Authorization": f"Bearer {token}"} if token else {}
            if body is not None or path.endswith("/session"):
                return await client.post(path, headers=headers, json=body)
            return await client.get(path, headers=headers)

    async def credentials(self):
        response = await self.request("/api/auth/enroll", body={"code": issue_enrollment()})
        self.assertEqual(response.status_code, 200)
        return response.json()

    async def session(self, credential):
        response = await self.request("/api/auth/session", token=credential)
        self.assertEqual(response.status_code, 200)
        return response.json()["access_token"]

    async def test_health_does_not_require_credentials(self):
        self.assertEqual((await self.request("/health")).status_code, 200)

    async def test_unconfigured_server_fails_closed(self):
        with patch.dict(os.environ, {}, clear=True):
            response = await self.request("/api/auth/enroll", body={"code": "a" * 43})
            self.assertEqual(response.status_code, 503)

    async def test_invalid_enrollment_input_is_not_reflected(self):
        code = "private-invalid-setup-code!"
        response = await self.request("/api/auth/enroll", body={"code": code})
        self.assertEqual(response.status_code, 422)
        self.assertNotIn(code, response.text)
        self.assertEqual(response.headers["cache-control"], "no-store")

    async def test_missing_wrong_and_legacy_tokens_cannot_mint_urls(self):
        with patch.dict(os.environ, {"INKYDU_BACKEND_ACCESS_TOKEN": "legacy-shared-token"}):
            for token in [None, "wrong", "legacy-shared-token", "x" * 43]:
                response = await self.request("/api/elevenlabs/signed-url", token)
                self.assertEqual(response.status_code, 401)
                self.assertEqual(response.headers["cache-control"], "no-store")
        with self.assertRaises(HTTPException):
            bearer("Bearer " + "ü" * 43)

    async def test_enrollment_single_use_expiry_and_no_plaintext_storage(self):
        code = issue_enrollment()
        response = await self.request("/api/auth/enroll", body={"code": code})
        self.assertEqual(response.status_code, 200)
        credential = response.json()["device_credential"]
        self.assertEqual((await self.request("/api/auth/enroll", body={"code": code})).status_code, 401)
        expired = issue_enrollment()
        with database() as db:
            db.execute("UPDATE enrollment SET expires = ? WHERE hash = ?", (int(time.time()) - 1, digest(expired)))
            stored = db.execute("SELECT hash FROM devices").fetchone()[0]
            self.assertNotEqual(stored, credential)
            self.assertEqual(stored, digest(credential))
        self.assertEqual((await self.request("/api/auth/enroll", body={"code": expired})).status_code, 401)
        with open(os.environ["INKYDU_AUTH_DB"], "rb") as file:
            data = file.read()
        self.assertNotIn(credential.encode(), data)
        self.assertNotIn(code.encode(), data)

    async def test_concurrent_enrollment_can_only_be_redeemed_once(self):
        code = issue_enrollment()
        def redeem():
            try:
                return enroll(code)
            except HTTPException as error:
                return error.status_code
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(lambda _: redeem(), range(2)))
        self.assertEqual(sum(isinstance(result, dict) for result in results), 1)
        self.assertIn(401, results)

    async def test_device_token_cannot_be_used_as_access_token_or_vice_versa(self):
        credentials = await self.credentials()
        access = await self.session(credentials["device_credential"])
        self.assertEqual((await self.request("/api/elevenlabs/signed-url", credentials["device_credential"])).status_code, 401)
        self.assertEqual((await self.request("/api/auth/session", access)).status_code, 401)

    async def test_revocation_invalidates_existing_sessions_and_device(self):
        credentials = await self.credentials()
        access = await self.session(credentials["device_credential"])
        self.assertTrue(revoke(credentials["device_id"]))
        self.assertEqual((await self.request("/api/elevenlabs/signed-url", access)).status_code, 401)
        self.assertEqual((await self.request("/api/auth/session", credentials["device_credential"])).status_code, 401)

    async def test_access_and_device_expiry(self):
        credentials = await self.credentials()
        access = await self.session(credentials["device_credential"])
        with patch("auth.time.time", return_value=time.time() + SESSION_SECONDS + 1):
            self.assertEqual((await self.request("/api/elevenlabs/signed-url", access)).status_code, 401)
        access = await self.session(credentials["device_credential"])
        with database() as db:
            db.execute("UPDATE devices SET expires = ?", (int(time.time()) - 1,))
        self.assertEqual((await self.request("/api/elevenlabs/signed-url", access)).status_code, 401)
        self.assertEqual((await self.request("/api/auth/session", credentials["device_credential"])).status_code, 401)

    async def test_rate_limits_recover_and_do_not_block_other_devices(self):
        first = await self.credentials()
        second = await self.credentials()
        for _ in range(10):
            await self.session(first["device_credential"])
        blocked = await self.request("/api/auth/session", first["device_credential"])
        self.assertEqual(blocked.status_code, 429)
        self.assertEqual(blocked.headers["retry-after"], "60")
        await self.session(second["device_credential"])
        with patch("auth.time.time", return_value=time.time() + 61):
            await self.session(first["device_credential"])

    async def test_global_enrollment_limit_bounds_untrusted_requests(self):
        for _ in range(30):
            self.assertEqual((await self.request("/api/auth/enroll", body={"code": "x" * 43})).status_code, 401)
        self.assertEqual((await self.request("/api/auth/enroll", body={"code": "x" * 43})).status_code, 429)

    async def test_signed_url_rate_limit_is_shared_across_sessions_for_one_device(self):
        credentials = await self.credentials()
        first = await self.session(credentials["device_credential"])
        second = await self.session(credentials["device_credential"])
        for _ in range(12):
            authorize_session("Bearer " + first)
        with self.assertRaises(HTTPException) as caught:
            authorize_session("Bearer " + second)
        self.assertEqual(caught.exception.status_code, 429)
        with patch("auth.time.time", return_value=time.time() + 61):
            authorize_session("Bearer " + second)

    async def test_provider_configuration_is_required_and_errors_are_generic(self):
        credentials = await self.credentials()
        access = await self.session(credentials["device_credential"])
        with patch.dict(os.environ, {"ELEVENLABS_API_KEY": ""}):
            response = await self.request("/api/elevenlabs/signed-url", access)
        self.assertEqual(response.status_code, 500)
        self.assertNotIn("ELEVENLABS", response.text)

    async def test_network_failure_is_sanitized(self):
        credentials = await self.credentials()
        access = await self.session(credentials["device_credential"])
        with patch("main.httpx.AsyncClient") as factory:
            factory.return_value.__aenter__.return_value.get = AsyncMock(
                side_effect=httpx.ConnectError("sensitive upstream detail"))
            with self.assertRaises(HTTPException) as caught:
                await get_signed_url(authorization="Bearer " + access)
        self.assertEqual(caught.exception.status_code, 502)
        self.assertEqual(caught.exception.detail, "Upstream unavailable")

    async def upstream(self, response):
        credentials = await self.credentials()
        access = await self.session(credentials["device_credential"])
        with patch("main.httpx.AsyncClient") as factory:
            factory.return_value.__aenter__.return_value.get = AsyncMock(return_value=response)
            return await get_signed_url(authorization="Bearer " + access)

    async def test_signed_url_is_returned_without_server_secret_and_not_cached(self):
        response = await self.upstream(httpx.Response(200, json={"signed_url": "wss://api.elevenlabs.io/v1/convai/conversation?token=test"}))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.headers["cache-control"], "no-store")
        self.assertNotIn(b"server-secret", response.body)

    async def test_malformed_upstream_and_untrusted_urls_are_sanitized(self):
        urls = ["https://api.elevenlabs.io/wrong", "wss://example.com/token",
                "wss://attacker@api.elevenlabs.io/v1/convai/conversation",
                "wss://api.elevenlabs.io:444/v1/convai/conversation",
                "wss://api.elevenlabs.io:bad/v1/convai/conversation",
                "wss://api.elevenlabs.io/wrong"]
        responses = [httpx.Response(200, content=b"not json"), httpx.Response(200, json=[]),
                     httpx.Response(429, json={"detail": "private upstream detail"})]
        responses += [httpx.Response(200, json={"signed_url": url}) for url in urls]
        for response in responses:
            with self.assertRaises(HTTPException) as caught:
                await self.upstream(response)
            self.assertEqual(caught.exception.status_code, 502)
            self.assertEqual(caught.exception.detail, "Upstream unavailable")
