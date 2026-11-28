# Final acceptance runbook - CreatorOS v1.0.0

**Status:** prepared, **not executed**. No v1.0.0 signed artifact exists, no CA-issued certificate is
present, and the audit machine has Smart App Control off. Nothing in this file is acceptance evidence
until a tester runs it on the exact signed artifact and records the outputs.

This runbook is the end-to-end procedure for clean install, upgrade, repair, uninstall and the
security boundary. `V1_ACCEPTANCE_MATRIX.md` is the older matrix; where they differ, this file wins
for v1.0.0. The evidence schema is `docs/evidence/SCHEMA.md`.

## 0. Non-negotiable rules

- Evidence is valid only for the exact installer SHA-256 it names. A screenshot, log or JSON from a
  different build is not evidence.
- Never disable Smart App Control, Defender, the firewall, or add an exclusion to make a row pass.
  Record the block and stop.
- The per-user installer must work as a standard user. Elevation is used **only** for the read-only
  security captures, never to make installation succeed.
- Do not hand-edit `SHA256SUMS.txt`, an SBOM, a capture or the evidence JSON.
- A failed row is a release blocker. `-AllowUnsigned` output is development evidence, never release
  evidence.
- A self-signed certificate, a locally trusted root, or a test signature is not evidence of public
  trust or Smart App Control acceptance.

## 1. Roles and artifacts

| Role | Responsibility |
| --- | --- |
| Build owner | Produces the signed artifact and publishes its SHA-256, SBOMs and signature audit |
| Tester | Runs this procedure on the clean machine and writes the five observations |
| Reviewer | Checks the evidence package against the artifact hash; does not re-run with different bytes |

Required inputs, all from the same build:

- `CreatorOS-Setup-1.0.0.exe` (signed, RFC 3161 timestamped);
- `CreatorOS-Setup-1.0.0.exe.blockmap`;
- `SHA256SUMS.txt`;
- `sbom.cdx.json`, `sbom-source.cdx.json`, `sbom-prerequisites.cdx.json`;
- `runtime-inventory.json` and `runtime-inventory.md`;
- signing audit JSON/Markdown from `scripts/audit-signing-targets.ps1`;
- public certificate (`.cer`/`.crt`) and the **exact** approved publisher subject (full `CN=`, `O=`, `C=` string; no substring); **never** a PFX, PIN or private key;
- the A08 report and `A08_FINDINGS_DISPOSITION.md`, with the independent re-review outcome.

Build a read-only acceptance bundle on the controlled workstation. It must mirror this layout; do
not copy the source tree, virtualenv, node_modules, secrets or certificate private material:

```text
C:\CreatorOS-acceptance\
  app\desktop\package.json                    # version metadata only
  releases\1.0.0\CreatorOS-Setup-1.0.0.exe
  releases\1.0.0\CreatorOS-Setup-1.0.0.exe.blockmap
  releases\1.0.0\SHA256SUMS.txt
  releases\1.0.0\sbom*.cdx.json
  releases\1.0.0\runtime-inventory.*
  scripts\verify-install.ps1
  scripts\audit-signing-targets.ps1
  scripts\verify-installer-payload.ps1        # build workstation only; needs 7-Zip
  scripts\capture-security-state.ps1
  scripts\build-sac-evidence.ps1
  scripts\lib\artifact-guard.ps1
  docs\evidence\SCHEMA.md
  docs\evidence\install-results.example.json
  docs\release\PUBLISHER_IDENTITY_PACKAGE.md
  docs\release\A08_FINDINGS_DISPOSITION.md
  docs\release\evidence\A08-final-security-review-8849c34.md
  docs\release\FINAL_ACCEPTANCE_RUNBOOK.md
```

Create `C:\evidence` on the clean machine. All captures and screenshots go there; it is never
inside the application install directory or the repository.

## 2. Clean Windows 11 machine

Use a fresh Windows 11 x64 VM or physical machine from official Microsoft media, with:

- a standard (non-administrator) user for installation and use; a separate administrator account for
  the read-only captures;
- no Visual Studio, Windows SDK, Git, Python, Node.js, VS Code, or CreatorOS source/build tree;
- no prior CreatorOS install, no `%USERPROFILE%\CreatorOS` data root, no CreatorOS shortcuts;
- network enabled for the first run and time synchronised;
- a snapshot before any download, so the run can be repeated on the same clean baseline.

Smart App Control is a Windows installation property. It cannot be turned on programmatically on a
machine that Windows did not enable it on. On the clean machine, in an elevated PowerShell:

