# Final release operations - CreatorOS v1.0.0

**Prepared:** 2026-11-27. **Mode:** final release operations, not a new product cycle.
**Release state:** **not released**. No v1.0.0 artifact, signature, tag, release or publication exists.
**Independent security review:** A08 report delivered; verdict **NOT APPROVED**; 13 findings.

This is the master record. It distinguishes what was actually completed, what is prepared and waiting,
and what only the owner can do. It does not change the application version and does not merge, tag,
sign or publish anything.

## 1. Executive status

| Area | State | Evidence |
| --- | --- | --- |
| Accepted Wave 1-5 work | Preserved | PR #7 merged as `ca01305`; Wave 6 work is draft PR #8 |
| Accepted 0.8.0 installer | Built, unsigned | 139,882,940 bytes, SHA-256 `a45ffb1e...d7352` |
| Application test suite | Passing on the Wave 6 working tree | 1,926 passed, 9 skipped, 0 failed (backend 1,693 / 9 skipped; desktop 233). Re-run at the exact signed commit |
| Release gate on unsigned baseline | **Fails, as expected** | The current audit artifact run returned 25 passed / 10 failed: no certificate, no signature/timestamp/publisher, non-release-ready PE inventory, stale accepted SBOM/provenance, and `release.bypass`; runtime-hardening, payload, interpreter and 68-PE checks passed |
| CI at latest Wave 6 commit | Passing, with attestations | run `46187421347` at `670ff48`: backend, desktop, release-security policy, unsigned build, 68-PE reconciliation, artifact upload and both provenance/SBOM attestations SUCCESS |
| Signing-target audit | Complete, installer-inclusive | 68 PE, 44 Valid, 24 NotSigned, 3 first-party required failures, 0 vendor-policy failures; `docs/release/evidence/A08-68-pe-inventory-0.8.0.json` |
| Independent A08 report | **Delivered, NOT APPROVED** | `docs/release/evidence/A08-final-security-review-8849c34.md`; 13 findings; 24 of 68 PE targets unsigned in its broader installer-inclusive count |
| A08 remediation | **Implemented in working tree, not independently re-reviewed** | afterPack fuses/app signing, ASAR integrity, runtime backend tree digest, complete 68-PE policy, canonical Python content hash pin (verified with pip and uv), exact provenance/publisher checks, store/token-only signing, HTTPS TSA relay, bypass gate, CI provenance/SBOM attestations; see `A08_FINDINGS_DISPOSITION.md` |
| CA-issued certificate | **Not present** | `sign-release.ps1 -Check` cannot pass; owner action |
| Clean SAC-enforced acceptance | **Not run** | Audit machine SAC=0; clean VM required |
| Final production build | **Not performed** | Correctly blocked on certificate, final commit and owner authorisation |

## 2. What was completed in this operations cycle

1. **Independent A08 report obtained and preserved.** The 42,438-byte report was copied verbatim to
   `docs/release/evidence/A08-final-security-review-8849c34.md` (SHA-256 `81b325df...3282`). Its verdict is
   **NOT APPROVED**; this cycle does not overturn it.
2. **Finding disposition recorded.** `A08_FINDINGS_DISPOSITION.md` maps A08-01..A08-13 to addressed,
   partially addressed, owner action or residual risk. It explicitly does not claim independent closure.
3. **All 68 installer PEs audited (A08-04/A08-01 scope).** `scripts\audit-installer-pes.ps1` extracts
   the outer installer, `app-64.7z` and `$R0`, verifies the embedded app hash, and classifies every PE
   with SHA-256, signer, timestamp and policy. Accepted 0.8.0 baseline: 68 PE, 44 Valid, 24 NotSigned
   (21 vendor-allowed plus installer/app/uninstaller). `docs/release/evidence/A08-68-pe-inventory-0.8.0.json`
   and `.md`; `-RequireReleaseReady` fails all three unsigned first-party images. The Electron 45.4.1
   input is separately pinned in `app/desktop/electron-runtime.hashes.json` and checked before packaging.
4. **Signing pipeline made fail-closed.** `sign-release.ps1` defaults to HTTPS DigiCert, refuses
   non-HTTPS targets, removed the insecure URL fallback list, and starts a loopback HTTP-to-HTTPS
   RFC 3161 relay (`scripts/tsa-proxy.cjs`) because SDK 10.0.26100 `signtool /tr` rejects HTTPS URLs.
   `electron-builder.yml` now sets SHA-256 and HTTPS `timeStampServer`/`rfc3161TimeStampServer`; a
   direct signed builder run fails closed with `Invalid Timestamp URL` instead of using HTTP.
   `build-release.ps1` starts the same relay and overrides both fields for the app, uninstaller and
   outer installer. The local TLS relay test passed; the public TSA remains untested because HTTPS 443
   egress is blocked. Signatures are verified with `signtool verify /pa /all /tw`; `-SelfTest` reports
   `SELF-TEST INCOMPLETE` when no TSA responds.
