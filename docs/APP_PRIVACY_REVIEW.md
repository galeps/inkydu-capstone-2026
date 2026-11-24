# App privacy review — November 23, 2026

This is the technical inventory for the owner/reviewer to complete the Store privacy
answers. It is not a published privacy policy or a claim of regulatory approval.

| Data path | Current implementation | Evidence still needed before submission |
|---|---|---|
| Story narration, approved replies, navigation help | Bundled content or on-device TTS; no live reply generation | Confirm submitted build includes the intended recordings (44 approved lines still use local TTS). |
| Speech input | Microphone audio goes to ElevenLabs/LiveKit during scheduled questions and Ask Inkydu; transient text is classified locally | Current provider/subprocessor terms, actual retention/deletion settings, and their applicability to children. No child speech is needed to inspect settings. |
| Child identity/history | App does not request child names or save audio/transcripts/history | Check the final archive and live SDK/server configuration, including provider-side diagnostics. |
| Installation enrollment | Device-only Keychain credential; server stores revocable credential hashes, a device ID, sessions and rate-limit records | Identify the host/operator, server access logs, retention/backup/deletion policy, and whether device IDs are linked to an adult/classroom. |
| Advertising/analytics | No ad, attribution, or analytics integration is implemented | Recheck all dependencies and final network behavior; no tracking declaration is present. |

Use `python3 scripts/audit-privacy.py /path/to/Inkydu.app --json` on the built app,
and again on the **final signed .xcarchive**. The November 23 simulator bundle
contains five manifests: app, ElevenLabs, LiveKit, RustLiveKitFFI, LiveKitWebRTC.
SDK manifests declare system-boot-time and/or file-timestamp reasons. An empty SDK
collection array does not settle what the live service collects.

Apple defines collection in relation to off-device access beyond real-time request
processing. Therefore do not select "Data Not Collected" just because this app saves
no transcript. Resolve the provider retention question first; audio, user content,
identifiers, diagnostics, and their purposes/linkage must follow the actual deployment.
The historical August settings in `ELEVENLABS_PRIVACY_CONFIGURATION.md` are not a
current attestation; zero-retention compatibility was explicitly unresolved there.

Submission inputs still required from the owner:

- Current processing/retention evidence and privacy/legal review for the intended Kids use.
- Privacy policy and support URLs on an owner-controlled site, with operator/contact details.
- Final App Store Connect privacy answers, age/category/content-rights answers, and accessibility claims based on actual test results.
- Reviewer connection instructions using temporary, revocable review access. Never commit a real enrollment code or provider key.

No child data should be transmitted during this review. No account settings, hosting,
or production retention configuration were changed by the local Track 2 work.

References checked November 23, 2026:

- [Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
- [App Review Guidelines, including Kids Category and privacy](https://developer.apple.com/app-store/review/guidelines/)
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