```powershell
$policy = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue
$state = if ($null -eq $policy) { 'not configured' } else { $policy.VerifiedAndReputablePolicyState }
Write-Host "SAC state: $state (0=off, 1=enforced, 2=evaluation)"
if ($state -ne 1) { Write-Host 'STOP: this machine cannot produce SAC-enforced evidence' -ForegroundColor Red }
Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled,AntivirusEnabled,AMServiceEnabled
Get-MpPreference | Select-Object -ExpandProperty ExclusionPath
Get-MpPreference | Select-Object -ExpandProperty ExclusionExtension
Get-MpPreference | Select-Object -ExpandProperty ExclusionProcess
```

All three exclusion lists must be empty. If SAC is `0`, `2`, or absent, stop and provision a fresh
VM; do not edit the registry. If Defender reports a non-empty exclusion or real-time protection off,
fix the machine image, not the application.

Capture the baseline **before** downloading the installer; run the capture elevated:

```powershell
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\capture-security-state.ps1 `
  -Output C:\evidence\before.json
```

The capture is read-only. It records the machine identity, Windows build, clean-install heuristic,
SAC, Defender, exclusions and recent third-party certificates. Review `before.json` before proceeding:
`windows.clean_install.value` must be `true`, `sac.state` must be `1`, and `defender` must be on with
readable empty exclusions.

## 3. Download and verify the exact artifact

Download the installer from the published GitHub release **in the clean VM's browser**, so the file
keeps its Mark-of-the-Web. Do not copy it from the build machine through a shared folder; that can
strip the zone information and changes what SmartScreen sees.

```powershell
$setup = 'C:\evidence\CreatorOS-Setup-1.0.0.exe'
Get-FileHash $setup -Algorithm SHA256 | Format-List
Get-Item $setup -Stream * | Select-Object Stream,Length
$sig = Get-AuthenticodeSignature $setup
$sig | Format-List Status,StatusMessage,SignerCertificate,TimeStamperCertificate
if ($sig.Status -ne 'Valid') { throw "installer signature: $($sig.Status)" }
if (-not $sig.TimeStamperCertificate) { throw 'installer has no RFC 3161 timestamp' }
if ($sig.SignerCertificate.Subject -cne '<approved publisher>') { throw 'publisher subject is not the exact approved subject' }
```

Compare the SHA-256 with the published `SHA256SUMS.txt` and with the hash in `sbom.cdx.json`.
Record the literal hash, the signer subject, the serial/thumbprint and the timestamp in the run log.
`<approved publisher>` is the exact string in `PUBLISHER_IDENTITY_PACKAGE.md`; do not guess it.

The signed artifact must pass on the build workstation before it is published:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Verify `
  -Path releases\1.0.0\CreatorOS-Setup-1.0.0.exe
powershell -ExecutionPolicy Bypass -File scripts\audit-signing-targets.ps1 -RequireReleaseReady
powershell -ExecutionPolicy Bypass -File scripts\verify-installer-payload.ps1 `
  -Installer releases\1.0.0\CreatorOS-Setup-1.0.0.exe -RequireSignature
```

The clean machine does not need the Windows SDK; PowerShell's `Get-AuthenticodeSignature` is enough
there. The `signtool verify /pa /tw` check belongs on the signing workstation, which has the SDK.

## 4. A1 - interactive clean install and first run

1. Run the installer by double-clicking it as the standard user. Do not use `/S` for this scenario;
   the purpose is to observe the real UI and any SmartScreen/UAC prompt.
2. Photograph or screenshot every prompt, including a warning. Do not click through a blocked
   prompt by disabling a security feature.
3. Complete the first-run wizard. With the preferred external-component route, FFmpeg and Ollama are
   **not bundled**. FFmpeg is a required present-only prerequisite: the wizard must report
   `media.ffmpeg` missing, explain the official source and not download silently. Stage the pinned
   `ffmpeg.exe`/`ffprobe.exe` under `%USERPROFILE%\CreatorOS\tools\ffmpeg\bin`, re-run detection and
   confirm both hashes, then complete setup. Ollama is optional and uses the official-download path.
   See `EXTERNAL_COMPONENTS_FINAL.md`.
4. Confirm the installed executable is
   `%LOCALAPPDATA%\Programs\CreatorOS\CreatorOS.exe`, both shortcuts point to it, and the backend
   health endpoint answers from the installed app.
5. Create a small project, import one local media file, restart the app, reopen the project, and
   confirm the data survives. Record the database path and revision.
6. Do not uninstall yet; first audit the installed tree (next section).

## 5. A2 - installed signatures and tree audit

