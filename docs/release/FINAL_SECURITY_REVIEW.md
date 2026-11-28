# Final security review - CreatorOS v1.0.0

**Status:** **NOT APPROVED.**
**Prepared:** 2026-11-28 by the implementing agent for independent reviewer use.
**Code target:** `1c3a3c0c1a6678e81c6d4d92f12659e08a74c7af` (reviewed security code through `7e0ee38`; `1c3a3c0` is CI secret-scan delivery only)
**Prior independent review:** `docs/release/evidence/A08-final-security-review-8849c34.md`, verdict
**NOT APPROVED**, audited `8849c34` before the remediation.
**Independent technical subagent review of `d7b0ca5`:** **completed, NOT APPROVED**, with two new HIGH
defects (unauthenticated PE inventory; RSA-header gitleaks allowlist). Both were fixed in
`2df1475192e5ab9cce40c38fe8d34d2efbd388ae`.
**Focused independent re-review of `2df1475`:** **APPROVED for closing NEW-01 and NEW-02**, conditional
on confirming the CI history scan (R-1). Local full-history gitleaks after the fix reports 0 findings,
so R-1 did not reproduce. The later `8c9158f` hardening commit was then reviewed separately and
returned **CHANGES REQUIRED** (two MEDIUM, no HIGH). `fe24ec3` closed F-02 and partly closed F-01; `a8fc13c` makes the RSA guard separator-independent and
was **APPROVED** for closing F-01. Residual R-F01a: character-class or escape-obfuscated regexes can
still evade a substring tripwire; gitleaks CI remains the actual key detector. `ea48fc0` only rebinds
the helper hashes to the redacted evidence copy and adds one exact historical `.gitleaksignore`
fingerprint; the redacted evidence is committed separately at `7e0ee38`, and a clean checkout matches
both constants. A focused independent technical review **APPROVED** that evidence-binding delta
(commit `7e0ee38` only); later docs commits add reports, not security code. It does not change the
reviewed guard logic.
**Independent release approval:** none. No approval is claimed.

## 1. Independence statement

This document is an implementer's closure review. It is not an independent review, not external
certification and not a substitute for a reviewer re-testing the signed artifact. The preserved A08
report at `8849c34` predates every Wave 6 fix. Later independent technical subagent reviews examined
`d7b0ca5` and `2df1475`; they are code-control reviews, not artifact approval. A review of the exact
final artifact is still mandatory.

## 2. Scope and method

Reviewed the remediation range `ca01305..ea48fc0`: release gate, installer audit, payload verifier,
artifact guard, signing script, build script, electron-builder config, `afterPack` hook, Electron
main/preload/integrity/paths, CI workflow and the A08 evidence. Ran the fast negative tests in
`SECURITY_TEST_EVIDENCE.md`; did not build or CA-sign an installer, did not use a real certificate
or PIN, and did not claim a clean-machine result.

## 3. Finding disposition

Status vocabulary: **verified** (independent re-test), **addressed** (implemented + local test,
independent re-test pending), **partial**, **open-owner**, **open-residual**. No item is marked
verified by this document.

| ID | Severity | Final state | Evidence / residual |
| --- | --- | --- | --- |
| A08-01 | High | **Addressed; independent re-test pending** | `after-pack.cjs` signs the app before NSIS packaging; electron-builder signs the uninstaller; the audit verifies the embedded app hash. No CA-signed installer exists. |
| A08-02 | High | **Open - owner** | No certificate; accepted installer is `NotSigned` SHA-256 `a45ffb1e...d7352`. |
| A08-03 | High | **Addressed; re-test pending** | `clean_tree` computed from Git; gate requires exact HEAD/timestamp and `clean_tree:true`; generated manifest is ignored. |
| A08-04 | Medium | **Addressed; re-test pending** | Complete installer-inclusive 68-PE audit (44 valid vendor, 24 unsigned, 3 first-party, 21 vendor-allowed); the gate now re-runs the audit and reconciles all 68 records. Baseline only; no CA-signed artifact. |
| A08-05 | High | **Open - owner** | Audit machine SAC state 0; no SAC-on clean-machine capture. |
| A08-06 | High | **Addressed; re-test pending** | Fuses numeric, ASAR header verifier fail-closed, and packaged backend tree digest checked before vault/backend startup; packaged builds ignore `CREATOROS_BACKEND_DIR`. Detection, not prevention; ASAR integrity covers the header, not every file or `extraResources`. |
| A08-07 | Medium | **Addressed; full gate re-test pending** | Gate compares the exact subject with `-ceq`; new artifact-guard unit test accepts the real PSF subject and refuses a wrong one. No CA subject exists to test end-to-end. |
| A08-08 | Medium | **Partial - owner residual** | Hash-pinned Python/Electron and protected CI provenance exist; no hardware-bound production build, reproducible-build proof or independent clean-clone audit. Build-host compromise remains a residual risk the owner must accept in writing or fund. |
| A08-09 | Medium | **Partial - token path unverified** | PFX environment variables are refused for release builds; store/token thumbprint is the only path; PFX import cleanup is snapshotted; the gate now requires a trusted `X509Chain`, so a self-signed certificate cannot pass. No hardware token exists to test. |
| A08-10 | Low | **Addressed; re-test pending** | Artifact/Release reject `-AllowDirty`/`-SkipNetwork`; bypass booleans are recorded and cannot report success at release stage. |
| A08-11 | Medium | **Partial - external network** | HTTPS relay and `/tw` enforcement are implemented; public TSA 443 is blocked here, so a real public RFC 3161 token is unverified. |
| A08-12 | Low | **Addressed; independent re-test pending** | Pinned gitleaks job on every push/PR; exact-fixture allowlist; full-history local scan 0 findings. |
| A08-13 | Low | **Addressed for CI evidence; release path still owner** | Actions pinned; opt-in unsigned build + provenance/SBOM attestations; Dependabot present; FFmpeg/Electron pins. CI is not a signing or release job. |

