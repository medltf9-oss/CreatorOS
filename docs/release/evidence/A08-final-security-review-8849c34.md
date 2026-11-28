# CreatorOS - A08 Independent Final Security Review

**Verdict: NOT APPROVED for release as-is.** This is an A08 security verdict only. It is **not** Smart App Control (SAC), Microsoft Defender, legal, publisher-identity, or clean-machine acceptance approval.

| Item | Value |
| --- | --- |
| Audited repository | `D:\CreatorOS` |
| Audited branch | `release/v1.0.0-readiness` |
| Audited commit | `8849c3432867d7457bada5c6e1da9c13a97c1e95` |
| Candidate examined | `releases\0.8.0` (there is no 1.0.0 artifact) |
| Audit window | `2026-11-27T13:26:05+01:00` to `2026-11-27T13:55:55+01:00` (evidence capture; report prepared immediately afterward) |
| Reviewer | A08, independent security reviewer |
| Report location | `D:\P\wave5\A08-final-security-review.md` |

## 1. Scope, evidence standard, and limitations

This review covered the release/signing pipeline, the distributable Windows PE payload, certificate and private-key handling, timestamp and fail-closed behavior, runtime payload integrity and SBOM/manifest binding, installer/updater/SAC posture and clean-machine evidence controls, FFmpeg/Ollama acquisition and consent, and CI/supply-chain/secrets risk.

All code references are to the **HEAD blobs** exported under `D:\P\wave5\a08-final\head`, not to the later working-tree edits made by another process during this audit. All artifact facts are from the files present at audit time. No tracked file, artifact, version, tag, branch, build, signature, or publication was changed by A08. The report itself and scratch extracts are outside the repository.

Severity used below:

- **High** - release-blocking trust, integrity, or verification failure. Do not ship until fixed and re-reviewed.
- **Medium** - material security weakness or assurance gap; fix before release unless the owner records an explicit, reviewed acceptance.
- **Low** - hardening, documentation, or defense-in-depth issue.

## 2. Findings at a glance

| ID | Severity | Finding | State |
| --- | --- | --- | --- |
| A08-01 | **High** | A CA-signed installer would still install an **unsigned** `CreatorOS.exe`; post-build signing cannot reach the already-embedded payload, and no gate extracts and checks it. | Confirmed |
| A08-02 | **High** | The current 0.8.0 candidate is entirely unsigned (installer, app, uninstaller, NSIS plugins); no 1.0.0 artifact, certificate, tag, or clean-SAC evidence exists. | Confirmed |
| A08-03 | **High** | Release provenance is not anchored to the audited HEAD: the 0.8.0 artifact was built 2 commits earlier, the gate only regex-checks the commit, and `clean_tree` is hard-coded `true`. | Confirmed |
| A08-04 | **Medium** | `-Verify`, `verify-install`, and the release gate inspect only the installer/root executables while docs claim all artifacts, installed files, timestamps, and chains are verified. | Confirmed |
| A08-05 | **Medium** | Clean-machine SAC/Defender evidence is self-attested JSON checked only by shape and booleans; it has no signature or cryptographic binding to a trusted collector. | Confirmed |
| A08-06 | **Medium** | Installed payload has no runtime integrity: ASAR integrity is disabled, the per-user install tree is writable, and the packaged backend is taken from a mutable path (with an environment override). | Confirmed |
| A08-07 | **Medium** | Publisher identity is a caller-supplied substring match (`-like "*$ExpectedPublisher*"`), not an exact certificate/subject/public-key pin. | Confirmed |
| A08-08 | **Medium** | Python runtime dependencies have no hash pins; the build does not install from a frozen lock; the Electron binary is not hash-verified; the release artifact is built outside CI with no attestation. | Confirmed |
| A08-09 | **Medium** | The `CSC_LINK` in-repository guard applies only to absolute drive-letter paths (relative/UNC paths bypass it), and the PFX password is passed in native-process argv. | Confirmed |
| A08-10 | **Low** | `-AllowDirty` and `-SkipNetwork` can still produce `RELEASE GATE: PASSED`, bypassing clean-tree, CI, branch-protection, and published-asset checks at the Release stage. | Confirmed |
| A08-11 | **Low** | Timestamp checking is presence-only; TSA chain/validity is not verified, the default timestamp URL is HTTP, and the reachability probe always uses port 80. | Confirmed by inspection |
| A08-12 | **Low** | The tracked-secret scan omits `.env`, extensionless files, key/certificate extensions, all Markdown/docs/tests, and entire history. | Confirmed |
| A08-13 | **Low** | CI has no release build/signing/attestation job; Actions are tag-pinned and Chocolatey FFmpeg is unpinned. | Confirmed |

## 3. Release-blocking findings

### A08-01 - High - The signed-installer path still installs an unsigned application

**Locations (HEAD):**

- `scripts\build-release.ps1:120-147` - electron-builder runs at line 122; `sign-release.ps1 -Sign` runs only at line 142, after the NSIS installer already exists.
- `app\desktop\electron-builder.yml:49-64` - `disableAsarIntegrity: true` and `win.signAndEditExecutable: false`; the comments assume a vendor Electron signature that does not exist.
- `scripts\sign-release.ps1:218-238` - targets are the installer, any loose `Uninstall*.exe` found recursively, and `win-unpacked\CreatorOS.exe`. The embedded uninstaller is not a loose file, so it is never selected.
- `scripts\sign-release.ps1:221-222` - the comment claims NSIS writes its uninstaller into the packaged tree; measured layout has the uninstaller inside the installer as `$R0\Uninstall CreatorOS.exe`.
- `scripts\release-gate.ps1:424-545` - artifact inspection is only the installer path; `scripts\verify-install.ps1:69-83` verifies only the installer before launch.