Run from the acceptance bundle:

```powershell
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\verify-install.ps1 `
  -RequireSignature -KeepInstalled
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\audit-signing-targets.ps1 `
  -InstalledRoot (Join-Path $env:LOCALAPPDATA 'Programs\CreatorOS') `
  -JsonOut C:\evidence\installed-signature-audit.json `
  -MarkdownOut C:\evidence\installed-signature-audit.md -RequireReleaseReady
```

`verify-install` re-checks the installer bytes, installs, launches, checks the backend, shortcuts and
database, and (with `-RequireSignature`) checks the installed app's signature. The audit separately
checks the NSIS-generated `Uninstall CreatorOS.exe`. **Both** the app and the uninstaller must report
`Valid` and timestamped; the installer signature alone does not cover them.

If the installed uninstaller is unsigned, stop. The cause is a build that did not pass the certificate
to electron-builder; rebuild with `build-release.ps1 -CertificateThumbprint <sha1> -RequireSignature`,
not a post-hoc signature.

## 6. A3 - repair/reinstall over the same version

On the clean machine with 1.0.0 installed and data present:

```powershell
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\verify-install.ps1 `
  -RequireSignature -KeepInstalled
```

Expected: installer exits 0, shortcuts still point at the installed app, backend starts, database is
at head, first-run is not reopened, and the project/media data is unchanged. Capture the before/after
database row counts and the app version.

## 7. A4 - uninstall preserves user data

Run the uninstaller from **Apps & features** or the Start Menu, not by deleting the directory:

```powershell
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\verify-install.ps1 `
  -RequireSignature -Uninstall
```

Expected: install directory, both shortcuts and the Apps & features entry are removed;
`%USERPROFILE%\CreatorOS` (database, media, models, logs) remains; `%APPDATA%\creatoros-desktop`
remains. Then run the signed installer again and confirm the existing data is adopted without a new
first-run wizard. Record hashes/counts before and after.

## 8. A5 - upgrade from 0.8.0 with data

The accepted 0.8.0 installer is **unsigned**. On a Smart App Control-enforced machine it may be
blocked; that is a fact about the old artifact, not a reason to disable SAC. Use a separate upgrade
VM/snapshot in which 0.8.0 can be installed (SAC off or a pre-existing 0.8.0 install), and label the
upgrade evidence as **non-SAC**. Do not combine it with the SAC clean-install evidence.

1. Install 0.8.0, complete first-run, create a project/media item, note row counts and revision.
2. Install signed 1.0.0 over it as the standard user.
3. Confirm: app version 1.0.0; database schema at head; row counts unchanged; first-run not reopened;
   a single `version_changed` notification; media still plays; no duplicate data root.
4. Run `verify-install -RequireSignature` and the installed signature audit. Record the exact
   pre-upgrade and post-upgrade database counts.

If 0.8.0 cannot be installed on the only available machine, record the row as blocked; do not
substitute a manually copied `win-unpacked` tree for an installer upgrade.

## 9. A6 - offline and constrained environments

Each row uses a fresh snapshot and the exact signed artifact:

| ID | Procedure | Pass condition |
| --- | --- | --- |
| A6.1 | Disconnect all network adapters, install, launch, open the wizard | Install and launch complete; missing FFmpeg is reported without hanging; Ollama is reported optional; no network crash |
| A6.2 | Free space reduced to 2 GB, install | Clear failure message, or a documented completed install; no partial/corrupt database |
| A6.3 | Standard user, no elevation | Install succeeds per-user; no admin prompt required |
| A6.4 | Data root path containing a space (set `CREATOROS_ROOT` before launch) | Backend starts, database opens, media import works |
| A6.5 | Non-English Windows display language and non-UTC timezone | Installer, wizard and app render correctly; timestamps remain coherent |
| A6.6 | Launch a second instance while the first is open | Defined single-instance behaviour; no database lock corruption |
| A6.7 | Kill the app/backend, relaunch | Migration is idempotent; data intact; backend health returns |
| A6.8 | Full Defender scan of the installed directory | No detection; no exclusion added |

## 10. A7 - security negative tests

These are run on a disposable test VM, never on the acceptance machine's only snapshot.

