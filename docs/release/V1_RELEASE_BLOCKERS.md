# v1.0.0 release blockers

**Status: NOT READY.** No v1.0.0 tag, installer or GitHub release has been published.  
**Audit date:** 2026-11-27

**Baseline:** `0.8.0`; accepted Wave 5 candidate at final HEAD `386d322` (installer built at `35924e5`) on `release/v1.0.0-readiness` (PR #7, merged as `ca01305`). Wave 6 remediation is in draft PR #8 at `670ff48` (latest code commit).
`main` is at `ca01305` (`0.8.0`), the squash merge of PR #7.

This file records what prevents a truthful v1.0.0 release. A blocker is not closed by changing a
document, disabling a gate or shipping an unsigned installer as if it were signed.

The authoritative pass/blocked/not-run matrix is `V1_RELEASE_GATE_MATRIX.md`; this document keeps
 the evidence and owner actions behind each blocker. The consolidated final procedure and owner
 checklist are in `FINAL_RELEASE_OPERATIONS.md`; the executable clean-machine procedure is
 `FINAL_ACCEPTANCE_RUNBOOK.md`.

## 1. Mandatory gates

| Gate | Status | Evidence | Owner action |
| --- | --- | --- | --- |
| Publicly trusted code-signing certificate issued to the publisher | **BLOCKED** | No CA-issued code-signing certificate with a private key in `CurrentUser\My` or `LocalMachine\My`; no certificate thumbprint is configured. `scripts\sign-release.ps1 -Check` reports no signing certificate. PFX/CSC_LINK is rejected by the release build. | Order an IV/OV code-signing certificate from a public CA; complete identity verification in the publisher's legal name; receive the hardware token or cloud-HSM credential; import/activate it in the store and record the exact certificate subject and thumbprint. See `CERTIFICATE_PROCUREMENT.md`; the one-page owner checklist is `OWNER_CERTIFICATE_ACTION.md`. |
| RFC 3161 timestamp from a public TSA | **BLOCKED** | Depends on a real certificate and HTTPS TSA egress. The release build is fail-closed: `electron-builder.yml` and `sign-release.ps1` use HTTPS `/tr` with SHA-256, and the builder's HTTP default is removed. This environment blocks 443; the loopback relay passed a local TLS upstream test, but the public DigiCert TSA has not been exercised end-to-end. | Sign with `/tr` and `/td SHA256` on a network permitting the TSA; verify the token/chain with `/tw` after the certificate is available. |
| Clean Windows 11 x64 machine with Smart App Control **enforced** | **BLOCKED** | Audit machine is Windows 11 build 26300 with `VerifiedAndReputablePolicyState = 0` (SAC off). No Hyper-V, VirtualBox, QEMU or VMware VM is installed. `scripts\capture-security-state.ps1` reports `sac off (raw 0)`, `clean_install=false`, and three unreadable fields; `scripts\build-sac-evidence.ps1` refuses this machine (6 unmet preconditions, including `sac.enforced`, `windows.clean_install` and `installer.signature_status NotSigned`) and writes no acceptable evidence. | Provide a clean Windows 11 x64 VM or physical machine with SAC on (fresh install, no developer tools), install the downloaded signed artifact, run the first-run flow, and record the evidence JSON consumed by `scripts\release-gate.ps1 -Stage Release`. |
| Installer actually downloaded from the published release and hash matched | **BLOCKED** | There is no published v1.0.0 release. The only local installer is the unsigned 0.8.0 build. | Publish only after the earlier gates pass; then download the attached asset on a second machine and compare SHA-256. |
| Independent security review | **BLOCKED** | A08 report is preserved at `docs/release/evidence/A08-final-security-review-8849c34.md`; verdict **NOT APPROVED**, 13 findings. `A08_FINDINGS_DISPOSITION.md` records the committed fixes through `670ff48` and open items, but the report predates them and no independent re-review has occurred. | Commission an independent re-review of the exact final commit and CA-signed artifact; resolve or accept every finding in writing. |
| Signed installer attached to the GitHub release | **BLOCKED** | No signed v1.0.0 installer exists. | Build, sign, verify, attach the exact signed bytes, and publish `SHA256SUMS.txt`. |
| SBOM for the released artifact | **PASS for the Wave 5 0.8.0 candidate; NOT RUN for 1.0.0** | `scripts/generate_sbom.py` produces deterministic CycloneDX documents: 48 source components, 3 prerequisites, and 51 artifact components read from `releases\0.8.0\win-unpacked\resources\backend` (33 Python; 0/0 payload-vs-SBOM discrepancies; tree `0475d2b1…`; runtime manifest `e6b25a84…`; installer `a45ffb1e…`). No v1.0.0 artifact exists. Two unbound source/prerequisites SBOMs left from 2026-11-26 were quarantined under `D:\P\wave5\quarantine\releases-1.0.0`; they are not evidence of a v1.0.0 build. | On the release commit and signed payload run the artifact profile with `--artifact` and `--payload releases\1.0.0\win-unpacked\resources\backend`, review it, and attach it. |
| Installer-inclusive PE inventory | **PASS (0.8.0 baseline); NOT RUN on a signed candidate** | `scripts\audit-installer-pes.ps1` extracted the accepted installer and classified all 68 PEs: 44 valid vendor signatures, 24 unsigned (installer, app, uninstaller + 21 vendor/NSIS files), 0 unexpected files; report `docs/release/evidence/A08-68-pe-inventory-0.8.0.json`. | Re-run with `-RequireReleaseReady` on the signed candidate; the release gate refuses a missing or stale report. |
| Secret scan | **PASS (tracked text)** | `scripts\release-gate.ps1 -Stage Source` finds no private keys, GitHub tokens, AWS keys or literal signing passwords in tracked non-test text files. | Re-run on the release commit; also scan the built artifact and logs. |
| CI green on the release commit | **PASS at `670ff48` (Wave 6 unsigned audit tree)** | GitHub Actions run `46187421347` at `670ff48`: backend, desktop, release-security policy, unsigned build, 68-PE reconciliation, artifact upload and both attestations SUCCESS. Local Wave 6 regression is 1,926 passed / 9 skipped / 0 failed (backend 1,693 / 9 skipped; desktop 233). | Re-run the full workflow on the signed final commit and require it before merge. |
| CI provenance and SBOM attestations | **PASS for the unsigned audit artifact; NOT a signed release** | Artifact `CreatorOS-Setup-0.8.0.exe` SHA-256 `4641ee50ef154edee66a493f8dd984be674db51e150e4ea6974584d0d04efb48`; provenance attestation `73529845`, CycloneDX SBOM attestation `73529851`, both bound to run `46187421347` and git commit `670ff48`. | Reproduce and verify both attestations for the exact signed release artifact; they do not replace Authenticode or timestamping. |
| Branch protection / required checks | **PASS (last verified 2026-11-25; not rechecked at `35924e5`)** | `gh api` showed `strict: true`, no force pushes, and required contexts `Backend tests (Windows)` and `Desktop checks (Windows)`. | Recheck immediately before merge; keep the checks required and do not bypass them. |

## 2. Product-completeness blockers

These are independent of signing and would still block a truthful v1.0.0 installer:

### 2.1 FFmpeg GPLv3 redistribution

The current FFmpeg 9.1 essentials build is GPLv3 and unsigned. It statically links `libx264`, which
the product uses. Bundling it in an Apache-2.0 installer without corresponding source and notices
would misrepresent the licence. An LGPL build is not a drop-in replacement because it omits
`libx264`.

**Owner/legal action:** choose one:

1. ship the GPLv3 build with complete corresponding source, build scripts, written offer and notices;
2. fund an approved LGPL-compatible build and change the encoder path;
3. obtain a written distribution approval that covers the exact binary; or
4. **preferred proposed route:** do not bundle FFmpeg; require the user to obtain the pinned GPL build
   and verify its size/SHA-256 locally. See `EXTERNAL_COMPONENTS_FINAL.md`. This avoids conveying the
   GPL binary, but the owner must still approve the distribution posture and user instructions.

Until the owner decides, the dependency manifest records `Redistribution status: Blocked for bundling`.
The proposed route does not change that value, because it does not bundle the component.

### 2.2 Offline prerequisite handling: verified on request, not automated

The official Ollama `0.40.18` installer was downloaded and verified:

- 1,953,587,080 bytes;
- SHA-256 `AD2BB47AA969B21CF8DD81B2D9F9A6D5030270ED242EF55087118C37C510ACC2`;
- Authenticode `Valid`, signed by `Ollama Inc.`, DigiCert timestamp;
- silent install documented as `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-`.

**What now exists** (implemented and tested in this audit):

- `app/backend/src/creatoros/resources/prerequisites.v1.json` pins Ollama, FFmpeg and ffprobe as
  three separate components with exact sizes, SHA-256 digests, publisher subjects, consent
  requirements, an official https source URL and an explicit
  `redistribution.approved_for_bundling: false` for all three. The dead `install` blocks and
  `companion_filenames` are gone; acquisition is `official-download` (Ollama) or `local` (FFmpeg
  and ffprobe).
- `GET /setup/status` reports presence only (install path, bounded loopback probe, models, stat-only
  FFmpeg/ffprobe presence, disk free space and a real write test). It never executes a downloaded
  FFmpeg binary and never claims a file is verified.
- `POST /setup/prerequisites/{id}/verify` hashes a file the user already has and checks size,
  Authenticode status, publisher subject and RFC 3161 timestamp; `unknown` is never reported as pass.
- `POST /setup/prerequisites/{id}/consent` records the network-download consent that Ollama requires;
  the UI blocks the official download until it is recorded and completion audit metadata includes the
  recorded consents.
- `POST /setup/complete` records the decision (finished or skipped AI) in the database and the audit log.
- The first-run page shows those results, links to the official download, and lets the user finish or
  skip AI setup without a terminal.
- `scripts/release-gate.ps1` validates the JSON pins and their SHA-256 values directly; the Markdown
  `DEPENDENCY_MANIFEST.md` is no longer a second source of truth.

**What still does not exist:**

- The application does not download or execute a prerequisite; the user runs the vendor installer and
  keeps its elevated prompt. The wizard verifies, it does not install.
- It does not start Ollama, pull model weights, or choose a model on the user's behalf.
- The Ollama installer is not integrated into `CreatorOS-Setup-*.exe`; the payload strategy is still
  unresolved (see 2.3).
- No run on a clean machine exists, so the wizard's behaviour there is unverified.

**Owner action:** approve Ollama redistribution (including its bundled GPU runtime terms), decide the
installer size/payload strategy, and provide a clean machine for the wizard's acceptance run.

### 2.3 GitHub's 2 GiB per-asset limit conflicts with a single fully offline installer

GitHub's official documentation (verified 2026-11-25) states: up to **1,000 assets per release**,
**each file** must be under **2 GiB**, and there is **no limit on the total size** of a release. The
limit is therefore per asset, not on the sum. What matters is whether any single installer would
exceed 2 GiB, and the components already total more than that before NSIS overhead:

| Component | Bytes |
| --- | ---: |
| CreatorOS 0.8.0 installer (Wave 5 candidate, 2026-11-27) | 139,882,940 |
| Ollama 0.40.18 installer | 1,953,587,080 |
| FFmpeg + ffprobe 9.1 | 220,965,888 |
| **Total** | **2,314,435,908** |

That is about 2.15 GiB, **166,952,260 bytes (159.2 MiB) over** the 2,147,483,648-byte per-file
limit. The earlier 2,317,608,020 total was arithmetic error, and 2,314,441,488 used the superseded
installer; the owner decision does not change.
Compression may reduce it, but no compressed payload has been measured. A single `CreatorOS-Setup-1.0.0-x64.exe` containing all three
is therefore **not demonstrated to be publishable as one GitHub release asset**. Publishing them as
separate assets is within GitHub's limits (the Ollama installer alone is about 1.82 GiB), but it is
only lawful if the redistribution rights in §2.1–§2.2 are cleared, and it is no longer a single-file
install.

**Owner action:** choose an explicit distribution design: a compressed offline payload under 2 GiB
with measured evidence, separately approved prerequisite assets, or external hosting with a signed
manifest. Do not claim a single fully offline installer until its final byte size is measured.

### 2.4 The Wave 5 `SHA256SUMS.txt` is current; v0.8.0 still publishes no binaries

The 2026-11-27 Wave 5 rebuild replaced the stale local pair. `SHA256SUMS.txt` records
`a45ffb1e4e499a9c1ae055232774d339e8fe109f52717cf5b42befa7c66d7352` for the 139,882,940-byte
installer, the blockmap hash, and `artifact.manifest-scope` passes. The superseded
`d3a73f60…` bytes must not be reused.

The published GitHub release `v0.8.0` has **no binary assets** — it is a source release — so no
public download is affected. The stale file is a local build leftover and must not be reused. Do not
silently rewrite a published record: if a binary is ever attached to 0.8.0, publish a dated erratum
with both hashes rather than replacing the file without comment.

### 2.5 First-run setup defects found by independent QA

An adversarial pass over the setup code (read-only) found behaviours the tests do not cover. One is
fixed here; the rest are recorded so they are not mistaken for release-ready.

| Defect | Severity | Evidence | Status |
| --- | --- | --- | --- |
| Publisher check used substring containment: `CN=Ollama Inc. Support, O=Evil` matched `CN=Ollama Inc., O=Ollama Inc.` | High | `services\setup\verify.py:129` | **Fixed**: RDN-exact comparison with quoted-comma parsing; regression test added |
| `verified` was hard-coded `False` and verification results were not persisted, so "present but unchecked" was the only reachable state | High | `api\routes\setup.py`, `state.py` | **Fixed**: verification records persist in `app_setting` (`setup.verification`), status reports `verified` only when the record passed and its size/mtime fingerprint still matches, and the detail says it is a recorded verification, not a live re-hash |
| FFmpeg presence compared size only; an equal-size file with different bytes reported `ok` | High | `api\routes\setup.py` | **Fixed**: presence now says the size matches but integrity is unverified until `/verify`; only a recorded hash sets `verified` |
| Setup could be completed while a required check was `fail` (e.g. `media.ffmpeg`) | Medium | `api\routes\setup.py`, `Setup.tsx` | **Fixed**: `POST /setup/complete` returns 409 `REQUIRED_CHECKS_FAILING`; the UI shows the ids and requires an explicit *Complete anyway* that sends `override_required_checks: true`, recorded in state and audit metadata |
| Completion overwrote `completed_at`, dropped `notes` when omitted, and stored but never compared `version` | Medium | `state.py` | **Fixed**: completion is idempotent (first `completed_at` and `completed_version` preserved, notes kept unless replaced); status reports `version_changed` and a non-blocking `setup.version_changed` warning. Decision: the recorded completion is kept on upgrade and the wizard does not reopen |
| Any Ollama version (or a reachable remote endpoint) reported `ok`; the pinned version was never compared | Medium | `api\routes\setup.py`, `detection.py` | **Fixed**: the component detail and an `ai.ollama.version` check state whether the installed version matches the pin (warn, not a hard gate). A reachable remote endpoint is still reported as reachable, not installed |
| `ffprobe` was never verified and `companion_filenames` was dead config | Medium | `prerequisites.v1.json`, `verify.py` | **Fixed (D-7/D-13)**: ffprobe is its own pinned component with its own size/SHA-256; the media check fails if either binary is missing; detection is stat-only and verification runs only through `/verify` |
| Verify accepted any absolute path, with no timeout, cancellation or concurrency limit | Medium | `api\routes\setup.py`, `verify.py` | **Fixed**: symlink/reparse-point and non-regular targets are rejected with `VERIFY_*` 422 codes, files over 4 GiB are refused, runs are serialised and a 120 s deadline returns 504 without writing a record |
| `production-health.ps1` contained a literal 0x08 byte in the venv path, so post-uninstall checks aborted | High | `scripts\production-health.ps1:62` | **Fixed**: path restored, script parses |
| `current` is a size/mtime fingerprint, not a live hash: a same-size content swap with a forced-identical `st_mtime_ns` stays `verified` until the next `/verify` | Low (accepted) | `verify.py`, `state.py` | Accepted trade-off: status is a GET and must not re-hash 1.8 GiB. `/verify` always re-hashes; the UI says "recorded verification" |
| A refused or timed-out verification is not audited (no fingerprint exists and the exception rolls back) | Low | `api\routes\setup.py` | Open: would need an explicit commit before raising |
| A recorded failed verification does not carry the failing check ids; the UI must re-run Verify to show them | Low | `schemas\setup.py`, `verify.py` | Open: additive `failure_ids` field if operators need it |
| Fingerprint check and hash are not atomic (TOCTOU): the lock serialises verifies, not external writers | Low | `verify.py` | Accepted: hash is re-read by `/verify`; no privilege boundary is crossed |

### 2.6 Wave 5 engineering defects D-5..D-13

All nine are closed in code with regression tests. They do not close the owner gates in section 1.

| ID | Severity | Owner | Resolution | Test / gate |
| --- | --- | --- | --- | --- |
| D-5 | Medium | Release engineering | Removed the direct `package`/`package:dir` scripts; only `scripts/build-release.ps1` builds an installer. It writes `release-provenance.json` binding artifact, commit, payload tree, runtime manifest and all three SBOM hashes. | `test_release_provenance.py`; `artifact.build-provenance` |
| D-6 | Medium | Backend/release | Committed SHA-256/size manifest for 47 interpreter files; build refuses a non-Valid Python signature or a signer that is not the Python Software Foundation; payload `--strict-extras` rejects extra executables/DLLs. | `test_runtime_manifest.py`; `artifact.interpreter` |
| D-7 | Medium | Backend | `ffprobe.exe` is a separate pinned component; `detect_ffmpeg` is stat-only and never executes an unverified binary. | setup tests; `test_detection_does_not_execute_an_unverified_ffmpeg` |
| D-8 | Medium | Backend/UI | Ollama consent is a real endpoint, persisted in `setup.consent`, rendered as a checkbox, required before the download link, and included in completion audit metadata. | consent API/audit tests |
| D-9 | Low | Backend | Removed the dead `install` configuration from `prerequisites.v1.json`; the schema has no installer action. | manifest tests |
| D-10 | Low | Release engineering | `runtime-inventory.py` requires `--payload`; no `releases/0.8.0` or version default remains. | `test_runtime_inventory_errors.py` |
| D-11 | Low | Backend | A mid-walk `OSError` is wrapped in `InventoryError` and exits 2 without a traceback. | `test_runtime_inventory_errors.py` |
| D-12 | Low | Backend/UI | A required-FFmpeg failure names the exact expected path and official source; the override 409 repeats the media path and source. | setup verification tests |
| D-13 | Low | Backend | `prerequisites.v1.json` is the single source for FFmpeg/ffprobe size and SHA-256; setup, SBOM and deploy checks read it, and no second digest list is authoritative. | prerequisites/SBOM tests |

### 2.7 Version and release artifacts

The source is still `0.8.0`. No `1.0.0` version bump, release notes for 1.0.0, SBOM artifact, signed
build or tag exists. This is deliberate: releasing `1.0.0` without the gates above would be a
version-number claim, not a release. The tooling to produce the SBOM and to validate the prerequisite
manifest now exists; it is not a substitute for running it on the release commit and attaching the
result.

## 3. What was completed in this audit

- `docs/release/V1_RELEASE_BASELINE.md`: measured baseline of the 0.8.0 source and installer.
- `docs/release/CERTIFICATE_PROCUREMENT.md`: CA options, prices, hardware requirements and exact
  owner steps for a publisher in Algeria.
- `docs/release/DEPENDENCY_MANIFEST.md`: verified Ollama hash/signature, FFmpeg hashes and licence
  status, CPython signature.
- `scripts/release-gate.ps1`: fail-closed Source/Artifact/Release gate covering version consistency,
  docs, SBOM, tracked secrets, installer digest, manifest, Authenticode, RFC 3161 timestamp,
  publisher, clean SAC-on evidence, tag, CI, branch protection and the published asset digest.
- `app/backend/src/creatoros/resources/prerequisites.v1.json` plus `services/setup/` and the
  `/setup` routes: manifest validation, bounded presence detection, hash/Authenticode verification and
  recorded completion and persisted verification (42 setup backend tests).
- The first-run wizard (`app/desktop/src/pages/Setup.tsx`) and its typed API client, with 15 new
  desktop tests (223 total); it reports recorded verification, present-unverified, stale,
  verification-failed, missing and "could not check" as different states, and requires an explicit
  override when a required check fails.
- **Wave 2:** the setup truth model (persisted fingerprint, `verified` only while current, bounded
  verification, 409 completion gate, idempotent completion, upgrade notice), ADR-38, and the updated
  INSTALLATION/UPGRADING contracts. Twelve acceptance scenarios are recorded as **not run** in
  `docs/release/V1_ACCEPTANCE_MATRIX.md`.
- **Wave 2 release evidence:** `--artifact` SBOM binding, `artifact.sbom` and
  `artifact.manifest-scope` gates, an SBOM step in `build-release.ps1`, and the measured stale-0.8.0
  negative test (installer and blockmap both rejected).
- `docs/INSTALLATION.md` (updated for the first-run flow; it already satisfied the gate) and ADR-37,
  which records why the manifest ships in the package and why "unknown" never counts as a pass.
- `scripts/generate_sbom.py`, `app/backend/tests/test_release_sbom.py` and `docs/release/SBOM.md`:
  a deterministic CycloneDX 1.5 document built from real inputs, and a gate that rejects a shape-only
  or wrong-version SBOM.
- `scripts/release-gate.ps1`: the `release.sbom` gate now validates format, spec version, component
  fields, duplicate refs and the release version; new `release.prerequisites` and
  `release.prerequisites-hashes` gates validate the pinned manifest and cross-check the audit record.
- `scripts/capture-security-state.ps1` and `scripts/build-sac-evidence.ps1`, with `docs/evidence/SCHEMA.md`:
  a read-only collector (SAC, Defender, policy, certificates, clean-install heuristic) and a fail-closed
  assembler that refuses this machine rather than producing evidence it cannot support. Both were run
  here under Windows PowerShell 5.1; the assembler wrote an honest refusal and exited 1.
- Correction of the false statement that Smart App Control is on in the current build environment. The
  audit machine reports `VerifiedAndReputablePolicyState = 0` (off, build 26300); the stale
  `releases\0.8.0\SHA256SUMS.txt` comment claiming state 1 must not be carried into any new release.
- Current 0.8.0 artifact audited: `NotSigned`, no timestamp. It must not be attached to v1.0.0.

## 4. Verdict

**v1.0.0 NOT READY — CERTIFICATE, CLEAN SAC-ON TEST, FFmpeg LICENCE AND OFFLINE PAYLOAD ARE UNRESOLVED.**

The first hard blocker is certificate procurement: without a publicly trusted certificate issued in
the publisher's name, no amount of building can produce a signed installer that passes the mandatory
gate. The second is a clean SAC-enforced machine. Both require owner action outside this repository.

Do not publish an unsigned v1.0.0 installer, do not describe the 0.8.0 installer as v1.0.0, and do not
tag `v1.0.0` until `scripts\release-gate.ps1 -Stage Release` passes with real evidence.