**Confirmed evidence:**

- Installer `releases\0.8.0\CreatorOS-Setup-0.8.0.exe` is `NotSigned`; SHA-256 `a45ffb1e4e499a9c1ae055232774d339e8fe109f52717cf5b42befa7c66d7352`.
- The application executable `releases\0.8.0\win-unpacked\CreatorOS.exe` is `NotSigned`; SHA-256 `A547B53FBEE4DD4ADCA1A88E215270D06F7CB1E7D333EE402FB3DD677392A87A`; version metadata is `Electron`, `GitHub, Inc.`, `45.4.1`, original filename `electron.exe`.
- Extracting the installer to scratch produced `$PLUGINSDIR\app-64.7z`, whose embedded `resources\CreatorOS.exe` has the **same** SHA-256 `A547...` as the unsigned `win-unpacked` app. The installed copy at `%LOCALAPPDATA%\Programs\CreatorOS\CreatorOS.exe` is also `NotSigned`, has the same hash, and reports Electron/GitHub metadata.
- `signtool verify /pa /all` on the installer returns exit 1, `SignTool Error: No signature found`.

**Failure scenario:**

An operator supplies a CA-issued certificate, runs `build-release.ps1 -RequireSignature`, and signs the installer. The installer is now validly signed and passes the installer-only gate. The embedded `app-64.7z` was created **before** `sign-release.ps1` ran and still contains the unsigned Electron binary. A user installs a signed installer and receives an unsigned application. On a SAC-enforced Windows 11 machine, the installer may run but the app launch (and the generated unsigned uninstaller) can still be blocked. The signature therefore attests the wrapper, not the program the user runs. The app also presents itself as Electron/GitHub, not CreatorOS, which defeats publisher attribution and makes incident response harder.

**Why this matters even without SAC:** an attacker who can replace `win-unpacked\CreatorOS.exe` after packaging but before installer creation, or who controls a build step, gets the resulting installer signed by CreatorOS without any per-file check. The post-hoc signature on `win-unpacked\CreatorOS.exe` does not change the bytes already compressed into the installer.

**Required remediation:**

1. Sign the application executable **before** the NSIS target is built. Either set `win.signAndEditExecutable: true` and supply the certificate to electron-builder during packaging, or add a verified after-pack hook that signs `win-unpacked\CreatorOS.exe` before NSIS compression. Do not rely on signing `win-unpacked` after the installer exists.
2. Ensure electron-builder signs the generated uninstaller during packaging (it has the certificate/signing path), or explicitly sign the extracted/installed uninstaller and repackage. A thumbprint passed only to `sign-release.ps1` after packaging never reaches electron-builder, so the HSM/token path leaves the embedded uninstaller unsigned.
3. Add a release gate that extracts `$PLUGINSDIR\app-64.7z` with 7-Zip, verifies `resources\CreatorOS.exe` is `Valid`, has the exact expected signer and a valid timestamp, and hashes equal to the signed `win-unpacked` app. Add a second check for `$R0\Uninstall CreatorOS.exe`. A signed installer alone is not evidence.
4. After install, verify the installed `CreatorOS.exe` and uninstaller signatures, not merely their existence.
5. Enable ASAR integrity once the app is signed (see A08-06), and stamp CreatorOS product/version metadata instead of shipping an Electron-branded binary.

### A08-02 - High - The current candidate is entirely unsigned and the 1.0.0 release does not exist

**Locations / facts:**

- `releases\0.8.0\SHA256SUMS.txt:4-6` honestly records `installer is unsigned (no code-signing certificate)` and SAC state 0.
- `releases\0.8.0\release-provenance.json:15` records `signed: false`.
- `app\desktop\package.json` and `app\backend\pyproject.toml` and `app\backend\src\creatoros\core\settings.py` are at `0.8.0`; there is no `v1.0.0` tag and no `docs\evidence\v1.0.0-clean-sac.json`.
- There is no `docs\RELEASE_NOTES_1.0.0.md` and no `## [1.0.0]` CHANGELOG section.

**Signing-target inventory at audit time:**

| Class | Count | Signature state |
| --- | ---: | --- |
| Installer | 1 | `NotSigned` |
| App executable (`win-unpacked\CreatorOS.exe`) | 1 | `NotSigned` |
| Embedded NSIS uninstaller | 1 | `NotSigned` |
| NSIS plugin DLLs (`UAC`, `System`, `nsis7z`, `StdUtils`, `WinShell`, `nsExec`, `nsDialogs`) | 7 | all `NotSigned` |
| `resources\elevate.exe` | 1 | `NotSigned` |
| Electron/Chromium unsigned DLLs (`dxcompiler`, `electron_wer`, `ffmpeg`, `vk_swiftshader`, `vulkan-1`) | 5 | all `NotSigned` |
| Python extension modules (`.pyd`) | 8 | all `NotSigned` |
| Validly signed third-party PEs (PSF Python runtime, Microsoft/system DLLs) | 44 | `Valid` |
| **Total PE targets** | **68** | **24 unsigned, 44 Valid** |

