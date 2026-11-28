# CreatorOS 1.0.0 release notes (planned)

**Publication status: NOT RELEASED.** No v1.0.0 tag, GitHub release, signed installer or public
download exists. These notes describe the intended 1.0.0 content and are not a download invitation.

## What 1.0.0 is planned to include

- Windows x64 per-user desktop workspace for media, local AI, agent workflows and human-approved
  publishing.
- Content-addressed media library with real ffprobe metadata, thumbnails, previews, proxies and
  five transcode profiles.
- Local Ollama model lab, routing profiles, resource governor and execution history; no cloud model
  dependency and no telemetry.
- Versioned agent registry, persistent task DAG, scoped memory and approval-bound tools.
- OAuth loopback account connection, encrypted credential vault and token lifecycle tracking.
- Per-destination publishing variants, validation, approval, scheduling, reconciliation and retry.
- Analytics backed by synced provider metrics, not synthetic charts.
- Dark and light themes on one design system.

## Security and release engineering

- Exact-publisher certificate check and RFC 3161 timestamp verification (`/tw`), fail-closed.
- App and NSIS uninstaller signed before packaging; outer installer signed after.
- ASAR integrity and Electron fuses (`RunAsNode` off, `NODE_OPTIONS` off, embedded ASAR integrity on,
  only-load-from-ASAR on); startup digest of the packaged backend.
- Hash-pinned Python runtime (schema v2), pinned Electron 45.4.1, 68-PE reconciliation and SBOMs.
- CI: backend/desktop tests, release policy, pinned Actions, gitleaks history scan and opt-in
  unsigned build with provenance/SBOM attestations.

## Install and prerequisites

- Windows 10/11 x64.
- FFmpeg/ffprobe is an external present-only prerequisite in the preferred route; install it under
  `<DATA_ROOT>\tools\ffmpeg\bin` or set `CREATOROS_FFMPEG_DIR`.
- Ollama is an official-source, consent-based download for local AI; model weights are separate.
- The installer is per-user under `%LOCALAPPDATA%\Programs\CreatorOS`.

## Verification (only for an actually published signed build)

```powershell
Get-FileHash .\CreatorOS-Setup-1.0.0.exe -Algorithm SHA256
Get-AuthenticodeSignature .\CreatorOS-Setup-1.0.0.exe | Format-List *
```

Compare the hash with the release's `RELEASE_CHECKSUMS.txt`; confirm the signer subject and an
RFC 3161 timestamp. Do not install if the hash or signature differs.

## Known limitations at this checkpoint

- The accepted 0.8.0 installer and CI audit artifact are unsigned.
- No CA-issued certificate, clean SAC-on acceptance or independent 1.0.0 review exists.
- SmartScreen/SAC behaviour is unproven; no "no warning" promise is made.
- FFmpeg and Ollama redistribution rights are not approved; the external routes are the default.
- Live social publishing requires the user's own approved apps/accounts and was not exercised
  against a real audience.

## Do not publish

Publishing these notes without the signed artifact, clean-machine evidence and independent review
would misrepresent the release state. The verdict remains **NOT READY**.
