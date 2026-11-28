# Security test evidence - CreatorOS v1.0.0

**Status date:** 2026-11-28. **Evidence classification:** local implementation tests plus CI
results, **not** an independent product approval. No CA-signed 1.0.0 artifact exists.

## 1. Test matrix

| Area | Command / evidence | Result |
| --- | --- | --- |
| Backend | `python -m pytest -q` (seeded data root) | **1,693 passed, 9 skipped, 0 failed** |
| Desktop | `pnpm test` | **233 passed, 0 failed** |
| Combined | backend + desktop | **1,926 passed, 9 skipped** |
| Typecheck/build | `pnpm typecheck`, `pnpm build` | pass |
| Release policy | `pwsh -NoProfile -File scripts/verify-release-policy.ps1` | **PASS** |
| Artifact guard | `powershell -File scripts/tests/artifact-guard.tests.ps1` | **12 passed, 0 failed** |
| Secret history | `gitleaks git . --log-opts=--all` with `.gitleaks.toml` | **0 findings across full local history** |
| RSA allowlist guard | release-gate `security.secret-scan-rsa` + runtime-built fixture | PASS, header not allowlisted |
| Fresh PE audit | `release-gate.ps1 -Stage Artifact` on unsigned test installer | FAILED CLOSED at fresh audit, as required |
| Independent review | `A08-REVIEW-d7b0ca5`, `-2df1475`, `-8c9158f`, `-fe24ec3`, `-a8fc13c`, `-7e0ee38` | **NOT APPROVED** -> **APPROVED closing both HIGH** -> **CHANGES REQUIRED** (two MEDIUM) -> final guard/evidence deltas **APPROVED** |
| Certificate chain | self-signed code-signing cert on audit host | **REFUSED** (`UntrustedRoot`); test cert deleted |
| Runtime hardening | `node scripts/verify-runtime-hardening.cjs` | pass on unsigned and self-signed packages |
| Electron pin | `pwsh -File scripts/verify-electron-runtime.ps1` | PASS, 7 pinned files |
| Python payload | `python scripts/backend_lock.py --verify-payload ...` | 32 distributions verified |
| CI at code commit | GitHub Actions run `46187421347` at `670ff48` | **SUCCESS** |
| CI at final code commit | GitHub Actions run `46200958761` at `9098681` | secret job failed only because the pinned gitleaks-action wrapper returned HTTP 404 for its scanner asset; fixed by installing gitleaks 8.30.1 directly and verifying its published SHA-256 |

The 1,693/9 result uses a self-contained seeded root; an earlier run against an empty/stale database
failed and is discarded.

## 2. What the tests actually demonstrate

- **A08-07 publisher primitive:** `Assert-ArtifactVerified -ExpectedPublisher` accepts the real
  `CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US`
  subject and refuses `CN=Definitely Wrong, O=Nobody, C=DZ` with
  `publisher subject ... does not exactly match`. This is a unit/primitive test, not proof that a
  future CA subject is correct.
- **Tamper detection:** a changed byte is refused by SHA-256; a missing/duplicate manifest entry is
  refused; an unsigned artifact is refused unless `-AllowUnsigned`; `-RequireSignature` requires
  `/tw`-verified RFC 3161 timestamp, not just a timestamp certificate.
- **Secret scan:** gitleaks full history returns 0 after allowlisting only exact fake fixtures
  (`EAAG...`, `sk_live_...`, `ghp_...`, `AKIA...`, the two test JWTs and `Bearer dev-token`). The
  committed independent-review copies redact key-shaped PEM examples; each records its original
  SHA-256, originals remain outside the repository, and `.gitleaksignore` pins only one old
  unredacted commit/file/rule/line fingerprint.
- **ASAR/fuses:** the verifier reads `INTEGRITY/ELECTRONASAR` and compares it with the ASAR header;
  a header byte flip fails closed. This detects header tampering, not arbitrary file replacement.
- **Backend digest:** the packaged tree is hashed before vault/backend startup; a missing/extra/
  changed file is refused. This is startup detection, not prevention against the install owner.
- **ACLs:** a temporary `Everyone:(OI)(CI)M` directory is detected; the real per-user install tree
  shows write access only for the current user, SYSTEM and Administrators.