5. **App signed before packaging (A08-01).** `app/desktop/build/after-pack.cjs` is wired as electron-builder's
   `afterPack` hook. When a certificate is configured it calls `signIf` on `CreatorOS.exe` **before** NSIS
   compresses the app directory and throws if signing does not occur. This addresses the stale path where only
   the loose `win-unpacked` copy was signed after the installer already existed.
6. **Embedded uninstaller and payload verified.** `build-release.ps1` passes the thumbprint to electron-builder
   so the generated uninstaller is signed at pack time. `scripts\verify-installer-payload.ps1` extracts
   `app-64.7z` and `$R0`, compares the embedded app hash with the signed `win-unpacked\CreatorOS.exe`, and
   verifies the app, uninstaller and outer installer signatures and RFC 3161 timestamps. The 68-PE audit
   then checks every remaining installer PE and the release gate refuses a missing/stale report.
7. **Installed-tree verification extended.** `verify-install.ps1` checks the installed app signature and the
   generated uninstaller before removal under `-RequireSignature`.
8. **Exact provenance collector.** `scripts\collect-release-evidence.ps1` re-hashes the installer, SBOMs,
   runtime inventory/manifest and signing audit, records the source commit/tree and signer, and requires
   signature, timestamp, exact publisher and a release-ready audit. A 0.8.0 baseline was generated and
   correctly reports `release_ready: false`.
9. **Provenance anchored to HEAD (A08-03).** `build-release.ps1` now computes `clean_tree` from
   `git status --porcelain --untracked-files=all`; `release-gate.ps1` requires `source_commit` and
   `source_timestamp` to equal the checked-out HEAD/commit and requires `clean_tree:true`. The old 0.8.0
   baseline now fails with `source_commit 35924e5... is not the checked-out HEAD 8849c34...`.
10. **Publisher match made exact (A08-07).** The release gate and evidence collector now use `-ceq` against
    the full certificate subject; the installer-payload verifier also binds the embedded files to the outer signer. The owner must supply the full
    subject, not a name substring.
11. **Release bypass gates (A08-10).** `release-gate.ps1` now fails Artifact/Release when `-AllowDirty` or
    `-SkipNetwork` is used, so a bypassed run cannot print `RELEASE GATE: PASSED`.
12. **PFX/argv path removed (A08-09).** `build-release.ps1` rejects `CSC_LINK`/PFX outright and requires
    `-CertificateThumbprint` from the Windows store/token. `sign-release.ps1` imports a PFX into
    `CurrentUser\My` with `Import-PfxCertificate` (password from `CSC_KEY_PASSWORD`, not argv), signs by
    `/sha1`, and removes imported certificates in `finally`. No `signtool /f` or `/p` remains; the token
    path still needs a CA-issued certificate and production-machine test.
13. **Final acceptance runbook.** `FINAL_ACCEPTANCE_RUNBOOK.md` covers clean install, upgrade, repair,
    uninstall, offline/low-disk/non-admin/locale/restart, negative security tests and evidence assembly,
    including the embedded-payload verifier on the build host.
14. **Publisher identity package.** `PUBLISHER_IDENTITY_PACKAGE.md` is the fill-in CA form, hardware-token
    sequence and exact certificate acceptance criteria; procurement docs were corrected.
15. **External-component route prepared.** `EXTERNAL_COMPONENTS_FINAL.md` documents FFmpeg present-only
    and Ollama official-download, with no bundling, no code change and pending owner approval.
16. **Production build/provenance runbook prepared.** `PRODUCTION_BUILD_CONFIG.md` binds commit, tree, payload,
    SBOM, runtime manifest, installer and signer, and documents the afterPack/NSIS order.

## 3. What was tested, and what was not

| Test | Result | Release evidence? |
| --- | --- | --- |
| Throwaway self-signed afterPack + NSIS build | App signed before packaging; app, uninstaller and outer installer carried signatures/timestamps; embedded app hash matched; untrusted chain correctly rejected | **No** |
| `verify-installer-payload.ps1` on unsigned 0.8.0 | Failed closed: embedded app `NotSigned` | No; fails as expected |
| `verify-installer-payload.ps1` on self-signed test build | Found app/uninstaller/outer; all signed and timestamped; failed chain as expected | No |
| Release gate on 0.8.0 after provenance change | 7 failures including exact-HEAD provenance, certificate and all signature checks | No; baseline is unsigned |
| Full signed 1.0.0 build | **Not run** | **No** |
| Clean Windows 11 SAC install/upgrade/uninstall | **Not run** | **No** |

