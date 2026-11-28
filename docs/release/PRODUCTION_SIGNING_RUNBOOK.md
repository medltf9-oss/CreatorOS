# Production signing runbook - CreatorOS 1.0.0

**Audience:** the owner or a release engineer acting under the owner's written authority.
**Status:** production path implemented and locally exercised only with throwaway certificates.
No CA-issued certificate exists yet. This runbook does not create one and does not authorise release.

## 1. Prerequisites

| Item | Requirement |
| --- | --- |
| Build host | Windows 10/11 x64, current, no untrusted tooling, full disk encryption recommended |
| Certificate | Publicly trusted Code Signing certificate in a hardware token/HSM or CA signing service |
| Token middleware | Vendor driver installed and the certificate visible in `Cert:\CurrentUser\My` |
| Windows SDK | `signtool.exe` 10.0.26100 (or the version recorded in the build evidence) |
| Timestamp | RFC 3161 HTTPS endpoint, default `https://timestamp.digicert.com`, reachable on port 443 |
| Source | Clean clone of the approved commit; no uncommitted or untracked files |
| Secret handling | No PIN, PFX password, private key or `CSC_*` environment variable in the repository or argv |

## 2. Freeze the identity

Record these values in the release ticket before signing:

- exact certificate subject, as it will appear in Windows (`CN=..., O=..., C=...`);
- leaf certificate SHA-1 thumbprint (public);
- issuer, serial, `NotBefore`, `NotAfter`;
- Code Signing EKU present;
- expected timestamp authority URL.

`scripts/sign-release.ps1` and `scripts/build-release.ps1` accept a **thumbprint**, not a PFX path.
`build-release.ps1` refuses `CSC_LINK`, `WIN_CSC_LINK`, `CSC_KEY_PASSWORD` and
`WIN_CSC_KEY_PASSWORD`; a PFX must not be used for a production build.

## 3. Preflight certificate check

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Check
```

The check prints candidate certificates and exits non-zero if no usable Code Signing certificate is
present. Confirm the thumbprint and subject visually. Do not continue if more than one unexpected
certificate is present.

## 4. Build from the exact approved source

```powershell
git clone https://github.com/medltf9-oss/CreatorOS.git CreatorOS-release
cd CreatorOS-release
git checkout <APPROVED_COMMIT>
git status --porcelain --untracked-files=all   # must print nothing

cd app\desktop
pnpm install --frozen-lockfile
cd ..\..

python -m venv app\backend\.venv
app\backend\.venv\Scripts\python.exe -m pip install --disable-pip-version-check packaging==26.3
app\backend\.venv\Scripts\python.exe -m pip install --disable-pip-version-check -r app\backend\requirements-runtime.lock
app\backend\.venv\Scripts\python.exe -m pip install --disable-pip-version-check -e app\backend --no-deps

powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-release.ps1 `
  -Version 1.0.0 `
  -CertificateThumbprint <THUMBPRINT> `
  -RequireSignature
```

The build materialises the exact Electron 45.4.1 distribution, verifies the pinned Python payload,
enables the Electron fuses and ASAR integrity, and invokes electron-builder with the certificate
thumbprint. The `afterPack` hook signs `CreatorOS.exe` **before** NSIS compresses it; electron-builder
signs the generated uninstaller; `sign-release.ps1` then signs the outer installer. The build refuses
to finish if the embedded app/uninstaller are unsigned, if the 68-PE inventory fails, if the tree is
dirty, or if timestamp verification fails.

## 5. Timestamp handling

SDK 10.0.26100 `signtool /tr` rejects a literal `https://` URL in this environment. The build starts
a loopback HTTP-to-HTTPS relay (`scripts/tsa-proxy.cjs`) and passes its loopback URL to signtool; the
relay forwards only to the fixed HTTPS upstream. The default upstream is DigiCert RFC 3161. A direct
builder invocation with an HTTPS URL fails closed with `Invalid Timestamp URL`; it does not fall back
to insecure HTTP.

Requirements:

- port 443 egress to the chosen TSA from the build host;
- no HTTP-only fallback;
- `signtool verify /pa /all /tw` must accept the token and chain.

If 443 egress is blocked, stop. Do not publish an untimestamped signature. Test the relay on a network
that permits the TSA before the production run; a local TLS test is not public-TSA evidence.

## 6. Verify the finished installer

```powershell
$installer = 'releases\1.0.0\CreatorOS-Setup-1.0.0.exe'
$publisher = '<EXACT CERTIFICATE SUBJECT>'

Get-FileHash $installer -Algorithm SHA256
Get-AuthenticodeSignature $installer | Format-List *
& signtool verify /pa /all /tw /v $installer

powershell -NoProfile -ExecutionPolicy Bypass -File scripts\verify-installer-payload.ps1 `
  -Installer $installer -ExpectedPublisher $publisher -RequireSignature

powershell -NoProfile -ExecutionPolicy Bypass -File scripts\audit-installer-pes.ps1 `
  -Installer $installer -ExpectedPublisher $publisher -RequireReleaseReady `
  -OutputJson docs\release\evidence\FINAL-68-PE-INVENTORY.json
```

Expected result: the installer, embedded `CreatorOS.exe` and generated uninstaller are `Valid`,
timestamped and carry the exact subject; the full inventory has 68 PEs and no policy failures.
Vendor-unsigned files are allowed only by the documented 21-file vendor allowlist. A `NotSigned`
or `UnknownError` first-party file is a stop condition.

## 7. Signing evidence and cleanup

`sign-release.ps1` imports a PFX only for a throwaway test, signs by thumbprint, and removes only the
certificates it added in `finally`. Production uses the token/store directly. Never leave a PFX or
exported private key on the build host; never put a password on a command line.

Archive: installer, blockmap, `SHA256SUMS.txt`, three SBOMs, release provenance, 68-PE inventory,
timestamp token verification output and the clean-machine capture. Bind them to the exact commit in
`ARTIFACT_PROVENANCE.md`.

## 8. Stop conditions

- no certificate, expired certificate, missing Code Signing EKU, or wrong subject;
- token PIN prompt cannot be completed locally;
- no RFC 3161 timestamp or `/tw` failure;
- embedded app/uninstaller unsigned or app-hash mismatch;
- any first-party PE unsigned or any unexpected signer;
- dirty tree, missing SBOM, or provenance commit mismatch;
- no clean SAC-on acceptance and no independent review.

Stop means **NOT READY**, not "sign later".