- **Timestamp helper:** a real RFC 3161 Python signature is accepted; an unsigned installer and a
  legacy-timestamped `notepad.exe` are rejected. The public HTTPS TSA could not be reached from this
  network (443 blocked); the local TLS relay test is not public-TSA evidence.
- **Independent-review fixes:** the artifact gate now executes the PE audit itself and validates all
  68 records; a negative run on an unsigned installer failed at the fresh audit. The generic RSA
  header was removed from the allowlist and the backend fixture builds it at runtime; the gate refuses
  any future allowlist containing it. Backend RSA-fixture test: 19 passed.
- **Review limitation:** an independent technical subagent review found two HIGH defects and returned
  NOT APPROVED for `d7b0ca5`; a focused re-review then **APPROVED their closure** at `2df1475`, subject
  to the CI history scan (final local full-history scan: 0 findings). This is not external certification.
- **Post-review hardening:** the signing-certificate gate now requires a trusted `X509Chain`, so a
  self-signed certificate cannot pass as CA-issued. A fresh self-signed code-signing certificate was
  refused with `UntrustedRoot` and deleted. The secret scan now allowlists only exact config fixture
  lines by SHA-256. A focused review of `8c9158f` then found two MEDIUM issues: the RSA guard still
  missed a generic private-key regex, and the evidence exclusion was path-wide. `fe24ec3` closed the
exact-file evidence issue and partly closed the guard; `a8fc13c` changes it to `(?i)PRIVATE.*KEY`,
  which rejects long separator runs. A focused review **APPROVED** that one-line delta; the LOW residual
  is obfuscated regexes, where gitleaks CI is the actual detector. A final focused review **APPROVED**
  the redacted-evidence binding at `7e0ee38` (commit-scoped approval only). The CI secret job now
  installs gitleaks 8.30.1 directly and verifies its published checksum instead of using the broken
  wrapper; this is a test-delivery change, not a relaxation of the scan.

## 3. 68-PE reconciliation

Accepted 0.8.0 baseline: **68 PEs**, 44 valid vendor signatures, 24 unsigned, 3 first-party,
21 vendor-unsigned allowed, 0 policy failures.

Unsigned: installer, `CreatorOS.exe`, `Uninstall CreatorOS.exe`; 7 NSIS plugins; 5 Electron DLLs
(`dxcompiler.dll`, `electron_wer.dll`, `ffmpeg.dll`, `vk_swiftshader.dll`, `vulkan-1.dll`);
8 native `.pyd` files; `elevate.exe`. The 44 signed are 41 Python Software Foundation files and
3 Microsoft files (`d3dcompiler_47.dll`, `vcruntime140.dll`, `vcruntime140_1.dll`).

`audit-installer-pes.ps1 -RequireReleaseReady` fails the baseline, as intended, because the three
first-party images are unsigned. A signed candidate must make all three `Valid` and timestamped
with the exact subject.

## 4. CI evidence

- Run `46187421347` at `670ff48`: backend, desktop, release policy, unsigned build, 68-PE audit,
  upload, provenance attestation `73529845`, SBOM attestation `73529851`.
- Artifact `CreatorOS-Setup-0.8.0.exe`, 139,882,940 B, SHA-256
  `4641ee50ef154edee66a493f8dd984be674db51e150e4ea6974584d0d04efb48`; **unsigned**.
- Earlier runs `46176354860`, `46178270814`, `46179928661`, `46181433564`, `46184720195`,
  `46186257507` failed on real defects and were fixed (Electron materialisation, backend venv,
  `packaging`, canonical wheel hashes, Node 24 test glob, SBOM path). They are not hidden.

## 5. Not tested / not proven

- No CA-issued certificate, no production signature, no `/tw` public-TSA result.
- No Smart App Control (`state 0` on the audit machine), SmartScreen, Defender or clean-install
  acceptance.
- No independent reviewer approval of this exact tree or of a signed artifact.
- No hardware-token path, no production PFX/store cleanup, no proof that the owner's CA subject is
  accepted for Algeria.
- No proof that ASAR integrity covers `extraResources`, native DLLs or arbitrary ASAR file data.
  It covers the ASAR header; the backend tree digest covers the unpacked backend only.

The verdict therefore remains **NOT READY**; these tests are implementation evidence, not release
approval.
