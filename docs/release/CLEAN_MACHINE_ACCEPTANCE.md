# Clean Windows acceptance - CreatorOS 1.0.0

**Status:** NOT RUN. The audit machine is not a clean SAC-enforced machine. This document is the
procedure the owner/tester must execute; it is not evidence by itself.

## 1. Machine

- Fresh Windows 11 x64 VM or physical machine, fully patched, no CreatorOS install.
- Smart App Control **on**: `VerifiedAndReputablePolicyState = 1` (0 is off, 2 is evaluation).
- Microsoft Defender real-time protection on, signatures current, **no** path/extension/process
  exclusions.
- No developer tools, Python, Node, Ollama, FFmpeg or pre-existing `%USERPROFILE%\CreatorOS` data root.
- One standard user for install/use; one separate standard user for the upgrade/uninstall leg.
- Take a VM snapshot before the test. Keep the browser download's Mark-of-the-Web.

Check, and stop if either line is wrong:

```powershell
$p = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue
$p.VerifiedAndReputablePolicyState   # must be 1
Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled, AntivirusEnabled, AMServiceEnabled
Get-MpPreference | Select-Object ExclusionPath, ExclusionExtension, ExclusionProcess
```

## 2. Capture the baseline

```powershell
mkdir C:\evidence
powershell -ExecutionPolicy Bypass -File .\scripts\capture-security-state.ps1 -Output C:\evidence\before.json
Get-FileHash .\CreatorOS-Setup-1.0.0.exe -Algorithm SHA256 | Tee-Object C:\evidence\installer.sha256.txt
Get-AuthenticodeSignature .\CreatorOS-Setup-1.0.0.exe | Format-List * > C:\evidence\installer-signature.txt
```

Compare the SHA-256 with the published `RELEASE_CHECKSUMS.txt` and the owner-approved value. Stop on a
mismatch; do not run the installer.

## 3. Install as the standard user

1. Double-click the signed installer. Record every SmartScreen/UAC prompt, including a warning, with
   a timestamped screenshot. Do not disable SAC or Defender to get past a prompt.
2. Choose the per-user install. Confirm the default path is
   `%LOCALAPPDATA%\Programs\CreatorOS`; no elevation is required for the app files.
3. Complete the first-run wizard. With the preferred external route, FFmpeg is a required
   **present-only** prerequisite (install it yourself under the data root or set
   `CREATOROS_FFMPEG_DIR`); Ollama is an explicit consent-based official download. Neither is bundled
   in this installer.
4. Open a project, import a small media file, start the backend, and confirm `/health/live`.

## 4. Verify the installed bytes and signatures

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify-install.ps1 -RequireSignature -KeepInstalled
powershell -ExecutionPolicy Bypass -File .\scripts\audit-signing-targets.ps1 `
  -InstalledRoot (Join-Path $env:LOCALAPPDATA 'Programs\CreatorOS') -RequireReleaseReady
```

Both the installed `CreatorOS.exe` and the NSIS-generated `Uninstall CreatorOS.exe` must be `Valid`
and timestamped with the exact publisher. The installer signature alone does not cover them.

## 5. Exercise the product

- Create a project, import media, generate a thumbnail/waveform/proxy; confirm no synthetic data.
- Check the local model lab reports Ollama absent/present truthfully; do not fake a model.
- Connect a test social account only if you control it; otherwise record the capability check as
  not run. Do not publish to a real audience.
- Confirm the vault encrypts at rest and that no secret appears in logs or the renderer.
- Confirm the app makes no telemetry call and binds local services to loopback.

## 6. Upgrade, uninstall and data preservation

The 0.8.0 installer is unsigned. On a SAC-enforced machine it may be blocked. That is a property of
the old artifact; do not disable SAC to force it. Use a separate upgrade snapshot and label the
result **non-SAC**.

1. On the upgrade snapshot, install 0.8.0, create data, and record database row counts/revisions.
2. Install signed 1.0.0 over it as the standard user.
3. Confirm one `version_changed` notification, media still plays, and no duplicate data root.
4. Run `verify-install.ps1 -RequireSignature -KeepInstalled`; record pre/post counts.
5. Uninstall with `verify-install.ps1 -RequireSignature -Uninstall`; confirm user data is preserved
   and the install tree is removed.

## 7. Capture the result

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\capture-security-state.ps1 -Output C:\evidence\after.json
powershell -ExecutionPolicy Bypass -File .\scripts\build-sac-evidence.ps1 `
  -ReleaseVersion 1.0.0 `
  -Artifact C:\evidence\CreatorOS-Setup-1.0.0.exe `
  -Before C:\evidence\before.json -After C:\evidence\after.json
```

Archive: `before.json`, `after.json`, `sac-evidence.json`, installer/blockmap hashes, installer
signature, installed app/uninstaller signatures, `verify-install.log`, event-log export, 10-14 real
screenshots and an evidence `SHA256SUMS.txt`. The owner/reviewer must inspect and sign the result.

## 8. Pass criteria

- SAC remains **on** throughout; no exclusion or protection was disabled.
- Defender real-time protection remained on; no detection was ignored.
- Installer, installed app and uninstaller are validly signed, timestamped and exact-publisher.
- The app starts, backend health passes, and a genuine media workflow completes.
- Upgrade preserves data; uninstall preserves the data root and removes the install tree.
- The recorded artifact hash equals the approved hash.

Any failure is **NOT READY**; do not publish and do not describe the result as SAC acceptance.