The 24 unsigned targets are the 15 unsigned PEs under `win-unpacked` (app, 5 Electron/Chromium DLLs, `elevate.exe`, 8 `.pyd`), the installer, the embedded uninstaller, and the 7 NSIS plugins. No CreatorOS-owned binary carries a CreatorOS signature.

**Failure scenario:** a user downloads this candidate and runs it. SAC/SmartScreen warns or blocks it, and even if the user bypasses the warning there is no publisher identity to distinguish the build from a tampered one; the unsigned uninstaller can also be blocked, leaving the application installed.

**Impact:** the build cannot be distributed as a trustworthy release on a clean SAC-enforced machine; SAC has no publisher identity to evaluate. Users cannot verify that the installer came from CreatorOS. The unsigned uninstaller also creates an availability problem: SAC may block removal. The honest SHA-256 manifest proves integrity only if the user obtained the hash from an authenticated channel; it is not a publisher signature.

**Remediation:** do not publish 0.8.0 as the final release. Obtain a CA-issued code-signing certificate (hardware token/HSM per CA/Browser Forum requirements), bump to 1.0.0, rebuild from the exact release commit, sign the app and embedded uninstaller before packaging, sign the installer, and run the clean-machine evidence process. Version bumping is an owner action and was outside A08's authority.

### A08-03 - High - Artifact provenance is not bound to the audited HEAD

**Locations:**

- `releases\0.8.0\release-provenance.json:4` records `source_commit` `35924e536590c1aa61cab6f0bf2d418363f7f3c1`.
- Audited HEAD is `8849c3432867d7457bada5c6e1da9c13a97c1e95`; `git merge-base --is-ancestor` confirms the provenance commit is an ancestor and `git rev-list --count 35924e5..HEAD` returns 2.
- `scripts\release-gate.ps1:492` only checks that `source_commit` matches `^[0-9a-f]{40}$`; it never compares it to `git rev-parse HEAD`.
- `scripts\build-release.ps1:182` checks only tracked modifications (`git status --porcelain --untracked-files=no`) and `scripts\build-release.ps1:256` sets `clean_tree = $true` unconditionally.
- `scripts\release-gate.ps1:216-225` allows `-AllowDirty` to skip the clean-tree gate entirely and only regex-checks `git.head`.

**Current diff:** the build commit is `35924e5` (`test: accept an unverified local ffprobe in setup state`); the two commits after it are docs/test commits. The product-code diff since the build is a comment-only change in `scripts\build-backend.ps1`; the remaining changed files are docs and a runtime-inventory test. That makes the current artifact likely functionally equivalent, but it does **not** make it provenance-correct: the gate cannot prove that, and a future functional commit would pass the same check.

**Failure scenario:** an operator builds an artifact at commit A, then fixes or changes code at commit B, and runs the Release gate at B. The gate accepts A's artifact because the provenance only needs a syntactically valid 40-hex commit. A signed installer from stale code can be published as the reviewed release. Separately, an untracked file present during the build is not seen by the `--untracked-files=no` check, yet `clean_tree:true` is written; packaging globs such as `electron/**/*` and `dist/**/*` can include untracked files.

**Remediation:** require `provenance.source_commit` to equal `git rev-parse HEAD` and `source_timestamp` to equal the commit timestamp; compute `clean_tree` from full `git status --porcelain --untracked-files=all`; rebuild at the exact reviewed commit; fail the Release stage if `-AllowDirty` or `-SkipNetwork` is used; sign the tag/commit and bind the tag to the artifact.

## 4. Material assurance and hardening findings

### A08-04 - Medium - Verification scope and documentation overclaim what is checked

**Locations:**

- `scripts\sign-release.ps1:185-202`: `-Verify` without `-Path` selects only root `*.exe` files (`Get-ChildItem $releaseDir -File -Filter '*.exe'`) and checks only `Status -eq 'Valid'`; it does not check timestamp, publisher, app exe, backend, or the embedded uninstaller.
- `scripts\release-gate.ps1:518-540`: the artifact gate inspects only the installer; timestamp is checked only as `TimeStamperCertificate != $null`; `signtool verify` uses `/pa /all` without timestamp verification.
- `scripts\verify-install.ps1:72-83,116`: the installer is guarded, then the installed executable is checked only with `Test-Path`.
- `docs\CODE_SIGNING.md:152-166` claims `sign-release.ps1` signs the installer, uninstaller, and app, verifies every artefact with a chain, and that `-Verify` exits 1 if anything is unsigned. The code does not do that.
- `scripts\build-release.ps1:144` writes `signed and timestamped; verified with signtool and Get-AuthenticodeSignature`; the script does not run `signtool verify` and does not verify timestamp validity.

**Failure scenario:** an operator reads `all artefacts are validly signed` or a green installer gate and ships the release without checking the installed app, uninstaller, or native payload. The unsigned or tampered payload reaches users while the release record claims verification.

**Impact:** an operator can see `all artefacts are validly signed` or a green installer gate while the installed app, uninstaller, and native payload are unsigned or tampered. This is the assurance half of A08-01; it turns a known gap into a false claim.

