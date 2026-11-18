# Inkydu backend

This FastAPI service keeps `ELEVENLABS_API_KEY` on the server and issues signed
WebSocket URLs to adult-provisioned classroom installations. It never receives child
speech, names, or transcripts. No backend or private agent has been deployed from this
workspace.

## Authentication flow

1. An administrator runs `python manage.py enroll` on the backend host. It prints a
   cryptographically random, single-use setup code, valid for 15 minutes.
2. The adult opens **My Library → Classroom connection** in the app, enters the HTTPS
   server address and code, and connects the device.
3. `POST /api/auth/enroll` atomically redeems the code and returns a unique installation
   credential and random device ID. The credential expires after 90 days. It is stored
   in the app's device-only, unlocked-only Keychain. No child account is created.
4. `POST /api/auth/session` authenticates the installation credential and issues a
   five-minute access token. The app caches access tokens only in memory.
5. `GET /api/elevenlabs/signed-url` requires that access token. Installation credentials
   cannot call this endpoint directly. The provider key remains server-side.

All credential values have 256 bits of randomness; only SHA-256 hashes are stored in
SQLite. The database stores installation authorization and short-lived rate counters,
not child activity or speech. There are no public administrator endpoints. Legacy
`INKYDU_BACKEND_ACCESS_TOKEN` credentials are no longer accepted.

Run `python manage.py revoke DEVICE_ID` on the host to delete a device and invalidate
its Inkydu sessions. The app displays the ID on its connection sheet. Revocation cannot
cancel an already issued ElevenLabs URL or an already connected provider conversation;
those require provider-side termination or expiry. Removing a connection in the app
only removes the local credential; the administrator should also revoke its ID.

Rate limits are shared by all workers using this database: enrollment 30 attempts/minute
globally; session issuance 10/device/minute and 120/minute globally; signed URLs
12/device/minute and 240/minute globally. Limits return 429 with `Retry-After: 60`.
Sessions expire after five minutes, credentials after 90 days, and enrollment after 15
minutes. Expired rows are pruned during authentication operations. A 401 on URL fetch
allows one session renewal; 429 and other failures use the app's local fallback.
All HTTP responses use `Cache-Control: no-store`; the client rejects redirects and uses
an ephemeral URLSession without a cookie store or response cache.

## Local verification

```sh
python3 -m venv .venv
source .venv/bin/activate
pip install -r backend/requirements.txt
python -m unittest discover -s backend -v
```

Tests use temporary databases and mocked provider responses. No live provider account
is contacted. `/health` is a public liveness check; it does not prove credentials or the
provider are configured.

## Deploying a classroom backend

Set these through your hosting platform's server-side secret/environment management:

- `ELEVENLABS_API_KEY`: a restricted provider key; never put it in Xcode or the app.
- `ELEVENLABS_AGENT_ID`: your private agent ID.
- `INKYDU_AUTH_DB`: an absolute path on a private persistent volume, e.g.
  `/data/auth.sqlite3`. An absent database setting fails closed.

`.env.example` is a reference; the server does not load it automatically. Keep database
and setup-code output out of source control, request-body logs, analytics, and CI logs.
Deliver setup codes to adults through your existing secure administrative channel.

Build the included Dockerfile from `backend/`. Mount `/data` as a persistent volume
owned by the container's `appuser` (directory mode 0700), set the provider variables,
and put the service behind your host's HTTPS proxy. The container runs as an unprivileged
user, without HTTP access logs. Restrict administrative access to the host and database.
At the proxy, cap request body size and connection concurrency, rate-limit unauthenticated
traffic, disable request/authorization/body logging, and terminate TLS. The built-in
counters protect provider issuance; they are not a volumetric denial-of-service service.

SQLite supports multiple workers on **one host with one shared local database**. Do not
run independent databases per replica or put SQLite on a network filesystem. A multi-host
rollout requires migrating credential and rate state to a shared transactional service.
Back up the database privately; losing it requires device re-enrollment.

Use a separate private agent with authentication enabled (`enable_auth: true`), disable
recording/transcript retention in the provider account, and verify its actual processing
and deletion behavior. Existing public-demo settings were not changed. Release builds
always request signed URLs; an unconfigured release installation continues with local
narration and approved template fallback. Debug builds retain the public demo only when
no classroom connection is enrolled. Enrollment takes effect on the next conversation.

Production hosting, provider credentials and retention review, real-device enrollment,
and owner acceptance remain required. This is installation authorization for the
classroom app, not an adult identity provider or proof of privacy compliance.

References: [ElevenLabs agent authentication](https://elevenlabs.io/docs/eleven-agents/customization/authentication),
[Apple Keychain accessibility](https://developer.apple.com/documentation/security/ksecattraccessiblewhenunlockedthisdeviceonly).