## 3a. Independent review's new HIGH defects and fix

| ID | Finding | Fix at `2df1475` | Residual |
| --- | --- | --- | --- |
| NEW-01 | `release-gate.ps1` trusted a local JSON report's self-asserted 68/44/3 counts and empty failures, so a forged report could skip the embedded app/uninstaller audit. | The gate deletes any old report, runs `audit-installer-pes.ps1 -RequireReleaseReady` against the exact installer, requires exit 0, then reconciles all 68 file records, unique paths, hashes/sizes, policy counts and the three first-party files (Valid, timestamped, exact publisher). | Re-review closed it. Residual R-4: the gate does not pass `-ExpectedApp`, so the embedded app is not hash-matched to `win-unpacked`; R-5: it runs the working-tree audit script, not a pinned copy. Re-test on the signed artifact. |
| NEW-02 | The gitleaks allowlist contained the generic RSA private-key PEM header, so a real legacy RSA key finding could be suppressed. | Header removed; the backend fixture builds it at runtime; a release-gate check refuses any future allowlist containing the header. Full-history scan after the fix: 0 findings at final head. | CI still runs after the push (no pre-commit hook), and gitleaks is not a substitute for key custody. |

A further hardening delta was made after the re-review: the gate previously accepted any certificate
whose issuer differed from its subject, including a self-signed test certificate present on the audit
machine. It now requires a trusted `X509Chain`; a freshly created self-signed code-signing certificate
was refused (`UntrustedRoot`), and the test certificate was deleted. This closes an A08-02/A08-09
false-pass but is not yet covered by an independent re-review.

The focused re-review **APPROVED the closure of NEW-01 and NEW-02** at `2df1475`. It raised three
non-high observations: R-1 (possible CI history false positive; local scan is 0), R-2 (the text
scanner skipped all `.gitleaks.toml` lines rather than only exact fixtures), and R-3 (the RSA guard
matched only the literal header). R-2 and R-3 were tightened in the `8c9158f` hardening commit, and the
gate now also refuses a self-signed/untrusted certificate chain.

A focused re-review of `8c9158f` returned **CHANGES REQUIRED** with two MEDIUM findings and no HIGH:
F-01, the RSA guard still missed a generic private-key allowlist regex and long separator runs; F-02,
the review-evidence exclusion was path-wide rather than exact. F-02 was closed at `fe24ec3` (exact
file plus line SHA-256); F-01 was only partly closed because the guard still had a 20-character limit.
`a8fc13c` replaces it with `(?i)PRIVATE.*KEY`, which rejects long separator runs; a focused review
**APPROVED** that one-line delta. Residual R-F01a (LOW): obfuscated regex forms can evade a substring
tripwire, but gitleaks CI remains the actual key detector. Committed independent-review copies redact
key-shaped PEM examples; each records its original hash, and `.gitleaksignore` pins only one historical
unredacted commit line. A later CI-only change installs gitleaks 8.30.1 directly and verifies its
published checksum, replacing a wrapper whose asset URL returned 404; it does not relax the scan.
Run `46201364954` at `1c3a3c0` passes backend, desktop, release policy and secret scan. No review has
approved an artifact or release.

## 4. New defects found in this pass

No new critical or high code defect was found in the fast review. The following residuals remain
material and are **not** waived:

- No signed artifact, certificate, token/HSM or public timestamp.
- No clean SAC-on/Defender-on install, upgrade or uninstall.
- No independent approval for a signed build or release. The `d7b0ca5` review rejected that commit; `8c9158f` required changes; only the later code deltas (`2df1475`, `a8fc13c`) and the evidence binding (`7e0ee38`) were approved, all code-control only.
- ASAR integrity does not authenticate every file inside the ASAR or `extraResources`.
- A same-user attacker on the build host can still influence inputs; hash pinning reduces but does
  not eliminate this.
- The GitHub attestations are provenance/SBOM statements, not Authenticode.

## 5. Verdict

**NOT APPROVED.** The code remediation is substantial and the fast controls pass, but the mandatory
independent review and every owner-only gate are still open. Publication, a 1.0.0 tag and any claim
of signed or independently approved status remain prohibited.

To change the verdict, a reviewer must re-test the exact final commit and CA-signed installer using
`docs/release/CLEAN_MACHINE_ACCEPTANCE.md`, `PRODUCTION_SIGNING_RUNBOOK.md` and
`V1_RELEASE_GATE_MATRIX.md`, then record a signed approval with no unapproved critical/high finding.