**Remediation:** create one verification function used by all three scripts, covering every signed target and the extracted installed payload; require exact signer, EKU, chain, revocation, and timestamp/TSA validity; make `-Verify` default to all targets (or add `-All` and make the default explicit); correct the docs and the SHA256SUMS signature line.

### A08-05 - Medium - Clean-machine SAC/Defender evidence is self-attested

**Locations:**

- `scripts\release-gate.ps1:549-655`: the evidence file is parsed and checked for schema, release, artifact hash, tester, Windows build, booleans, installer `signature_status`, `publisher` substring, and timestamp boolean.
- `scripts\release-gate.ps1:639`: `clean.publisher` is a substring match against a string **inside the JSON**.
- There is no signature over the evidence file, no attestation, no link to the collector's identity, and no check that the installed app/uninstaller is signed. `defender.signature_age_hours` is schema-checked but never bounded.
- `scripts\build-sac-evidence.ps1` is a fail-closed assembler, but it writes an ordinary JSON file and copies `tests.*` from `-InstallResults`; the gate cannot distinguish its output from a hand-authored file.
- No `docs\evidence\v1.0.0-clean-sac.json` exists at audit time.

**Failure scenario:** a hand-authored JSON with the current installer hash, `sac.state=1`, `defender` booleans true, `installer.signature_status="Valid"`, `installer.publisher="CreatorOS"`, `tests` all true, and a recent date passes the Release clean-evidence block. No clean machine, SAC, Defender, install, launch, or uninstall occurred. The same result follows if an operator edits a genuine evidence file after the fact.

**Remediation:** sign the evidence with a release key or produce a CI/attestation artifact bound to the installer hash and collector identity; have the gate verify that signature and the installed binaries; require machine-readable Defender/SAC captures with timestamps and, where possible, screenshots/logs; do not accept bare booleans as proof of launch/health. Treat the evidence as testimony, not cryptographic proof, unless signed.

### A08-06 - Medium - No runtime payload integrity after installation

**Locations:**