| ID | Test | Expected |
| --- | --- | --- |
| A7.1 | Copy installer, flip one byte in the middle, run `Get-AuthenticodeSignature` | `HashMismatch`; do not execute it |
| A7.2 | Change one byte of an installed app/uninstaller copy and check signature | `HashMismatch`; never overwrite the installed file to test this |
| A7.3 | Run `verify-install.ps1` against a hash-mismatched installer | Refuses before `Start-Process`; exit 1 |
| A7.4 | Try an unsigned local build under SAC | SAC blocks it; record the event; do not disable SAC |
| A7.5 | After the certificate exists, sign a throwaway copy **without** `/tr` and run `sign-release -Verify` | Rejected: `no timestamp` / not valid release evidence; discard the copy |
| A7.6 | Check the published installer with a wrong publisher string | Publisher check fails; do not loosen the expected string |

A7.5 is owner/signing-workstation work. It cannot be performed before the CA certificate exists, and
its throwaway signature must never be published or counted as release evidence.

## 11. A8 - SmartScreen and Smart App Control observation

1. Keep the VM's browser download path; do not strip Mark-of-the-Web.
2. Run the signed installer. Record the exact prompt, if any, with a screenshot and the time.
3. Check the Code Integrity operational log for a SAC/policy event:

```powershell
Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational' -MaxEvents 50 |
  Where-Object { $_.TimeCreated -gt (Get-Date).AddHours(-2) } |
  Select-Object TimeCreated,Id,LevelDisplayName,Message | Format-List
```

4. Re-check SAC state after install/uninstall. Do not claim a warning did not appear unless you
   observed the whole run; absence of a prompt is an observation, not a guarantee.
5. Record whether the publisher name shown by Windows matches the approved publisher exactly.

SmartScreen reputation is not guaranteed by a new OV/IV certificate. A warning is not automatically a
release failure, but a **block** is; capture it and stop.

## 12. Evidence assembly

After the install/uninstall observations, run the after capture elevated, then write the five
observations from `install-results.example.json` as real JSON booleans. Every value must be observed:

```json
{
  "installed": true,
  "launched": true,
  "backend_healthy": true,
  "first_run_completed": true,
  "uninstall_preserved_data": true
}
```

Then assemble, using the exact artifact path and a real tester name:

```powershell
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\capture-security-state.ps1 `
  -Output C:\evidence\after.json
powershell -ExecutionPolicy Bypass -File C:\CreatorOS-acceptance\scripts\build-sac-evidence.ps1 `
  -ReleaseVersion 1.0.0 `
  -Artifact C:\evidence\CreatorOS-Setup-1.0.0.exe `
  -Before C:\evidence\before.json -After C:\evidence\after.json `
  -InstallResults C:\evidence\install-results.json `
  -Tester '<real tester name>' -Date (Get-Date -Format 'yyyy-MM-dd') `
  -Output docs\evidence\v1.0.0-clean-sac.json
```

Exit 0 is required. A `FAIL` line means the evidence file is written but the gate will reject it; do
not edit it to pass. If the assembly refuses an input, fix the input and re-capture; never fabricate a
capture.

Package for review:

```text
C:\evidence\
  before.json
  after.json
  install-results.json
  v1.0.0-clean-sac.json
  installed-signature-audit.json / .md
  verify-install.log
  signature.txt
  screenshots\
  event-log.txt
  SHA256SUMS.txt (evidence package manifest)
```

Generate a SHA-256 manifest of every evidence file and send the manifest plus the files to the
reviewer. The reviewer checks `artifact_sha256` equals the published installer hash and that no
capture was taken on the audit machine (its SAC is off).

## 13. Gate order after acceptance

1. `scripts\release-gate.ps1 -Stage Artifact -ReleaseVersion 1.0.0 -ExpectedPublisher '<approved>'`
2. Publish the exact artifact and evidence package.
3. `scripts\release-gate.ps1 -Stage Release -ReleaseVersion 1.0.0 -ExpectedPublisher '<approved>' -EvidencePath docs\evidence\v1.0.0-clean-sac.json`
4. Re-download the published installer and compare its SHA-256 and signature.

The Release stage also requires the tag and a green CI run at HEAD; do not tag or publish until the
Artifact stage and this runbook have passed.

## 14. Stop conditions

- SAC is not `1`, or Defender/exclusions cannot be read cleanly.
- Installer signature is not `Valid`, has no timestamp, or the publisher is not the approved string.
- Installed app or uninstaller is unsigned/missing a timestamp.
- Any hash mismatch, tampered byte, or evidence field that does not match the artifact.
- A security prompt blocks installation and the only proposed fix is disabling a security feature.
- A data-loss or schema regression in upgrade/uninstall.
- A08 security findings not resolved or explicitly accepted by the owner in writing.

When blocked, preserve the VM snapshot, the exact error, the artifact hash and the event log. Do not
"retry with SAC off" and call it acceptance.