Self-signed tests used a temporary output directory and did not overwrite `releases/0.8.0`. They are not
release evidence and do not establish public trust, SmartScreen/SAC acceptance or a CA-issued subject.

## 4. What is prepared but not executed

| Item | Why not executed |
| --- | --- |
| Final 1.0.0 production build | No certificate, no authorised version bump; a signed build must be from the final commit |
| Authenticode signing and timestamp | No CA-issued private key/token |
| Installed app + uninstaller signature proof | Depends on the signed build |
| Clean Windows 11 SAC-enforced acceptance | No clean SAC machine; audit machine is unsuitable (SAC=0) |
| Upgrade 0.8.0 -> 1.0.0 with data | Depends on signed 1.0.0; 0.8.0 is unsigned and may be blocked by SAC |
| Artifact/Release gate | Artifact needs signed build; Release needs published tag + evidence |
| GitHub release, tag, announcement | Owner-only; prohibited in this cycle |
| Independent re-review of A08 fixes | The report predates the working-tree changes; a reviewer must test the final commit/artifact |

## 5. Current release blockers

1. **No publicly trusted code-signing certificate.** A self-signed test certificate is not a substitute.
2. **No signed installer/app/uninstaller.** The 0.8.0 installer and `CreatorOS.exe` are NotSigned; the
   embedded uninstaller is NotSigned. The complete audit counts 24 unsigned of 68 PE targets: the three
   first-party images plus 21 vendor/NSIS files that must stay unsigned.
3. **A08 verdict remains NOT APPROVED.** A08-02 and A08-05 are owner-only; A08-08 and A08-11 remain
   partial (build-host trust and upstream public TSA), and A08-12 remains residual. A08-13 is now
   CI-verified end to end, including both attestations. A08-01/A08-03/A08-04/A08-06/A08-07/A08-09/A08-10
   are addressed only in the working tree; none has been independently re-reviewed.
4. **No SAC-enforced acceptance evidence.** Smart App Control must be `1` on a clean machine; the current
   machine is `0` and cannot be edited into compliance.
5. **No final version/build.** A v1.0.0 release requires a deliberate version bump and a build from the
   resulting commit. Neither exists.
6. **Runtime integrity is detection, not prevention.** ASAR integrity and fuses are enabled and the
   packaged backend tree is hashed at startup, but the per-user install is owned by the user and can be
   replaced by its owner. CI now has static signing policy, an opt-in unsigned build/attestation job that
   succeeds, and both provenance/SBOM attestations for the audit artifact; the release is still built on
   a controlled workstation. These residuals require written owner acceptance.

## 6. Owner-only action checklist

Complete in this order. Each row is a hard prerequisite; none can be delegated to the coding agent.

| # | Action | Exact completion evidence |
| --- | --- | --- |
| O1 | Decide the legal publisher identity and exact Windows publisher subject; complete the top table in `PUBLISHER_IDENTITY_PACKAGE.md` | Filled package; no identity documents in the repo |
| O2 | Purchase the publicly trusted code-signing certificate and conforming hardware token (recommended: SSL.com IV + YubiKey FIPS; verify price/shipping at checkout) | CA order number, paid receipt, token serial |
| O3 | Complete the CA's identity/organisation validation; return the subscriber agreement in the owner's legal name | CA approval e-mail/portal state |
| O4 | Receive, inspect and activate the token; install the CA middleware; confirm the certificate has a private key and Code Signing EKU | `Get-ChildItem Cert:\CurrentUser\My` output; `certutil -verify`; token serial |
| O5 | Run `scripts\sign-release.ps1 -Check` on the build host; send the thumbprint, exact subject, issuer, serial, validity and public `.cer` to the release owner | Passing `-Check` output; public certificate only |
| O6 | Approve the external-component route in writing: FFmpeg present-only (no redistribution) and Ollama official-download, or direct a different route | Signed decision or issue comment; update `EXTERNAL_COMPONENTS_FINAL.md` status |
| O7 | Provide a clean Windows 11 x64 machine/VM with Smart App Control **enforced** (`VerifiedAndReputablePolicyState=1`), Defender on, no exclusions, no developer tools or prior CreatorOS | `before.json` with `sac.state=1`, `windows.clean_install=true`, empty exclusions |
| O8 | Authorise the 0.8.0 -> 1.0.0 version bump and the final release commit; PR #7 is already merged, so use draft PR #8 or open the final release PR as the owner decides | Version in three files; green CI at the final commit |
| O9 | Build the signed release with the token and `-RequireSignature`; confirm the embedded app/uninstaller verifier and 68-PE audit pass; do not publish yet | `release-provenance.json`, `release-evidence-1.0.0.json`, `A08-68-pe-inventory-1.0.0.json`, all post-build checks exit 0 |
| O10 | Run `FINAL_ACCEPTANCE_RUNBOOK.md` on the clean SAC machine against the exact installer hash; assemble `docs/evidence/v1.0.0-clean-sac.json` | Evidence package with matching SHA-256, screenshots, before/after captures, signature audit |
| O11 | Commission an independent re-review of the exact final commit/artifact against A08-01..A08-13; resolve or accept every finding in writing (the original A08 report already exists and is **NOT APPROVED**) | Re-review report, finding disposition, owner sign-off |
| O12 | Run `release-gate.ps1 -Stage Artifact`; authorise the tag/release; publish the exact accepted artifact; run `-Stage Release` and re-download verification | Gate output, tag, release URL, re-download SHA-256 |
| O13 | Approve legal/redistribution notices and release notes for the exact binary set | Approved `LICENSE`/`NOTICE`/release notes |