- `app\desktop\electron-builder.yml:47-52`: `asar: true` but `disableAsarIntegrity: true`; the stated reason is preserving a vendor signature that is absent.
- `app\desktop\electron-builder.yml:68-74`: per-user NSIS install at a fixed `%LOCALAPPDATA%\Programs\CreatorOS`, writable by the user (and by malware in the user's context).
- `app\desktop\electron\paths.cjs:51-57`: packaged backend is resolved from `resourcesPath\backend`; `CREATOROS_BACKEND_DIR` can override it in packaged mode.
- No startup check hashes `app.asar`, `resources\backend`, or `runtime-manifest.json`; the build-time inventory is not a runtime control.

**Failure scenario:** a process running as the user modifies `%LOCALAPPDATA%\Programs\CreatorOS\resources\app.asar` or a Python module under `resources\backend\creatoros`, then waits for the user to launch the app. Electron loads the modified ASAR because integrity validation is disabled; the shell spawns `resources\backend\python.exe`, which imports the modified module. The code runs as the user with access to the app's local API token, vault broker, and data. The installer's signature does not detect this. This is not a privilege escalation from a normal user, but it is a persistence and trust failure, and it makes the signed installer a weaker assurance than users will assume.

**Remediation:** enable ASAR integrity once the app is signed and test the fuse/launch behavior; add a startup verification of the backend tree against the signed `runtime-manifest.json` (or a signed compact manifest) and fail closed with a repair path; remove or restrict `CREATOROS_BACKEND_DIR` in packaged mode; consider per-machine read-only installation or ACL hardening. If runtime verification is too expensive, verify the critical native/boot files and document the residual risk.

### A08-07 - Medium - Publisher check is a caller-controlled substring

**Locations:**

- `scripts\release-gate.ps1:523`: `$signerSubject -like "*$ExpectedPublisher*"`.
- `scripts\release-gate.ps1:639`: the same substring check against the evidence file's `installer.publisher`.
- `scripts\release-gate.ps1:24`: `ExpectedPublisher` defaults to the environment variable `CREATOROS_PUBLISHER`; the caller chooses the expected value.

**Failure scenario:** a certificate whose subject contains the expected text but belongs to a different identity (for example a lookalike `CN=... CreatorOS ...` certificate from another CA customer, or a deliberately mis-set expected value) passes. The gate never pins the exact subject, thumbprint, or public key, and the evidence publisher is just a JSON string.

**Remediation:** pin the exact certificate subject and public key/thumbprint in a reviewed config, compare canonicalized full identities (not substring), and validate code-signing EKU, chain, revocation, and timestamp. Treat `ExpectedPublisher` as a human-readable assertion only after the exact identity check.

### A08-08 - Medium - Supply-chain inputs are not hash-enforced and the release is not built in a protected CI path

**Locations:**

- `app\backend\requirements-runtime.lock`: 35 lines, all `name==version`, zero `--hash`/`sha256` entries.
- `scripts\build-backend.ps1` verifies the Python interpreter manifest and PSF signature, but does not verify wheel hashes before installing/copying.
- `scripts\build-release.ps1:105-122` uses the existing `node_modules` and does not run `pnpm install --frozen-lockfile`; the Electron binary is not checked against a pinned hash in the release script.
- `.github\workflows\ci.yml` runs tests only; there is no release build, signing, artifact attestation, or protected release job.

**Failure scenario:** a compromised PyPI package, npm/Electron mirror, or pre-existing `node_modules`/backend build tree injects code into the payload. The release script signs the result, so the signature attests the compromise rather than preventing it. The current 0.8.0 artifact was built on a local machine outside CI and its provenance is a local JSON stamp.

**Remediation:** generate a hash-pinned Python lock and install with `--require-hashes`; verify the Electron binary against a pinned checksum; build from a clean checkout in a protected CI job with provenance/attestation and no long-lived signing secret; sign commits/tags and publish an attestation that the gate verifies.

### A08-09 - Medium - Certificate-file containment bypass and PFX password in argv

**Locations:**

- `scripts\sign-release.ps1:211-216`: the repo-containment check runs only when `$link` matches `^[A-Za-z]:\\` and `Test-Path` is true. A relative path such as `keys\creatoros.pfx` or a UNC path `\\server\share\creatoros.pfx` does not match, so the check is skipped; the later `Test-Path` at line 242 accepts it and signs with it.
- `scripts\sign-release.ps1:242-244`: `signtool` receives `/p $env:CSC_KEY_PASSWORD`, exposing the PFX password in the native process command line. The script acknowledges this at lines 253-255.
- `docs\CODE_SIGNING.md:122` says `CSC_LINK` may be a path, thumbprint, or base64 blob; `-Sign` does not implement base64 PFX handling and can misinterpret a base64 string containing 40 hex characters as a thumbprint.
- No PIN value is handled by the script: with a store/HSM thumbprint, PIN entry is delegated to `signtool`/the token UI and is not placed in argv. The remaining token-path defect is that the thumbprint is not passed to electron-builder, so the embedded uninstaller stays unsigned (A08-01).

**Failure scenario:** an operator keeps a PFX under the repository in a relative directory (or a UNC share) believing the guard protects it; the script uses it and a later commit/push can leak the private key. On a shared build host, another process running as the same user can read the password from the `signtool` command line while signing. `.gitignore` covers `*.pfx`/`*.p12`, which reduces but does not eliminate the first risk.

**Remediation:** resolve and canonicalize `CSC_LINK` unconditionally, reject any path under the repo (including relative, UNC, reparse, and case variants), and prefer a certificate-store/HSM thumbprint so no PFX password exists. If a PFX is unavoidable, avoid `/p` on argv (use a secure prompt/credential handle or a tightly ACL'd ephemeral file), and make the docs match the implemented base64 behavior.

### A08-10 - Low - Release gate bypass switches still print PASSED

**Locations:**

- `scripts\release-gate.ps1:216-221`: `-AllowDirty` skips `git.clean` without recording a bypass.
- `scripts\release-gate.ps1:664-665`: `-SkipNetwork` skips `github.ci`, branch protection, the published release, and the asset digest check.
- `scripts\release-gate.ps1:660-662`: a local tag at HEAD satisfies `git.tag`; the network checks that would show it was pushed/published are skipped.
- `scripts\release-gate.ps1:718-727`: if no other gate failed, it still prints `RELEASE GATE: PASSED` and exits 0.

**Failure scenario:** under release pressure, an operator runs `-AllowDirty -SkipNetwork`, sees `RELEASE GATE: PASSED`, and records that as release evidence even though the tree is dirty and CI/branch/published-asset checks never ran.

**Impact:** an operator can produce a green release gate from a dirty tree or an unpublished local tag. The switches are explicit, but the final line does not distinguish `passed with Release checks skipped` from a full pass, which is dangerous in release evidence.

**Remediation:** reject both switches at the Release stage, or print `PASSED (offline/dirty; not release evidence)` and require an explicit owner approval recorded in the gate JSON. Never treat a bypassed run as release proof.

### A08-11 - Low - Timestamp presence is treated as timestamp verification

**Locations:**

- `scripts\sign-release.ps1:135-145`: chain building uses `RevocationMode = 'NoCheck'`; `Timestamp` is only `timestamped` vs `no timestamp`.
- `scripts\sign-release.ps1:118-121`: `Test-TimestampServer` opens TCP port **80** regardless of URL scheme/port.
- `scripts\sign-release.ps1:41`: default timestamp URL is `http://timestamp.digicert.com`.
- `scripts\release-gate.ps1:520`: `artifact.timestamp` is only `TimeStamperCertificate != $null`; the label says `RFC 3161 timestamp`.
- `scripts\release-gate.ps1:535`: `signtool verify /pa /all` does not verify the timestamp (`/tw` absent).

**Failure scenario:** an operator signs with a timestamp token from an untrusted or expired TSA chain, or with a token whose time is wrong. The presence-only checks pass, so the release is treated as timestamped and remains trusted after the signing certificate expires.

**Impact:** a signature with a timestamp token from an untrusted/invalid TSA chain, or a token whose time is wrong, can pass the presence checks. The post-certificate-expiry assurance claimed by the docs is not established. The HTTP default and port-80 probe are availability/consistency weaknesses; the token's own signature still limits forgery.

**Remediation:** use an HTTPS RFC 3161 endpoint, parse/verify the timestamp token and TSA chain/time, run `signtool verify /pa /tw /all`, and have both sign-release and the gate fail on an invalid/absent timestamp. Do not label presence as verification.

### A08-12 - Low - Secret scanning has material blind spots

**Locations:**

- `scripts\release-gate.ps1:47-55`: only selected text extensions are scanned; all `.md`, `docs/`, test/fixture paths are excluded; `.env`, extensionless files, and key/certificate extensions are not included.
- The current scan found no scriptable secrets, and `git ls-files` contains only `.env.example` among env/key-like names; `.gitignore` covers `*.pfx`/`*.p12`.

**Failure scenario:** a developer commits a `.env` file, an extensionless credential file, or a real token in an excluded test fixture. The gate does not scan it, the release passes, and the secret is shipped or retained in history.

**Impact:** a future `.env`, extensionless credential file, `.key`/`.pem`, or a real token in a test fixture can be committed and the gate will not see it. The deliberate exclusions are useful for placeholders but not for a security gate.

**Remediation:** run a full-history scanner such as gitleaks/trufflehog over all tracked files (including docs/tests with allowlists for known placeholders), add a pre-commit hook, scan `.env*`, extensionless files, and key/certificate containers, and rotate any real secret found.

### A08-13 - Low - CI and supply-chain hardening gaps

**Locations:**

- `.github\workflows\ci.yml:26-27,53-57`: Actions are pinned to tags (`@v4`, `@v7`, `@v6`), not commit SHAs.
- `.github\workflows\ci.yml:34-39`: `choco install ffmpeg -y --no-progress` is unpinned.
- `.github\workflows\ci.yml` has only backend/desktop test jobs; no release build, signing, artifact upload, or attestation.
- Positive: `permissions: contents: read` at lines 10-11; no repository secrets are referenced; `pnpm install --frozen-lockfile` at line 63.

**Impact:** a compromised/mutated Action tag or Chocolatey package can execute in CI. CI compromise does not directly expose a signing key (none in CI), but it can subvert tests and the evidence that the release gate reads. The release artifact itself is built locally without an independent CI attestation.

**Remediation:** pin Actions by full SHA with Dependabot updates; pin the FFmpeg package version/checksum; add a protected release workflow with OIDC provenance/attestation and artifact signing in an HSM-backed environment; use signed tags and branch protection.

## 5. Positive controls confirmed

- The installer and blockmap hashes in `SHA256SUMS.txt` match the actual files; the manifest honestly records the unsigned state and SAC=0.
- The Python interpreter is PSF-signed; `scripts\build-backend.ps1` verifies the interpreter manifest/signature and rejects strict extra executables/DLLs.
- The build-time payload inventory is internally consistent: the embedded backend tree and `win-unpacked` backend both produced tree hash `0475d2b19897da44df336280b86ef4f44637ec0a8d1a282253d6fcc49d549941`, 2,645 files, and `runtime-manifest` `ok=True` at audit time.
- The artifact SBOM, source/prerequisite SBOM hashes, runtime manifest hash, payload tree/count, and installer hash currently agree; the gate simply does not verify every provenance-declared hash (see A08-03).
- The installer is per-user (`perMachine:false`, `allowElevation:false`) and does not request admin. The setup surface records consent and verifies user-selected files by SHA-256/signature; it does not download or execute installers. It refuses symlinks/reparse points, oversized files, and timeouts.
- FFmpeg/ffprobe are not bundled (GPL redistribution blocked in the manifest); Ollama is not bundled; both have size/SHA-256 pins, and Ollama requires a vendor signature/timestamp. Local FFmpeg/ffprobe hashes matched the manifest at audit time; both local binaries are unsigned.
- Electron uses `contextIsolation:true`, `nodeIntegration:false`, `sandbox:true`, `webSecurity:true`, and a restrictive CSP; navigation/new-window paths are restricted to HTTPS external opens and local navigation. There is no auto-updater/feed dependency or `app-update.yml`.
- No tracked private key or PFX was found; `.gitignore` covers `*.pfx`/`*.p12`; CI has read-only permissions and no signing secret.
- `build-release.ps1 -RequireSignature` fails before building when neither `CSC_LINK` nor a thumbprint is supplied, and throws if `sign-release.ps1` exits nonzero; `release-gate.ps1` fails a missing installer or missing installer signature. These are real fail-closed controls, but their scope is the installer, not the installed payload.

## 6. Additional low-risk observations (not counted in the verdict)

1. `app\desktop\electron\main.cjs:238-240` allows navigation to **any** URL beginning with `file://`, not just the renderer path. If untrusted content can induce navigation, an arbitrary local HTML file loads in the privileged window with the preload bridge. Restrict navigation to the exact renderer file/directory.
2. `app\desktop\electron\main.cjs:351-355` checks `resolved.toLowerCase().startsWith(ROOT.toLowerCase())` without a trailing separator, so a sibling path such as `...\CreatorOS-evil\file.exe` can pass. Use `ROOT + path.sep` plus canonicalization and an allowlist.
3. `scripts\install-unpacked.ps1` copies `win-unpacked` to `%LOCALAPPDATA%` without verifying a manifest or signature. It is a documented recovery path, not release evidence; do not use it to claim installer/SAC acceptance.

## 7. Unverified claims and owner-only actions

The following were **not** verified by A08 and must not be represented as approved:

| Item | Why not verified | Owner action |
| --- | --- | --- |
| CA-issued certificate and private-key custody | No certificate exists on the audit machine; no HSM/token was available. | Procure a CA-issued code-signing certificate with hardware key custody; define the expected publisher identity. |
| End-to-end signed-installer path | No certificate, so the signing branch could not be executed; the embedded-app defect is proven from the current unsigned artifact and the build order. | Fix A08-01, rebuild at 1.0.0, and test the actual signed path. |
| Clean Windows 11 SAC-enforced install | Audit machine has `VerifiedAndReputablePolicyState=0` (SAC off), no clean VM, and no evidence file. | Provide a clean Windows 11 x64 machine/VM with SAC enforced; install the signed artifact; capture evidence honestly. |
| Defender/SmartScreen reputation and SAC acceptance | Cannot be established from code inspection or an unsigned artifact. | Test on the clean machine; do not claim acceptance until observed. |
| Full 1.95 GB Ollama download and live TSA/signature | Not downloaded/executed; only the pinned manifest and independent release metadata were checked. | Verify the downloaded bytes/signature/timestamp on the release network; retain the verification record. |
| FFmpeg/ffprobe upstream provenance | Local hashes matched the pinned manifest; the upstream build/retrieval was not re-downloaded. | Re-fetch from the pinned source and verify hash/size/legal terms before distribution. |
| GitHub CI/branch protection/published release | No `gh` release verification was run; no v1.0.0 release exists. | After tagging/publishing, run the Release gate with network checks; verify the published asset digest. |
| Full application security, dependency CVEs, authz, XSS, vault/DPAPI, media parsing | Outside this release/signing scope; only targeted Electron/backend setup paths were inspected. | Independent application pentest and dependency audit. |
| Legal/licensing approval for FFmpeg/Ollama/Electron | Not a legal review. | Legal review of GPL/Ollama/Electron terms and notices. |

**No approval claim:** nothing in this report constitutes SAC, Defender, SmartScreen, publisher identity, clean-machine, legal, or release approval. The current artifact must not be described as signed, SAC-ready, or release-approved.

## 8. Commands run and observed results

| Command / check | Observed result |
| --- | --- |
| `git rev-parse HEAD` / `git branch --show-current` | `8849c3432867d7457bada5c6e1da9c13a97c1e95`; `release/v1.0.0-readiness`. |
| `git status --porcelain` at audit start | Empty. Later a concurrent process modified tracked files and added untracked evidence/scripts (see section 9). A08 made no changes. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Check` | SAC off (raw 0); `CSC_LINK` none; `CSC_KEY_PASSWORD` not set; default timestamp endpoint reachable; installer `NotSigned`; `win-unpacked\CreatorOS.exe` `NotSigned`. |
| `Get-AuthenticodeSignature` over every PE under `releases\0.8.0` and the extracted installer payload | 68 PE targets: 44 `Valid`, 24 `NotSigned`; the unsigned list is the 15 under `win-unpacked`, the installer, the embedded uninstaller, and 7 plugins. |
| `signtool verify /pa /all releases\0.8.0\CreatorOS-Setup-0.8.0.exe` | Exit 1; `SignTool Error: No signature found.` |
| `Get-FileHash` on installer/blockmap/app | Installer `a45ffb1e...d7352` (139,882,940 bytes); blockmap `2ee80c12...dfee`; app `A547B53F...2A87A` (249,978,368 bytes). These match `SHA256SUMS.txt` for the installer/blockmap. |
| `Get-AuthenticodeSignature` and `Get-FileHash` on `%LOCALAPPDATA%\Programs\CreatorOS\CreatorOS.exe` | `NotSigned`; hash `A547B53F...2A87A`; metadata `Electron`/`GitHub, Inc.`/`45.4.1`; installed uninstaller also `NotSigned`. |
| `7z x` installer to scratch | Extracted `$R0\Uninstall CreatorOS.exe` (237,449 bytes, `NotSigned`) and `$PLUGINSDIR` with `app-64.7z` plus 7 unsigned plugin DLLs. Embedded app hash equals `A547...`. |
| `runtime-inventory.py` on `win-unpacked\resources\backend` and the extracted backend | Both: tree `0475d2b19897da44df336280b86ef4f44637ec0a8d1a282253d6fcc49d549941`, 2,645 files, `runtime-manifest` `ok=True`. Artifact SBOM payload hash/count matched. |
| `git merge-base --is-ancestor 35924e5 HEAD`; `git rev-list --count 35924e5..HEAD` | Exit 0; 2 commits. Diff since build: docs/tests plus a comment-only change in `scripts\build-backend.ps1`. |
| `Test-Path docs\evidence\v1.0.0-clean-sac.json`; version/tag checks | False; no v1.0.0 tag; package/pyproject/settings all `0.8.0`; no `RELEASE_NOTES_1.0.0.md`; no `## [1.0.0]` CHANGELOG section. |
| `release-gate.ps1 -Stage Source -ReleaseVersion 0.8.0` (13:34, before later concurrent edits) | 14 gates passed; 1 failed: `git.clean` because the concurrent process had added untracked files. This was not a code defect in the source gates. |
| `Get-Item ... VersionInfo` on `win-unpacked\CreatorOS.exe` | `Electron`, `GitHub, Inc.`, file/product version `45.4.1`, original filename `electron.exe`. |
| `git ls-files` key/cert scan; `requirements-runtime.lock` inspection | No `.pfx/.p12/.pem/.key/.cer/.crt/.snk/.jks` tracked; only `.env.example`. Runtime lock: 35 lines, 0 hash entries. |
| SAC registry read | `HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy\VerifiedAndReputablePolicyState = 0` (SAC off). |

Static review covered `sign-release.ps1`, `build-release.ps1`, `release-gate.ps1`, `build-backend.ps1`, `verify-install.ps1`, `build-sac-evidence.ps1`, `app\desktop\electron-builder.yml`, `app\desktop\package.json`, selected Electron main/paths code, `build\installer.nsh`, `.github\workflows\ci.yml`, `docs\CODE_SIGNING.md`, the setup verification/consent routes and manifest, and the release evidence/provenance files. All line references are HEAD-pinned.

## Appendix A - Unsigned distributable target inventory (24 of 68 PE targets)

All entries below returned `Get-AuthenticodeSignature.Status = NotSigned`. Paths are relative to `releases\0.8.0\win-unpacked` unless marked as installer contents. Sizes are bytes at audit time.

| # | Target | Size |
| ---: | --- | ---: |
| 1 | `CreatorOS.exe` | 249,978,368 |
| 2 | `dxcompiler.dll` | 25,779,712 |
| 3 | `electron_wer.dll` | 425,472 |
| 4 | `ffmpeg.dll` | 3,097,600 |
| 5 | `vk_swiftshader.dll` | 5,452,800 |
| 6 | `vulkan-1.dll` | 957,440 |
| 7 | `resources\elevate.exe` | 107,520 |
| 8 | `resources\backend\Lib\site-packages\httptools\parser\parser.cp312-win_amd64.pyd` | 129,536 |
| 9 | `resources\backend\Lib\site-packages\httptools\parser\url_parser.cp312-win_amd64.pyd` | 54,784 |
| 10 | `resources\backend\Lib\site-packages\markupsafe\_speedups.cp312-win_amd64.pyd` | 11,776 |
| 11 | `resources\backend\Lib\site-packages\psutil\_psutil_windows.pyd` | 70,656 |
| 12 | `resources\backend\Lib\site-packages\pydantic_core\_pydantic_core.cp312-win_amd64.pyd` | 5,785,600 |
| 13 | `resources\backend\Lib\site-packages\watchfiles\_rust_notify.pyd` | 635,904 |
| 14 | `resources\backend\Lib\site-packages\websockets\speedups.cp312-win_amd64.pyd` | 11,264 |
| 15 | `resources\backend\Lib\site-packages\yaml\_yaml.cp312-win_amd64.pyd` | 252,416 |
| 16 | Installer `CreatorOS-Setup-0.8.0.exe` | 139,882,940 |
| 17 | Embedded `$R0\Uninstall CreatorOS.exe` | 237,449 |
| 18 | Embedded `$PLUGINSDIR\nsDialogs.dll` | 9,728 |
| 19 | Embedded `$PLUGINSDIR\nsExec.dll` | 6,656 |
| 20 | Embedded `$PLUGINSDIR\nsis7z.dll` | 434,176 |
| 21 | Embedded `$PLUGINSDIR\StdUtils.dll` | 102,400 |
| 22 | Embedded `$PLUGINSDIR\System.dll` | 12,288 |
| 23 | Embedded `$PLUGINSDIR\UAC.dll` | 14,848 |
| 24 | Embedded `$PLUGINSDIR\WinShell.dll` | 3,072 |

The remaining 44 PE targets are validly signed third-party binaries (PSF Python runtime/DLLs and Microsoft/system components). The signed installer does not exist yet; A08-01 explains why signing it would not make the 15 unpacked payload files signed.

## 9. Audit integrity note: concurrent working-tree changes

At audit start (`2026-11-27T13:26:05+01:00`) `git status --porcelain` was empty. During the audit, another process began modifying the repository: by 13:40 it had changed `scripts\sign-release.ps1`, `scripts\build-release.ps1`, `scripts\verify-install.ps1`, and added untracked `docs\release\evidence\` and `scripts\audit-signing-targets.ps1`; by 13:56 it had also modified several `docs\release` files (plus `docs\CODE_SIGNING.md`) and added new runbook/evidence scripts. The final status also shows modified `docs\release\V1_RELEASE_GATE_MATRIX.md` and untracked `scripts\collect-release-evidence.ps1`.

A08 did **not** create, approve, or rely on those changes. Some of them may be attempts to fix the findings above; they are not part of the audited HEAD and were not credited. If the working tree now differs materially from HEAD, the changed scripts and docs must be independently re-reviewed before any release decision. The findings here are reproducible against `8849c34` using the exported HEAD blobs.

## 10. Minimal release recommendation

1. Do not publish `releases\0.8.0` or call it release-ready.
2. Fix A08-01/A08-04 first: sign the app and uninstaller **before** NSIS packaging, and add an extraction/installed-payload verification gate.
3. Anchor provenance to the exact release commit (A08-03), and remove or cage the bypass switches (A08-10).
4. Obtain the CA certificate, bump to 1.0.0 (owner action), rebuild from the exact reviewed commit, and sign with hardware-backed key custody.
5. Run a clean Windows 11 SAC-enforced install, capture signed/attested evidence, verify installed app/uninstaller signatures, and rerun the full Release gate with network checks.
6. Only then consider release. A08 does not approve SAC, Defender, legal, publisher, or clean-machine acceptance.
