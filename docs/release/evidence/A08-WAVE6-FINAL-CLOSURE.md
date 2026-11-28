# Wave 6 A08 closure report

**Date:** 2026-11-28

**Verdict:** **NOT APPROVED** - implementation and CI evidence are complete for the code-owned items, but an independent subagent review of `d7b0ca5` found two HIGH control defects (fixed in `2df1475`; focused re-review approved their closure), no signed artifact exists and the owner gates remain open.

**Code/test commit:** `1c3a3c0c1a6678e81c6d4d92f12659e08a74c7af` (reviewed security code through `7e0ee38`; `1c3a3c0` changes only CI secret-scan delivery; `670ff48e5970be08feb2952c60f6bb4f90c57eb1` is the last product-code build; `d7b0ca5` added the exact-publisher guard test and CI secret scan; `2df1475` closed two independent-review HIGH defects; `8c9158f` refuses untrusted certificate chains; `fe24ec3`/`a8fc13c` close focused-review F-01/F-02; `ea48fc0`/`7e0ee38` rebind the evidence hashes after redaction and were approved as a delta)

**Branch / PR:** `release/v1.0.0-readiness`, draft PR #8, base `ca01305`

**A08 report:** `docs/release/evidence/A08-final-security-review-8849c34.md` (audited `8849c34`; verdict NOT APPROVED; preserved verbatim).
**Attestation run:** `46187421347` - SUCCESS end to end.

This report does not overturn the independent A08 report and does not close any finding on the owner's behalf. It records what was fixed, what CI actually proved, and what remains blocked.

## 1. Disposition of all 13 findings

| ID | Disposition | Evidence | What still prevents closure |
| --- | --- | --- | --- |
| A08-01 | **Partially fixed** | `after-pack.cjs` flips numeric fuses and signs the packaged `CreatorOS.exe` before NSIS compression; electron-builder signs the generated uninstaller; `audit-installer-pes.ps1` extracts the outer installer, `app-64.7z` and `$R0`, checks the embedded app hash and enumerates 68 PEs; the release build requires all three first-party images to be valid, timestamped CreatorOS signatures. | No CA-signed artifact exists, so pre-packaging signatures have not been exercised with production identity; independent extraction review is required. |
| A08-02 | **Still blocked** | Accepted 0.8.0 installer remains `NotSigned`, 139,882,940 bytes, SHA-256 `a45ffb1e4e499a9c1ae055232774d339e8fe109f52717cf5b42befa7c66d7352`. No v1.0.0 version, tag, release or production signature was created. | Owner must obtain a publicly trusted code-signing certificate and complete O1-O13. |
| A08-03 | **Partially fixed** | `build-release.ps1` computes `clean_tree` from `git status --porcelain --untracked-files=all`; `release-gate.ps1` requires source commit/timestamp to equal HEAD; the generated integrity manifest is gitignored. CI run `46187421347` built from clean `670ff48`; SLSA provenance resolves source to that git commit. | A release-gate run at the signed final commit is still required. |
| A08-04 | **Partially fixed** | Complete installer-inclusive 68-PE audit: outer installer, app, uninstaller, seven NSIS plugins, Electron binaries, `elevate.exe`, eight native `.pyd`; JSON/Markdown with SHA-256, signer, timestamp and policy class. Baseline and final CI both report 68 / 44 signed / 24 unsigned / 3 first-party / 21 allowed unsigned vendor. | Independent reviewer must re-run on the final CA-signed artifact. |
| A08-05 | **Still blocked** | Audit machine reports SAC `VerifiedAndReputablePolicyState = 0` (off); `build-sac-evidence.ps1` refuses it. No clean SAC-enforced machine capture exists. | Owner/tester must provide a clean Windows 11 x64 machine with SAC enforced and capture the install/run evidence. |
| A08-06 | **Partially fixed** | ASAR integrity enabled; fuses `0:false,1:true,2:false,3:false,4:true,5:true`; startup backend tree digest with missing/extra/changed detection; packaged builds ignore `CREATOROS_BACKEND_DIR`; `verify-runtime-hardening.cjs` validates the fuse wire values and `INTEGRITY/ELECTRONASAR`; ASAR-header tamper failed closed. | Detection, not prevention: the per-user installation is writable by its owner and the Electron binary is not byte-reproducible after fuses/signing. Independent reviewer must accept or reject the residual risk in writing. |
| A08-07 | **Partially fixed** | `audit-installer-pes.ps1` requires an exact subject for first-party files and a vendor allowlist; `audit-signing-targets.ps1`, `verify-installer-payload.ps1` and `collect-release-evidence.ps1` compare subjects with case-sensitive equality; `artifact-guard.ps1 -ExpectedPublisher` now refuses a wrong subject, with a real-signed-fixture accept/refuse test (12/12). | The full gate/audit path has not been exercised with a CA-issued subject; independent reviewer must test it on the signed artifact. |
| A08-08 | **Partially fixed** | `requirements-runtime.hashes.json` schema v2 binds a canonical digest of installed wheel content (32 distributions), independent of pip/uv installer metadata; optional unsigned SQLAlchemy accelerators are deliberately omitted and pure-Python files shipped. `backend_lock.py --verify-payload` checks the exact payload. CI run `46187421347` produced SLSA provenance `73529845` and CycloneDX SBOM attestation `73529851` for unsigned artifact SHA-256 `4641ee50...fb48`. | Build-host compromise remains a trust assumption; no Authenticode signature exists; a signed release still needs reproducible provenance and independent review. |
| A08-09 | **Partially fixed** | `build-release.ps1` rejects `CSC_LINK`, `WIN_CSC_LINK`, `CSC_KEY_PASSWORD`, `WIN_CSC_KEY_PASSWORD`; `sign-release.ps1` imports a PFX only for a throwaway self-test, requires store/token thumbprints for production, rejects UNC/reparse/cert-in-repo, and uses HTTPS TSA; no private key or PIN is passed on a command line. | No CA-issued token/HSM exists, so the production signing path is unexercised; owner must test it with the real certificate. |
| A08-10 | **Partially fixed** | `release-gate.ps1` rejects `-AllowDirty` and `-SkipNetwork` at Artifact/Release via `release.bypass`; a manual `-AllowDirty -SkipNetwork` run returned `RELEASE GATE: NOT READY`. | The bypass gate lacks an automated negative test; independent reviewer must retest. |
| A08-11 | **Partially fixed** | Release path is fail-closed: HTTPS RFC 3161 `/tr` only, insecure HTTP fallback removed from scripts and electron-builder; loopback HTTP-to-HTTPS relay because SDK 10.0.26100 rejects HTTPS `/tr` directly; `Test-Rfc3161Timestamp` requires `Status Valid`, a timestamp certificate and `signtool verify /pa /tw /q` exit 0. | Public DigiCert TSA over 443 is blocked in this environment; no production RFC 3161 token has been obtained. The relay and `/tw` must be tested on a TSA-permitting network with the real certificate. |
| A08-12 | **Fixed in CI; code-control reviewed** | All-refs history scan covered 114 commits / 619 unique paths; every hit was a known fake fixture or placeholder; no key/certificate file was ever tracked. A digest-pinned gitleaks 8.30.1 job now scans every push/PR, with `.gitleaks.toml` allowing only exact fixtures; a local full-history run reports 0 findings. | A pre-commit hook is still absent; CI is server-side enforcement after the push, not before it. |
| A08-13 | **Fixed, CI-verified; independent review pending** | Every workflow `uses:` is commit-SHA pinned; backend downloads the pinned FFmpeg 9.1 archive and verifies SHA-256 `B9BBBB...58FD`; opt-in job builds unsigned, runs the 68-PE audit, uploads the artifact and creates both attestations. Run `46187421347` at `670ff48` succeeded end to end. | Must be reproduced for the signed 1.0.0 artifact; CI provenance is not Authenticode. |

