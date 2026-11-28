# Production build and source-to-artifact provenance

**Status:** prepared runbook. The final v1.0.0 build has **not** been produced. The current artifact is
the accepted **0.8.0** installer, unsigned. No version bump, tag, signature or publication is performed
by this document.

## 1. Immutable inputs

| Input | Value |
| --- | --- |
| Accepted application code HEAD | `386d3220e28fdd56502f079e0e80d9a91657ac67` |
| Installer build commit (0.8.0) | `35924e536590c1aa61cab6f0bf2d418363f7f3c1` |
| Accepted docs HEAD / PR #7 | `8849c3432867d7457bada5c6e1da9c13a97c1e95` (PR #7 merged as `ca01305`) |
| Wave 6 remediation HEAD / PR #8 | `670ff48e5970be08feb2952c60f6bb4f90c57eb1` (latest code commit) |
| Branch / PR | `release/v1.0.0-readiness`, draft PR #8, base `main` |
| Desktop version | `0.8.0` in `app/desktop/package.json`, backend and settings |
| 0.8.0 installer | `CreatorOS-Setup-0.8.0.exe`, 139,882,940 bytes, SHA-256 `a45ffb1e4e499a9c1ae055232774d339e8fe109f52717cf5b42befa7c66d7352`, unsigned |
| 0.8.0 payload | 2,645 files, 62,520,376 bytes, tree `0475d2b19897da44df336280b86ef4f44637ec0a8d1a282253d6fcc49d549941` |
| 0.8.0 runtime manifest | SHA-256 `e6b25a84725b2bf3375131fc36f5b4757aa64430c35251da8e95f50ef2ff7b0d` |
| CI at accepted code | run `45995301334` at `386d322`, success |
| CI at Wave 6 remediation | run `46187421347` at `670ff48`, success end to end (backend, desktop, policy, unsigned build, 68-PE audit, artifact upload, provenance and SBOM attestations) |
| Wave 6 CI audit artifact | `CreatorOS-Setup-0.8.0.exe`, SHA-256 `4641ee50ef154edee66a493f8dd984be674db51e150e4ea6974584d0d04efb48`, unsigned, GitHub artifact `15280830304`; provenance attestation `73529845`, SBOM attestation `73529851` |

The accepted 0.8.0 installer was built at `35924e5` and predates the Wave 6 security changes; it is
preserved as the accepted baseline, not as a remediated release candidate. The final 1.0.0 commit will
be a **new** commit after the owner authorises the version bump and the certificate is present. It must
be built from that commit, not from a working tree that has uncommitted changes.

## 2. Build host

| Requirement | Value |
| --- | --- |
| OS | Windows 11 x64, current security updates |
| CPU/RAM/disk | 4 cores / 16 GB / at least 25 GB free |
| PowerShell | 5.1 (the release scripts are pinned to it) |
| Node.js | the version in the repository's tooling contract; `pnpm install --frozen-lockfile` in `app/desktop`; `build-release.ps1` materialises the exact Electron 45.4.1 runtime before verifying its hashes |
| Python | 3.12.10 x64, `app/backend/.venv` created from `requirements-runtime.lock`; `packaging==26.3` for `backend_lock.py` |
| Windows SDK | `signtool.exe` present (x64 signing tools) |
| Certificate | CA-issued code-signing certificate in `Cert:\CurrentUser\My` with private key on hardware |
| Network | available for npm/pip/SBOM and timestamp authorities; no untrusted proxy |
| Secrets | none in the tree; token PIN entered locally; no PFX on disk |

Before building:

```powershell
git fetch --all --tags
git switch --detach <release-commit>
git status --porcelain --untracked-files=all  # must print nothing
git rev-parse HEAD                             # record this exact SHA
git rev-parse "HEAD^{tree}"                    # record this tree SHA
powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Check
```

`-Check` must show a CA-issued certificate with a private key and a usable `signtool.exe`. A self-signed
certificate or a missing timestamp tool stops the release build.

## 3. Version and dependency lock

The version must match in all three places, otherwise `build-release.ps1` refuses:

- `app/desktop/package.json` `version`;
- `app/backend/pyproject.toml` `version`;
- `app/backend/src/creatoros/core/settings.py` `version`.

For v1.0.0 the owner authorises the bump in one commit; the bump is **not** part of this operations
work and no version has been changed here. `package-lock.json` and the Python lock/requirements must be
committed and unchanged at build time. Install the desktop dependencies with `npm ci` **before** the
build; `build-release.ps1` invokes the local `tsc`, `vite` and `electron-builder` binaries and does not
run `npm install`. Do not use a floating `npm install` tree on the release host.

## 4. Exact build command

Run from the repository root, with the hardware token inserted:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-release.ps1 `
  -CertificateThumbprint '<thumbprint>' -RequireSignature
```

Do **not** pass `-SkipBackend` for the final build: the signed CPython payload, pruned `site-packages`
and runtime manifest must be rebuilt and re-verified from the exact commit. `-SkipIcons` is allowed
only if the committed icons are unchanged and the owner accepts reusing them.

`build-release.ps1` performs, in order:

1. icon generation unless `-SkipIcons`;
2. pinned Electron check: `verify-electron-runtime.ps1` requires exact Electron 45.4.1, the committed
   `electron-runtime.hashes.json` digest/size, and `electronDist: node_modules/electron/dist`;
