# Production build guide - CreatorOS 1.0.0

**Use this only after the owner has approved the exact source, certificate and distribution routes.**
The current tree has no 1.0.0 release artifact.

## 1. Toolchain

| Tool | Version/notes |
| --- | --- |
| Windows | Windows 10/11 x64 |
| Node.js | 24 in CI; a current Node 24 LTS locally |
| pnpm | 12, via `pnpm/action-setup` or Corepack |
| Python | 3.12.x for the backend build; the payload uses signed CPython 3.12.10 |
| Windows SDK | `signtool.exe` 10.0.26100 or the recorded version |
| PowerShell | Windows PowerShell 5.1 or PowerShell 7 |
| Network | GitHub, package registries, Electron distribution, TSA on 443 for signing |

## 2. Clean checkout

```powershell
git clone https://github.com/medltf9-oss/CreatorOS.git CreatorOS-release
cd CreatorOS-release
git checkout <APPROVED_COMMIT>
git status --porcelain --untracked-files=all   # must be empty
```

## 3. Install inputs

```powershell
cd app\desktop
pnpm install --frozen-lockfile
cd ..\..

python -m venv app\backend\.venv
app\backend\.venv\Scripts\python.exe -m pip install --disable-pip-version-check packaging==26.3
app\backend\.venv\Scripts\python.exe -m pip install --disable-pip-version-check -r app\backend\requirements-runtime.lock
app\backend\.venv\Scripts\python.exe -m pip install --disable-pip-version-check -e app\backend --no-deps
```

Electron 45.4.1 has no npm postinstall. `build-release.ps1` materialises the exact runtime with the
package's `install.js` and verifies `electron-runtime.hashes.json`; do not rely on a bare
`pnpm install` to populate `node_modules\electron\dist`.

## 4. Test before packaging

```powershell
cd app\backend; .\.venv\Scripts\python.exe -m pytest -q; cd ..\..
cd app\desktop; pnpm typecheck; pnpm test; pnpm build; cd ..\..
pwsh -NoProfile -File scripts\verify-release-policy.ps1
```

Expected baseline: backend 1,693 passed/9 skipped; desktop 233 passed; policy PASS. A change in those
numbers must be explained, not waived.

## 5. Build

Unsigned local audit (never publish):

```powershell
pwsh -NoProfile -File scripts\build-release.ps1 -Version 1.0.0 -SkipIcons
```

Signed release (only with an approved certificate):

```powershell
pwsh -NoProfile -File scripts\build-release.ps1 -Version 1.0.0 `
  -CertificateThumbprint <THUMBPRINT> -RequireSignature
```

The build refuses a dirty tree, a PFX environment variable, a version mismatch, an unsigned
embedded app/uninstaller, a failed 68-PE audit, or a failed timestamp. It writes the installer,
blockmap, `SHA256SUMS.txt`, three SBOMs, runtime inventory and release provenance under
`releases\1.0.0\`.

## 6. Post-build checks

```powershell
$i = 'releases\1.0.0\CreatorOS-Setup-1.0.0.exe'
Get-FileHash $i -Algorithm SHA256
& signtool verify /pa /all /tw /v $i
pwsh -NoProfile -File scripts\verify-installer-payload.ps1 -Installer $i -RequireSignature
pwsh -NoProfile -File scripts\audit-installer-pes.ps1 -Installer $i -RequireReleaseReady `
  -OutputJson docs\release\evidence\FINAL-68-PE-INVENTORY.json
pwsh -NoProfile -File scripts\release-gate.ps1 -Stage Artifact -Artifact $i `
  -ExpectedPublisher '<EXACT SUBJECT>'
```

Attach the exact command output to the release ticket; do not paraphrase a failure as a pass.

## 7. CI path

The GitHub Actions workflow runs backend, desktop, release policy and a pinned gitleaks secret scan on
every push/PR. The opt-in `build_installer` job builds unsigned, audits 68 PEs, uploads the artifact and
requests build-provenance/SBOM attestations. It is **not** a signing or release job. A signed build
still requires the owner's token/HSM and a protected machine.

## 8. Failure handling

- Keep the failed output and the exact commit; do not rebuild over it silently.
- Fix the defect, add a regression test, and rerun the full suite.
- If the failure is owner-only (certificate, clean machine, legal route), stop and record **BLOCKED**.
- Never disable ASAR integrity, fuses, SAC, Defender or signature checks to make a build pass.