**No finding is marked independently verified.** The independent reviewer must re-test all 13 against the exact final commit and CA-signed installer.

## 2. Final CI evidence

- Final CI/test head: run https://github.com/medltf9-oss/CreatorOS/actions/runs/46201364954 (SUCCESS, commit `1c3a3c0c1a6678e81c6d4d92f12659e08a74c7af`); backend, desktop, release policy and secret scan pass; unsigned build skipped by design.
- Artifact-bearing run: https://github.com/medltf9-oss/CreatorOS/actions/runs/46187421347 (SUCCESS, commit `670ff48e5970be08feb2952c60f6bb4f90c57eb1`).
- Jobs: backend tests 1,693 passed / 9 skipped; desktop 233 passed; release policy PASS; unsigned build PASS; PE reconciliation PASS; artifact upload PASS; provenance attestation PASS; SBOM attestation PASS.
- Artifact: `CreatorOS-Setup-0.8.0.exe`, SHA-256 `4641ee50ef154edee66a493f8dd984be674db51e150e4ea6974584d0d04efb48`, GitHub artifact id `15280830304`, unsigned.
- Provenance attestation: https://github.com/medltf9-oss/CreatorOS/attestations/73529845 (SLSA v1; signer workflow `.github/workflows/ci.yml`; source git commit `670ff48`).
- SBOM attestation: https://github.com/medltf9-oss/CreatorOS/attestations/73529851 (CycloneDX).
- PE inventory: `68 files; 44 signed; 24 unsigned; 3 first-party; 21 allowed unsigned vendor`.

The local audit build at `2413BA46...E6A2` is a separate unsigned rebuild and is not the CI-attested artifact. The accepted 0.8.0 installer is still the baseline `A45FFB1E...D7352`; none of these is a v1.0.0 release candidate.