3. signed CPython 3.12.10 backend payload, pruning and RECORD/metadata checks;
4. renderer typecheck and Vite build;
5. electron-builder installer: with a thumbprint, `build-release.ps1` starts the loopback HTTPS TSA
   relay and overrides `signtoolOptions.timeStampServer`/`rfc3161TimeStampServer`; the `afterPack`
   hook signs `CreatorOS.exe` **before** NSIS compresses it, and the thumbprint passed to
   `--config.win.signtoolOptions.certificateSha1` makes electron-builder sign the **embedded
   uninstaller** at pack time. Both use `/fd sha256 /tr <relay> /td sha256`;
6. `sign-release.ps1` re-signs the outer installer (and a loose app copy only as a fallback), then
   verifies the signature, chain and RFC 3161 timestamp;
7. `verify-installer-payload.ps1 -RequireSignature` extracts the app and uninstaller from the finished
   installer, compares the app hash with `win-unpacked`, and verifies both signatures/timestamps;
8. `SHA256SUMS.txt` with size annotations.

Electron-builder is configured with `signAndEditExecutable: false`; CreatorOS signs the app shell and
installer itself. The app and uninstaller cannot be signed after the installer is built, which is why
the `afterPack` hook and the thumbprint must be present during the build.

## 5. Required post-build verification

All commands must exit 0:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Verify `
  -Path releases\1.0.0\CreatorOS-Setup-1.0.0.exe
powershell -ExecutionPolicy Bypass -File scripts\verify-installer-payload.ps1 `
  -Installer releases\1.0.0\CreatorOS-Setup-1.0.0.exe -RequireSignature
powershell -ExecutionPolicy Bypass -File scripts\audit-installer-pes.ps1 `
  -Installer releases\1.0.0\CreatorOS-Setup-1.0.0.exe -RequireReleaseReady
powershell -ExecutionPolicy Bypass -File scripts\audit-signing-targets.ps1 -RequireReleaseReady
powershell -ExecutionPolicy Bypass -File scripts\collect-release-evidence.ps1 `
  -Version 1.0.0 -Publisher '<approved publisher>' -RequireSigned
powershell -ExecutionPolicy Bypass -File scripts\release-gate.ps1 `
  -Stage Artifact -ReleaseVersion 1.0.0 -ExpectedPublisher '<approved publisher>'
```

`collect-release-evidence.ps1` re-hashes the installer, SBOMs, runtime inventory, runtime manifest and
signing audit; reads the signature and timestamp; compares the artifact hash and source commit to the
checked-out HEAD; requires `clean_tree:true`; and fails unless the full publisher subject matches exactly.
It writes `releases\1.0.0\release-evidence-1.0.0.json` by default.

Expected installer-inclusive audit state for a correct build: **68 PE files**, the installer, `CreatorOS.exe`
and `Uninstall CreatorOS.exe` valid and timestamped, vendor/Python bytes unchanged, 0 policy failures.
The 21 unsigned vendor files are seven NSIS plugin DLLs, five Electron DLLs, eight native `.pyd` files and
`resources\elevate.exe`; they keep their upstream bytes and are never re-signed. After a clean install,
`audit-signing-targets.ps1 -InstalledRoot ... -RequireReleaseReady` additionally checks the installed
app and generated uninstaller. The NSIS plugin DLLs are inside the signed installer and are not
separately CreatorOS-signed.

## 6. Source-to-artifact map

| Layer | Bound by | Where recorded |
| --- | --- | --- |
| Source commit/tree | `git rev-parse HEAD` / `HEAD^{tree}`, clean tree (no modified or untracked non-ignored files) | `release-provenance.json`, `release-evidence-1.0.0.json` |
| Python/npm dependency sets | lockfiles, `pyproject.toml`, `app/desktop/pnpm-lock.yaml` | source/artifact SBOMs |
| Electron runtime | exact `electron` 45.4.1, `electron-runtime.hashes.json` SHA-256/size, `electronDist` path; the package is a downloader with no postinstall, so `build-release.ps1` materialises it before verification | `verify-electron-runtime.ps1` output; source SBOM |
| Backend payload | 2,645-file tree hash and file count | `runtime-inventory.json`, artifact SBOM property |
| Runtime manifest | committed `app/backend/runtime-manifest.json` SHA-256 | provenance + collector check |
| Installer bytes | SHA-256 and size | `SHA256SUMS.txt`, provenance, collector, audit |
| Signer | Authenticode subject/issuer/serial/thumbprint, timestamp | `release-evidence-1.0.0.json` |
| PE inventory | every installer-inclusive PE status/policy/hash | `releases/1.0.0/A08-68-pe-inventory-1.0.0.json` (generated; baseline `docs/release/evidence/A08-68-pe-inventory-0.8.0.json` preserved) |

The artifact SBOM binds the payload tree hash; the runtime inventory independently walks the payload
and must agree. No hand-written hash is accepted: the collector re-computes every file it names.

## 7. What changes after acceptance

Once the exact installer has passed the clean-machine runbook, it is frozen. A rebuild, re-sign, SBOM
regeneration or config change produces new bytes and requires a new artifact hash and a new acceptance
run. Do not reuse the prior SAC evidence.

The 0.8.0 baseline provenance is retained as historical evidence only. It is unsigned and does not
satisfy the release gates.

## 8. Prohibited shortcuts

- Building from a dirty tree or from a `win-unpacked` directory copied out of another build.
- Signing only the installer after the build; the embedded app and uninstaller would remain unsigned.
- Treating a loose `win-unpacked\CreatorOS.exe` signature as proof that the installer's embedded app is signed.
- Signing a vendor binary (Python, Electron, Microsoft DLLs) and overwriting its vendor signature.
- Replacing the installer after acceptance, even for a documentation-only change.
- Recording `clean_tree: true` by hand; the build checks tracked **and untracked non-ignored** changes and stamps the computed value.
- Publishing a build produced with `-RequireSignature` omitted or with a self-signed certificate.