Nothing above is performed by this operations cycle. O1-O5 are the critical path; O7 can run in
parallel only after the clean image exists.

## 7. Release sequence (after owner actions)

```text
certificate + token (O1-O5)
        |
version bump / final commit (O8) --> clean CI
        |
signed build + embedded-payload verification + post-build checks (O9)
        |
Artifact gate (O12, first half)
        |
clean SAC acceptance (O7, O10) + independent re-review (O11)
        |
tag / publish exact artifact (O12)
        |
Release gate + re-download verification (O12)
```

Do not reorder acceptance before the signature, and do not tag before acceptance. A signed build that
fails acceptance does not get a second chance under the same hash.

## 8. Evidence register

| File | Meaning |
| --- | --- |
| `docs/release/WAVE5_RELEASE_REPORT.md` | Accepted Wave 5 work, D-5..D-13, gate and CI record |
| `docs/release/evidence/A08-final-security-review-8849c34.md` | Independent A08 report, preserved verbatim; NOT APPROVED |
| `docs/release/A08_FINDINGS_DISPOSITION.md` | Finding-by-finding disposition and re-review requirements |
| `docs/release/evidence/signing-target-audit-0.8.0.json` / `.md` | Current 60-PE release-tree audit; required failures |
| `docs/release/evidence/release-evidence-0.8.0.json` | Provenance baseline for the unsigned 0.8.0 build; `release_ready: false` |
| `docs/evidence/v1.0.0-clean-sac.json` | **To be produced** by the clean acceptance run |
| `releases/0.8.0/release-provenance.json` | 0.8.0 source/payload/SBOM binding |
| `releases/0.8.0/SHA256SUMS.txt` | 0.8.0 installer/blockmap hashes |
| `docs/release/SIGNATURE_INVENTORY.md` | Signing target policy and commands |
| `docs/release/SIGNED_RELEASE_PIPELINE.md` | Signing/build pipeline detail |
| `docs/release/PRODUCTION_BUILD_CONFIG.md` | Final build and source-to-artifact runbook |
| `docs/release/FINAL_ACCEPTANCE_RUNBOOK.md` | Clean-machine acceptance procedure |
| `docs/release/PUBLISHER_IDENTITY_PACKAGE.md` | Owner/CA identity and token package |
| `docs/release/EXTERNAL_COMPONENTS_FINAL.md` | FFmpeg/Ollama proposed route |

## 9. Explicitly not done

- No application version change; `app/desktop/package.json` remains `0.8.0`.
- No v1.0.0 installer, no self-signed "release", no signing of any release artifact.
- No git tag, GitHub release, upload, merge, or publication.
- No claim of SmartScreen reputation, Smart App Control acceptance, clean-machine success, independent
  security sign-off, or legal redistribution approval.
- No claim that the A08 working-tree changes are independently verified. The report's NOT APPROVED verdict
  stands until a re-review tests the final commit and CA-signed artifact.
- PR #7's accepted head is merged and unchanged. Wave 6 work is kept separate in draft PR #8 for owner review.

## 10. Bottom line

The build path is prepared and the A08-01 app-signing gap has a tested implementation, but the release is
still blocked. A08 says **NOT APPROVED**; there is no CA-issued certificate, no signed 1.0.0 artifact, no
clean SAC acceptance, and no independent re-review of the fixes. Producing or publishing a v1.0.0 artifact
before those facts change would be a false release claim.