## 3. Security-negative and regression evidence

- `scripts/tests/artifact-guard.tests.ps1`: 12 passed / 0 failed, including hash mismatch, missing sums/entry, duplicate entry, unsigned refusal, signed timestamp/token checks, exact-publisher acceptance and wrong-publisher refusal.
- ASAR: deliberate header byte flip made `verify-runtime-hardening.cjs` exit 1; clean rebuild passed.
- Fuses: `RunAsNode` off, `NODE_OPTIONS` off, inspect arguments off, cookie encryption on, embedded ASAR integrity on, only-load-from-ASAR on.
- Backend integrity: missing, extra and changed file cases detected before vault/backend start; packaged builds ignore `CREATOROS_BACKEND_DIR`.
- Release bypass: `-AllowDirty -SkipNetwork` at Artifact/Release fails with `release.bypass`.
- PFX aliases: production build rejects all four PFX environment names (negative test exit 1).
- Timestamp: presence-only timestamp is rejected; `/tw` must return 0; insecure fallback removed.
- ACL: negative test install detected `Tout le monde Modify, Synchronize`; real per-user install contains only current user, SYSTEM and Administrators write ACEs.
- Python lock: independent pip and uv virtualenvs both match the canonical 32-distribution content manifest; payload verification passes after removing optional SQLAlchemy `.pyd` accelerators.
- Full suite: backend 1,693 passed / 9 skipped; desktop 233 passed; 0 failed at the final CI run.

## 4. 68-PE inventory and signing policy

| Class | Count | Policy |
| --- | ---: | --- |
| First-party (installer, `CreatorOS.exe`, generated uninstaller) | 3 | Must be signed and timestamped by the approved CreatorOS publisher. Currently unsigned in the audit artifact. |
| Vendor-signed | 44 | Preserve vendor signatures; never re-sign with CreatorOS identity. |
| Vendor-allowed unsigned (NSIS plugins, Electron DLLs, native `.pyd`, `elevate.exe`) | 21 | Allowed only by exact name/hash; an unexpected unsigned file fails the audit. |
| Unexpected unsigned | 0 | Fail. |

Unsigned vendor set: seven NSIS plugin DLLs (`nsDialogs`, `nsExec`, `nsis7z`, `StdUtils`, `System`, `UAC`, `WinShell`), five Electron files (`dxcompiler.dll`, `electron_wer.dll`, `ffmpeg.dll`, `vk_swiftshader.dll`, `vulkan-1.dll`), eight `.pyd` files (`httptools` parser/url_parser, `markupsafe`, `psutil`, `pydantic_core`, `watchfiles`, `websockets`, `yaml`) and `elevate.exe`. The outer installer, app and generated uninstaller are the three first-party unsigned images.

Signing policy: only the installer, app shell and generated uninstaller may receive the CreatorOS publisher identity. Third-party vendor signatures are preserved. The 21 vendor-allowed unsigned files are accepted by exact inventory, not by a wildcard. `audit-installer-pes.ps1 -RequireReleaseReady` fails the three unsigned first-party images and any policy surprise.

## 5. Owner actions

1. Order a publicly trusted IV/OV code-signing certificate in the publisher's exact legal name, with Code Signing EKU and a maximum 460-day validity where issued on/after 2026-03-01; deliver the private key on a hardware token/HSM.
2. Record the exact certificate subject and thumbprint; do not use a self-signed certificate for production or publish a PFX.
3. Provide a clean Windows 11 x64 machine with Smart App Control enforced, Defender real-time protection on and no exclusions; install and run the signed artifact there and capture the evidence.
4. Sign installer, app and uninstaller with the real certificate; verify `/pa /all /tw`, all 68 PEs, embedded app hash and payload signature equality.
5. Run the exact HEAD release gate; produce a signed artifact and fresh provenance/SBOM; do not reuse the unsigned CI artifact.
6. Commission an independent reviewer to re-test A08-01 through A08-13 against the exact signed commit/artifact; record written acceptance or rejection of residual risks (especially A08-06, A08-08 and A08-12).
7. Only after all of the above: create the v1.0.0 version commit/tag, publish the signed installer with `SHA256SUMS.txt`, and update the release notes without claiming SAC/SmartScreen acceptance.

## 6. Verdict

**NOT APPROVED.** The code-owned remediation is implemented and CI-verified, but the release remains unsigned and an independent technical subagent review of `d7b0ca5` found two HIGH defects (fixed in `2df1475`; focused re-review approved their closure, code controls only). A later hardening review returned CHANGES REQUIRED on two MEDIUM issues; `fe24ec3`/`a8fc13c` fixed them, and a focused review APPROVED the final guard (LOW obfuscated-regex residual). A08-05 has no clean-machine evidence, A08-11 has no production TSA token, and A08-01/A08-02/A08-09 require the real certificate. No v1.0.0 tag, installer, release or production signature was created.