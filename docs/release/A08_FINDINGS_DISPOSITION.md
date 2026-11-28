# A08 independent security review - disposition

**Report:** `docs/release/evidence/A08-final-security-review-8849c34.md` (preserved verbatim).
**Report SHA-256:** `81b325dfa14b7c581625fec58b499fa6929d916a517354af15c7beced1fe3282`
**Audited revision:** `8849c3432867d7457bada5c6e1da9c13a97c1e95` (`release/v1.0.0-readiness`).
**Remediation commits:** `dfebaee04c3160c44a39deaa1c9bc34b0d275eb8` (initial), `670ff48e5970be08feb2952c60f6bb4f90c57eb1`
(product-code build), latest `1c3a3c0c1a6678e81c6d4d92f12659e08a74c7af` (draft PR #8; CI secret-scan delivery only after `7e0ee38`).
**Independent technical subagent review:** completed against `d7b0ca5`, verdict **NOT APPROVED**, two new HIGH
defects (unauthenticated PE report; RSA-header secret allowlist). Both were fixed in `2df1475`; the focused
re-review **APPROVED closing both**, conditional on the CI history scan (local full-history scan is 0).
That is code-control approval, not artifact or release approval.
**CI at latest product-code commit:** run `46187421347` - **SUCCESS** (backend, desktop, release-security policy,
unsigned build, 68-PE reconciliation, artifact upload, build-provenance attestation and SBOM attestation).
**Verdict:** **NOT APPROVED**.

The report reviewed the accepted Wave 5 tree and explicitly states that concurrent working-tree changes were
not part of its review. The changes below were made **after** that report. They are implementation work,
not independent verification. No item is closed for release until a reviewer re-tests the exact final
commit and a CA-signed artifact exists. A08-05 (clean-machine SAC/Defender evidence) remains an
owner/reviewer decision, not a code outcome; the history secret scan is now recorded but does not
substitute for commit-time enforcement.

## 1. Status vocabulary

| Status | Meaning |
| --- | --- |
| **Addressed in working tree** | Code or documentation now implements the remediation, and a local test or inspection supports it; independent re-review and a release build are still required. |
| **Partially addressed** | The main path is improved, but a stated part of the finding is not eliminated. |
| **Open - owner action** | Cannot be closed by code alone; requires a certificate, machine, legal decision or external reviewer. |
| **Open - residual risk** | Deliberately not changed in this operations cycle; release must either accept it in writing or schedule the engineering work. |

"Addressed in working tree" is **not** "closed". The report's verdict remains NOT APPROVED.

## 2. Finding-by-finding disposition

| ID | Severity | Report finding | Disposition | Evidence / remaining work |
| --- | --- | --- | --- | --- |
| A08-01 | High | A CA-signed installer would install an unsigned app; post-build signing cannot reach the embedded payload. | **Addressed in working tree** | `app/desktop/build/after-pack.cjs` flips the Electron fuses with numeric keys and calls `signIf` on the packaged `CreatorOS.exe` **before** NSIS compresses it. electron-builder signs the generated uninstaller in `NsisTarget.computeScriptAndSignUninstaller`; a custom `include` does not disable that step (only a custom `script` does). `scripts/audit-installer-pes.ps1` now extracts the outer installer, `app-64.7z` and `$R0`, verifies the embedded app hash, and classifies all 68 PEs; `build-release.ps1` runs it after signing and requires all three first-party images to be valid, timestamped CreatorOS signatures. The accepted 0.8.0 artifact was reconciled as 68 PEs / 44 valid vendor signatures / 24 unsigned (21 vendor-allowed + 3 first-party); that is a baseline audit, not proof of a signed release. A CA-signed artifact and independent extraction review are still required. |
| A08-02 | High | The 0.8.0 candidate and all CreatorOS-owned PEs are unsigned; no 1.0.0 artifact, certificate, tag or SAC evidence exists. | **Open - owner action** | The accepted installer remains `NotSigned`, SHA-256 `a45ffb1e...d7352`. No version bump, tag, release or production signature was created. O1-O13 of `FINAL_RELEASE_OPERATIONS.md` remain. |
| A08-03 | High | Provenance is not anchored to the audited HEAD; `clean_tree` is hard-coded and the gate only regex-checks the commit. | **Addressed in working tree** | `build-release.ps1` computes `clean_tree` with `git status --porcelain --untracked-files=all`; `release-gate.ps1` requires `source_commit`/`source_timestamp` to equal HEAD and requires `clean_tree:true`. The generated backend integrity manifest is gitignored so a normal build can still be clean. The 0.8.0 baseline correctly fails because its source commit is not the checked-out HEAD. The seventh CI run (`46187421347`) built from a clean checkout of `670ff48e5970be08feb2952c60f6bb4f90c57eb1`; its SLSA provenance resolves the source to exactly that git commit. A release-gate run on a CA-signed artifact at the eventual release commit is still required. |
| A08-04 | Medium | Verification scope and docs overclaim; only installer/root executables were checked. | **Addressed in working tree; independent retest pending** | `scripts/audit-installer-pes.ps1` enumerates the **complete installer-inclusive 68-PE set**: outer installer, app, uninstaller, seven NSIS plugin DLLs, Electron binaries, `elevate.exe` and eight native `.pyd` files. It emits JSON and Markdown with SHA-256, signature status, signer subject, timestamp verification and policy class. Baseline evidence: `docs/release/evidence/A08-68-pe-inventory-0.8.0.json` (68 files, 44 signed, 24 unsigned, 3 first-party). The current working-tree unsigned audit build produced the same 68/44/24/3/21 classification and passed the non-release-ready audit; the artifact hash is `2413BA46...E6A2` (140,063,997 bytes; the earlier `EDEE5CCA...70AA` build is superseded by the reproducible content-hash change). `release-gate.ps1` fails if the report is missing, does not describe the exact installer hash, is not 68 files, or has policy failures. The audit itself is not independent; the reviewer must re-run it on the final signed artifact. |
| A08-05 | Medium | Clean-machine SAC/Defender evidence is self-attested JSON with no trusted collector. | **Open - owner action** | The runbook requires independent capture and reviewer inspection, but the evidence schema has no signature or trusted-collector binding. The audit machine currently reports SAC state `0` and is not suitable. The owner/tester must produce and vouch for a clean-machine capture; this gate cannot prove it. Do not claim SAC/Defender/SmartScreen acceptance. |
| A08-06 | Medium | No runtime payload integrity: ASAR integrity disabled, per-user tree writable, mutable backend path/env override. | **Addressed in working tree; residual risk accepted only if re-review agrees** | `electron-builder.yml` has `disableAsarIntegrity: false`. `after-pack.cjs` enables fuses `0:false, 1:true, 2:false, 3:false, 4:true, 5:true` (RunAsNode off, Node options off, embedded ASAR integrity on, only-load-from-ASAR on). `scripts/verify-runtime-hardening.cjs` checks the fuse wire values and the `INTEGRITY/ELECTRONASAR` resource hash against the `app.asar` header. `electron/integrity.cjs` hashes the packaged backend tree (schema, file count, tree digest, missing/extra/changed) before vault/backend startup; `paths.cjs` ignores `CREATOROS_BACKEND_DIR` when packaged. This is **detection at startup**, not tamper prevention: the per-user install is owned by the user, and an owner can replace both payload and code. No DACL can defend against the owner; the installer `installer.nsh` keeps the inherited per-user ACL. `verify-install.ps1` now asserts that no broad identity (Everyone, Users, Authenticated Users, or another non-user/non-admin account) has a write-capable ACE on the install tree; it does not add a deny ACE. ASAR integrity covers only the ASAR header, not `extraResources`; the backend tree digest is the corresponding control for the unpacked backend only. Electron-side DLLs and other native files outside ASAR are not runtime-hashed. Independent negative tests on the final build are still required. |
| A08-07 | Medium | Publisher check is a caller-supplied substring. | **Addressed in working tree** | `release-gate.ps1`, `collect-release-evidence.ps1` and `audit-installer-pes.ps1` use exact `-ceq` subject comparison; `verify-installer-payload.ps1` uses exact comparison. The audit derives the expected subject from the outer installer when not supplied; the gate refuses a missing `-ExpectedPublisher`. The artifact-guard primitive now has an exact-publisher accept/refuse regression test (12/12), but the full gate/audit path has not been exercised with a CA-issued subject; the owner must supply the exact validated subject. |
| A08-08 | Medium | Python deps lack hash pins; Electron binary not hash-verified; release built outside CI with no attestation. | **Partially addressed** | Python is now pinned twice: `app/backend/requirements-runtime.lock` plus `requirements-runtime.hashes.json` schema v2 (32 distributions, canonical digest of installed wheel content; installer-generated RECORD/INSTALLER/REQUESTED/console-script state and SQLAlchemy's optional unsigned accelerators are deliberately excluded), and `scripts/backend_lock.py --verify-payload` checks the exact content copied into the installer. Independent pip and uv virtualenvs reproduce the same digest. `scripts/generate_backend_integrity.py` writes a runtime tree manifest checked at startup. CI now has a static signing-policy job and an **opt-in** Windows workflow that builds an unsigned security installer, reconciles all 68 PEs, and attests provenance/SBOM with `actions/attest-build-provenance`/`attest-sbom`. The Electron input is now pinned to exact 45.4.1: `app/desktop/electron-runtime.hashes.json` records the `electron.exe` and `default_app.asar` SHA-256/size, `verify-electron-runtime.ps1` checks the installed npm distribution and `electronDist`, and `electron-builder.yml` uses that copy. The frozen lockfile resolves the same exact version, and tampered/partial pin manifests fail closed. A local `--dir`/NSIS test with a throwaway self-signed certificate proved `afterPack` signs the app before compression and electron-builder signs the embedded uninstaller. The seventh CI run (`46187421347`) produced both attestations for the unsigned `CreatorOS-Setup-0.8.0.exe` SHA-256 `4641ee50...fb48`: SLSA build provenance and a CycloneDX SBOM. An unsigned CI build is still not a signed release. Residual: a compromised build host can alter both manifest and binary, and the app adds ASAR integrity/fuses so the packaged exe is not byte-identical to the pinned input. |
| A08-09 | Medium | `CSC_LINK` containment guard only covers absolute paths; PFX password in argv. | **Addressed in working tree; CA path unverified** | `build-release.ps1` now **rejects any `CSC_LINK`/`WIN_CSC_LINK`/PFX password environment alias** and requires `-CertificateThumbprint` from the Windows store/token; a negative run with `WIN_CSC_LINK` set failed before any build step. `after-pack.cjs` signs by thumbprint; `sign-release.ps1` imports a PFX into `CurrentUser\My` with `Import-PfxCertificate` (password from `CSC_KEY_PASSWORD`, not argv), signs by `/sha1` thumbprint, and removes imported certs in `finally`; a failed import also removes only newly added certificates. UNC and reparse-point PFX paths are refused. A throwaway-cert negative test left the certificate store unchanged for both an invalid-EKU import failure and a later signing failure. No `signtool /f` or `/p` remains. The local `-SelfTest` exercised local signing but could not obtain a timestamp, so it returned incomplete. The owner must verify the hardware-token path on the production machine. |
| A08-10 | Low | `-AllowDirty`/`-SkipNetwork` can still print PASSED. | **Addressed in working tree; independent retest pending** | A `release.bypass` gate fails at Artifact/Release when either switch is used, so the final result cannot be PASSED. A manual negative run at `Artifact` with both switches returned **25 passed / 10 failed**, `release.bypass` failed, and `RELEASE GATE: NOT READY`. They remain Source-stage development aids. No automated unit test covers the gate. |
| A08-11 | Low | Timestamp presence treated as verification; HTTP default and port-80 probe. | **Partially addressed** | `sign-release.ps1` defaults to `https://timestamp.digicert.com`, refuses non-HTTPS endpoints, removed `TimestampFallbackUrls`, and starts a loopback HTTP-to-HTTPS relay (`scripts/tsa-proxy.cjs`) because SDK 10.0.26100 `signtool /tr` rejects HTTPS URLs. The relay refuses non-HTTPS upstream targets and has a 15 s timeout and 1 MiB request limit. `electron-builder.yml` now explicitly sets SHA-256 plus HTTPS `timeStampServer`/`rfc3161TimeStampServer`; a direct signed builder invocation fails closed with `Invalid Timestamp URL` instead of silently using HTTP. For release builds, `build-release.ps1` starts the relay and overrides both fields so the app, uninstaller and outer installer all use `/tr` through TLS. A local TLS upstream test exercised the relay end-to-end (POST forwarding, 405, 413). All signatures are verified with `signtool verify /pa /all /tw`; timestamp presence alone is not accepted. The shared `scripts/lib/signature-verification.ps1` helper now requires `/tw` to accept the token and chain. Its self-test passed 10/10: a valid RFC 3161 Python signature was accepted, while an unsigned installer and a legacy-timestamped `notepad.exe` were rejected. **The public HTTPS TSA could not be exercised end-to-end here (443 egress blocked); `-SelfTest` returned incomplete.** The reviewer must run a real timestamped signature and verify the token/chain before this is closed. |
| A08-12 | Low | Secret scan omits `.env`, extensionless/key/cert files, docs/tests and history. | **Addressed in working tree** | The gate now has three layers: the original source/config scan; a broad content scan covering docs, tests, extensionless and key/certificate extensions (the only allowed hit is the fixed fake-token fixture in `app/backend/tests/test_agent_memory.py`); and a tracked-path gate that fails on any `.env`, private-key or certificate file. A clean run reported all three PASS. A one-time all-refs history scan (`git grep` over all 114 commits) found only the same fake fixture and documentation placeholders; historical tracked paths contained only `.env.example`, with no committed key/certificate file. A pinned gitleaks CI job now scans every push/PR and a full-history scan reports 0 findings; no pre-commit hook is installed, so enforcement is after the push, not before it. |
| A08-13 | Low | CI has no release build/signing/attestation; Actions tag-pinned; Chocolatey FFmpeg unpinned. | **Addressed in working tree; attestations produced** | `.github/workflows/ci.yml` runs `scripts/verify-release-policy.ps1` on every push/PR and adds an opt-in `build_installer` job that builds unsigned, runs the 68-PE audit, uploads the artifact and requests GitHub build-provenance/SBOM attestations. Every `uses:` is already commit-SHA pinned (checkout, setup-python, pnpm/action-setup, setup-node, upload-artifact, attest-build-provenance, attest-sbom). Backend CI now downloads the versioned FFmpeg 9.1 archive and checks SHA-256 `B9BBBB...58FD` instead of an unpinned Chocolatey install; the step was exercised locally and both binaries report 9.1. Six clean-job failures were found and fixed across seven runs. The first opt-in run (`46176354860`) **failed before packaging**: Electron 45 has no postinstall script, so a clean `pnpm install` left `node_modules/electron/dist` absent and the pin verifier correctly failed closed; `build-release.ps1` now materialises the runtime with the exact package's `install.js` and then verifies the pinned hashes. The second run (`46178270814`) passed the Electron gate but failed because the workflow installed backend packages into the system Python, while `build-backend.ps1` requires the pinned `app/backend/.venv`; CI now creates that venv from `requirements-runtime.lock` and installs the project with `--no-deps`. A third run (`46179928661`) then failed because the venv lacked the build-only `packaging` module used by `backend_lock.py`; CI now pins `packaging==26.3` for that check. A fourth run (`46181433564`) reached the backend but exposed installer-dependent RECORD hashes (pip versus uv); the manifest now binds a canonical digest of wheel content and deliberately omits SQLAlchemy's optional unsigned accelerators. A fifth run (`46184720195`) reached the renderer and failed because Node 24 does not discover `node --test tests... (line truncated to 2000 chars)

## 3. Current evidence inventory

| Evidence | Purpose | Status |
| --- | --- | --- |
| `docs/release/evidence/A08-final-security-review-8849c34.md` | Original independent review, preserved verbatim | Historical, NOT APPROVED |
| `docs/release/evidence/A08-68-pe-inventory-0.8.0.json` | Machine-readable 68-PE baseline reconciliation | Generated from accepted unsigned 0.8.0; baseline only |
| `docs/release/evidence/A08-68-pe-inventory-0.8.0.md` | Human-readable 68-PE inventory with signer/policy columns | Baseline only |
| `docs/release/evidence/signing-target-audit-0.8.0.json` | Earlier 60-PE loose release-tree audit | Superseded in scope by the 68-PE report, retained |
| `app/desktop/tests/integrity.test.cjs` | Backend tree digest and mismatch tests | Local pass |
| `scripts/verify-runtime-hardening.cjs` | Fuse wire and ASAR integrity resource check | Local pass on unsigned and self-signed packages, including signed PE parsing |
| `scripts/verify-release-policy.ps1` | Static CI policy checks | Local pass |
| `scripts/tsa-proxy.cjs` | HTTPS RFC 3161 relay | Local TLS upstream end-to-end pass; public TSA blocked |
| `app/desktop/electron-runtime.hashes.json` | Exact Electron 45.4.1 input hashes | Verified against installed npm distribution |
| `scripts/verify-electron-runtime.ps1` | Electron version/hash/electronDist check | Local pass |
| `temp/afterpack-sign-test`, `temp/nsis-sign-test` | Throwaway self-signed afterPack/uninstaller signing proof | Local pass; not a production signature |

## 4. What was actually run

- Full desktop suite: **233 passed, 0 failed** (the build run included the new integrity tests). Full
  backend suite with a self-contained seeded database: **1,693 passed, 9 skipped, 0 failed**. An
  earlier run against a stale empty database was discarded and is not release evidence.
- `node --test app/desktop/tests/integrity.test.cjs app/desktop/tests/electronPaths.test.cjs`: 15/15 pass.
- `scripts/verify-electron-runtime.ps1`: PASS for exact Electron 45.4.1 against the committed
  `electron-runtime.hashes.json` (two pinned files), with `electronDist` enforced. Negative tests:
  a changed `electron.exe` and an empty/partial manifest both returned exit 1 rather than PASS.
- `pnpm install --frozen-lockfile --lockfile-only --offline`: PASS; `package.json` and
  `pnpm-lock.yaml` both require exact `45.4.1`.
- `scripts/backend_lock.py --verify-payload ...`: `packaged Python payload verified (32 distributions, exact content hashes)`.
- `requirements-runtime.hashes.json` schema v2 records a canonical digest of installed wheel files, excluding installer-generated RECORD/INSTALLER/REQUESTED/console-script state and the optional SQLAlchemy C accelerators that the payload deliberately replaces with their pure-Python siblings. This was validated against independent pip and uv virtualenvs: both report `runtime lock and hashes match (32 distributions)` for the same lock, so the pin no longer depends on which installer created the environment.
- Current working-tree unsigned audit build (not a release candidate): 140,063,997 bytes, SHA-256
  `2413BA46CFA038056E14DC062E6601BD7CE2A9CE33BEF7D8F7077E14C1F9E6A2`. `build-release.ps1 -SkipIcons`
  passed the Electron fuse/ASAR check, backend payload hash check and 68-PE inventory, then stopped at
  the SBOM stage because the tree is dirty (intentional fail-closed). A subsequent `release-gate
  -Stage Artifact -AllowDirty -SkipNetwork` returned **25 passed / 10 failed / NOT READY**; the ten
  failures were the certificate/publisher, RequireReleaseReady PE inventory, stale accepted SBOM and
  provenance, unsigned app/installer, timestamp/signtool, and `release.bypass`. The runtime-hardening,
  payload-inventory, interpreter, 68-PE and prerequisite gates passed. The accepted installer was
  backed up outside the repository before this audit build.
- `audit-installer-pes.ps1` on accepted 0.8.0 (`SHA-256 A45FFB1E...D7352`, 139,882,940 bytes):
  68 PE, 44 valid signatures, 24 unsigned (21 vendor-allowed + installer/app/uninstaller), exact
  embedded app hash; baseline pass. Re-run after the latest script changes with the same 68/44/24/
  3-first-party/0-policy-failure result.
- The same audit with `-RequireReleaseReady` failed first-party installer/app/uninstaller
  and the missing publisher, as intended. That is a negative test, not a release result.
- `verify-release-policy.ps1`: PASS on the working tree.
- `scripts/tests/artifact-guard.tests.ps1`: **12 passed, 0 failed**. It accepted a real
  RFC 3161-timestamped Python binary and refused an unsigned installer and a legacy-timestamped
  `notepad.exe` even though the latter has a timestamp certificate. A separate direct guard check
  reproduced the legacy-timestamp refusal.
- `sign-release.ps1 -SelfTest`: local signing and tamper detection worked, but the
  timestamp attempt failed and the test correctly returned **INCOMPLETE** (exit 1).
- Install ACL negative test: a temporary directory granted `Everyone:(OI)(CI)M` was detected as a
  broad write ACE; the real `%LOCALAPPDATA%\Programs\CreatorOS` tree showed only the current user,
  SYSTEM and Administrators with write access. `verify-install.ps1` now runs that assertion after
  install.
- PFX cleanup negative test (throwaway self-signed certificates, no production key): an invalid-EKU
  PFX failed import and left `Cert:\CurrentUser\My` unchanged; a valid Code Signing PFX whose later
  timestamp/signing failed was also removed, with the store set identical before and after. This
  covers both the import-failure catch and the caller `finally` path.
- `release-gate.ps1 -Stage Source`: the expanded tracked-secret gates all PASS (source/config,
  docs/tests/extensionless, and tracked `.env`/key/certificate paths); known fake-token fixture in
  `app/backend/tests/test_agent_memory.py` is explicitly excepted. A manual `Artifact` run with
  `-AllowDirty -SkipNetwork` failed `release.bypass` and returned `RELEASE GATE: NOT READY`.
- CI hardening: every workflow `uses:` is commit-SHA pinned; the backend job downloads the exact
  FFmpeg 9.1 archive and verifies SHA-256 `B9BBBB3ACECE000CBEEC994F856649354E52C773807841E78908374B24D658FD`
  before extraction. The local extraction check reported `ffmpeg version 9.1-essentials_build-www.gyan.dev`
  and the matching `ffprobe`. The opt-in job succeeded in run `46187421347` at `670ff48`: unsigned build,
  68-PE reconciliation, artifact upload, SLSA provenance attestation `73529845` and CycloneDX SBOM
  attestation `73529851` for installer SHA-256 `4641ee50...fb48`.
- All-refs history scan: `git grep` over every commit (`git rev-list --all`, 114 commits, 619 unique
  historical paths) for private-key headers, AWS/GitHub/Slack/Google token shapes and PFX password
  assignments. Every hit was the fixed fake-token fixture or a documentation placeholder; the only
  historical `.env*` path was `.env.example`, and no key/certificate file was ever tracked.
- `verify-runtime-hardening.cjs`: PASS on the unsigned packaging test tree and on a self-signed
  package; signed-PE parsing now uses `ignoreCert: true` (`INTEGRITY/ELECTRONASAR` hash matches the
  ASAR header; fuse wire values correct). A deliberate ASAR-header byte flip made the verifier exit 1
  with `app.asar header cannot be parsed`; a clean rebuild passed again. This is detection, not
  tamper prevention.
- A throwaway self-signed `electron-builder --dir` build proved `afterPack` signs `CreatorOS.exe`
  before NSIS; a full throwaway NSIS build proved electron-builder signs the generated uninstaller and
  outer installer. The 68-PE audit classified all three as first-party but rejected the untrusted
  self-signed chain (`UnknownError`), as expected.
- A direct signed builder invocation with the committed HTTPS TSA config failed closed with
  `SignTool Error: Invalid Timestamp URL` and `/tr ... /fd sha256 /td sha256`; it did not fall back to
  HTTP. A local TLS upstream test passed for the loopback relay (POST forwarding, 405, 413), but the
  public TSA remains unreachable from this network.

It did **not** prove public trust, Smart App Control acceptance, SmartScreen reputation, a CA-issued
subject, RFC 3161 TSA trust for the production certificate, clean-machine installation, the production
token path, Authenticode on the CI artifact, or release readiness. The CI attestations cover an
**unsigned** audit artifact; they do not replace a signed installer. No production signature, tag,
release or v1.0.0 artifact was created.

## 5. Required re-review

Before release, an independent reviewer must re-run the review against the exact final commit and the
CA-signed installer, including at minimum:

- extract the installer and verify app, uninstaller, outer installer and app-hash equality;
- confirm the app and uninstaller were signed **before** packaging, not only the loose copies;
- re-run `audit-installer-pes.ps1 -RequireReleaseReady` and confirm all 68 PEs, exact
  publisher, timestamp and the vendor allowlist;
- confirm `source_commit`/`source_timestamp` equal HEAD and `clean_tree` is computed;
- confirm exact publisher subject and `/pa /all /tw` timestamp verification;
- test the production hardware-token signing path and the HTTPS relay on a network permitting TSA egress;
- verify the CI artifact digest and both attestations against the exact build commit;
- decide in writing on A08-05, A08-08 (build-host compromise residual), A08-09 (token path),
  A08-11 (upstream TSA) and A08-12.

The report's verdict remains **NOT APPROVED** until that re-review and the owner actions are complete.

## 6. Final hardening delta (this commit)

These changes strengthen the implementation but do **not** convert any item into independent
approval. They were tested locally after the table above was written.

- **A08-07:** `scripts/lib/artifact-guard.ps1` now accepts `-ExpectedPublisher` and requires a
  case-sensitive exact match of `SignerCertificate.Subject`; a missing signer is refused. The
  self-test now accepts the real signer subject and refuses a wrong subject
  (`scripts/tests/artifact-guard.tests.ps1`, 12/12). This tests the guard primitive, not the
  full `release-gate.ps1` path.
- **A08-12:** `.github/workflows/ci.yml` adds a pinned gitleaks 8.30.1 install and history scan on
  every push/PR; the downloaded archive is checked against the published SHA-256. `.gitleaks.toml` allows only exact fake fixtures used by the backend tests and the
  historical `dev-token` README example. A local full-history scan (`gitleaks git --log-opts=--all`)
  returned 0 findings with that config. This is commit-time enforcement in CI, in addition to the
  release gate's source scan.
- **A08-13:** the repository already had Dependabot coverage for npm, pip and GitHub Actions; it
  remains enabled. The new secret-scan job pins the scanner version and checksum, and its checkout
  action remains commit-SHA pinned.
- **Independent-review NEW-01 (HIGH, fixed in `2df1475`):** `release-gate.ps1` no longer trusts a
  pre-existing PE inventory. It executes `audit-installer-pes.ps1 -RequireReleaseReady` against the exact
  installer, requires exit 0, then reconciles all 68 records, unique paths, sizes/hashes, policy counts
  and the three first-party files (Valid, timestamped, exact publisher). A forged JSON cannot satisfy it;
  a negative run on an unsigned test installer failed closed at the fresh audit.
- **Independent-review NEW-02 (HIGH, fixed in `2df1475`):** the generic
  generic RSA private-key PEM header was removed from the gitleaks allowlist. The backend fixture now builds
  that header at runtime, and a release-gate check refuses any future allowlist that suppresses it.
  Full-history gitleaks after the fix: 0 findings at final head.
- **Focused-review F-01/F-02 (MEDIUM, fixed in `fe24ec3`):** a generic private-key allowlist regex and
  long separator run could pass the RSA guard, and the review-evidence exclusion was path-wide. The
  guard now rejects any `PRIVATE...KEY` mention; the evidence exception is an exact file plus line
  SHA-256. A focused re-review **APPROVED** the final one-line guard (`a8fc13c`); a LOW residual remains
  for obfuscated regexes, where gitleaks CI is the actual detector. The committed `d7b0ca5` report
  redacts two quoted PEM headers; `.gitleaksignore` pins only the old unredacted commit line, and a
  focused review **APPROVED** that binding at `7e0ee38`.

No signed artifact, certificate, clean-machine SAC evidence or independent approval was created.
