# CreatorOS v1.0.0 — A08 independent technical subagent review

**Review label:** independent technical subagent review (not external certification)  
**Verdict: NOT APPROVED**  
**Target:** `d7b0ca54d022a3cc5931195828f8ac31c1f51369` compared with merge-base `ca01305a469f27c0159b65cb1f3ef4eeba125cb9`  
**Repository:** `D:\CreatorOS` (read-only)  
**Report:** `D:\P\wave5\A08-REVIEW-d7b0ca5.md`

## Executive summary

The target introduces substantial executable controls: app signing during `afterPack`, runtime backend hashes, exact subject comparisons, verified timestamp checks, broader secret checks, and unsigned CI build attestations. I independently confirmed the reviewed commit is exactly the requested target, ran the fast artifact-guard and release-policy tests from a temporary archive of that commit, and inspected the requested executable security files.

**Do not approve this target for release.** Two new defects are release-blocking:

1. **HIGH — `scripts/release-gate.ps1:510-539`: PE audit report is unauthenticated and insufficiently validated.** The gate trusts a local JSON file's self-asserted `release_ready`, count, installer hash and empty `failures` list; it never runs `audit-installer-pes.ps1`, checks the 68 individual file records/policies, or authenticates the report. A forged inventory can make the gate believe embedded app and uninstaller signatures were audited.
2. **HIGH — `.gitleaks.toml:16`: the RSA private-key header is allowlisted as a regex substring.** That pattern matches the standard header in a real RSA private-key finding as well as the fixture, suppressing detection of real RSA private keys. The all-history gitleaks check therefore cannot be relied on until this allowlist is narrowed to a file/path or exact test fixture.

Several A08 remediations are convincingly implemented but remain only partial because no CA-signed release artifact, production timestamp, production token path, or clean SAC/Defender evidence was available. A08-02 and A08-05 require owner actions, and other residuals remain open. Approval criteria are not met.

## Scope and handling

- Reviewed code at the exact target commit using `git show` and exported it with `git archive` to `D:\P\wave5\.a08-review-snapshot-d7b0ca5` to run the safe tests. No target repository files were edited.
- Read the required `docs/release/A08_FINDINGS_DISPOSITION.md` and `docs/release/evidence/A08-final-security-review-8849c34.md` from the target commit. The disposition is implementer-authored context, not proof of independent verification.
- Working tree was dirty before review, including a modification to the disposition file and added docs. These working-tree changes are not attributed to the target. The target commit itself equals the checked-out `HEAD`.
- No real certificate, PIN, private key, owner identity, signing operation, installer build, or node_modules scan was used.

## A08 disposition

The status assigned to each item is based on the target commit's executable controls and the safe checks actually run here. “Fixed-independently-verified” does not certify the external release conditions that are unavailable in this review.

| ID | Status | Independent assessment |
|---|---|---|
| A08-01 | **partially-fixed** | `after-pack.cjs` applies fuses, calls `signIf` before NSIS, and fails closed if a cert is present but signing fails (`app/desktop/build/after-pack.cjs:12-48`). Build passes thumbprint to electron-builder and subsequently verifies extracted app/uninstaller (`scripts/build-release.ps1:201-259`; `scripts/verify-installer-payload.ps1:124-158`). Static path addresses old build-order defect. No real CA-signed installer was built/re-extracted here, so end-to-end production signing remains unverified. Also the release gate can trust a forged PE audit report (new defect below). |
| A08-02 | **open-owner-action** | Disposition and evidence explicitly state the accepted 0.8.0 candidate is unsigned, no v1.0.0 signed artifact/tag exists, and the target is not release approval. No production certificate or clean-machine test was supplied. This cannot be closed by code. |
| A08-03 | **fixed-independently-verified** | Build computes clean status using full `git status --porcelain --untracked-files=all` and records commit/timestamp (`scripts/build-release.ps1:305-319, 359-385`); artifact gate requires provenance commit/timestamp equal current HEAD and `clean_tree:true` (`scripts/release-gate.ps1:561-602`). This closes the prior hard-coded-clean and regex-only source binding in code. Provenance itself is locally generated/unattested, so it is not protection from a compromised or malicious build host; that residual is covered under A08-08. |
| A08-04 | **partially-fixed** | `verify-installer-payload.ps1` extracts and checks app hash, app/uninstaller/outer signatures and timestamp verification; `audit-installer-pes.ps1` inventories PEs. But the release gate only trusts the unauthenticated report instead of validating its per-file contents or rerunning the audit (new HIGH defect). No actual final signed payload was independently tested. |
| A08-05 | **open-owner-action** | Evidence remains self-asserted JSON with booleans and no trusted collector signature/attestation. Target gate validates structure and local artifact hash, but cannot prove clean install, SAC state or Defender observations (`scripts/release-gate.ps1:635-755`). Requires a real independent clean-machine evidence process and owner/reviewer decision. |
| A08-06 | **partially-fixed** | ASAR integrity is enabled, required fuses are set, backend startup checks a tree hash, and packaged backend env override is ignored (`app/desktop/electron-builder.yml:60-65`, `app/desktop/build/after-pack.cjs:22-35`, `app/desktop/electron/main.cjs:470-491`, `app/desktop/electron/paths.cjs:52-64`). This is detection, not tamper prevention; user-owned per-user installation and unpacked files outside ASAR remain meaningful residuals. Also runtime walker skips symlinks/reparse entries (`app/desktop/electron/integrity.cjs:20-33`), so manifest coverage is not literally every filesystem object. No live tamper/launch negative test run in this review. |
| A08-07 | **partially-fixed** | Main artifact checks use case-sensitive exact subject equality (`scripts/release-gate.ps1:610-612`, `scripts/lib/artifact-guard.ps1:151-158`, `scripts/audit-installer-pes.ps1:173-188`). However, gate's expected subject remains caller/environment-supplied, not a reviewed immutable identity pin (`scripts/release-gate.ps1:468-472`). A08's substring defect is removed, but identity assurance still depends on owner-selected expected value and CA-issued certificate. |
| A08-08 | **partially-fixed** | Runtime hashes and Electron pin are enforced in build paths; CI has an opt-in unsigned build with provenance/SBOM attestation (`scripts/build-release.ps1:114-137, 235-239`; `.github/workflows/ci.yml:107-174`). CI attests an unsigned audit artifact, not a production signed release; local generated provenance is not a defense against a compromised build host. The target’s claim of successful external CI run was not independently queried/verified here. |
| A08-09 | **partially-fixed** | Release build rejects PFX environment aliases and requires thumbprint (`scripts/build-release.ps1:101-109`); signer imports PFX into store, signs by thumbprint, removes newly imported certs, and does not pass `/p` (`scripts/sign-release.ps1:191-222, 325-424`). Code is materially improved, but production hardware-token flow was not used/tested and direct `sign-release -Sign` still supports a PFX file path via `CSC_LINK`. No key material was requested or used. |
| A08-10 | **fixed-independently-verified** | Artifact/Release stages append a failing `release.bypass` gate when `-AllowDirty` or `-SkipNetwork` is used (`scripts/release-gate.ps1:816-818`), and final pass requires zero failures (`scripts/release-gate.ps1:821-831`). The static release-policy test also passes. I did not execute a release gate against actual release artifacts. |
| A08-11 | **partially-fixed** | HTTPS default, refusal of non-HTTPS relay upstream, timestamp verification with `signtool /tw`, and fail-closed build plumbing are present (`scripts/sign-release.ps1:42-47, 127-189, 224-266`; `scripts/tsa-proxy.cjs`; `scripts/lib/signature-verification.ps1`). The required public TSA/production certificate end-to-end path remains untested per the evidence document; do not treat local relay testing as external TSA verification. |
| A08-12 | **partially-fixed** | Release gate adds broad tracked-content/path checks and CI adds gitleaks history scanning (`scripts/release-gate.ps1:245-266`; `.github/workflows/ci.yml:95-105`). But `.gitleaks.toml:16` allows the universal `[REDACTED PEM HEADER]` header; because allowlist regexes match substrings of findings, real RSA key findings can be suppressed. This is a new HIGH issue in the secret scanning control. I did not run gitleaks; it is not installed in this environment. |
| A08-13 | **partially-fixed** | Action refs are pinned to commit SHAs and FFmpeg archive hash is checked; CI has release policy and unsigned build/attestation path (`.github/workflows/ci.yml:31-174`). It still has no protected CI signing/production release job, and its attested artifact is explicitly unsigned. A08-08 owner/build-host risk also remains. |

## New defects (not present in the prior A08 finding list)

### NEW-01 — HIGH — Release gate accepts a fabricated PE audit summary

**Location:** `scripts/release-gate.ps1:510-539`, especially 521-533.

The gate reads a JSON report and decides the PE audit passed based on schema string, hard-coded count of 68, installer name/hash, `release_ready`, first-party count, expected-publisher string, and an empty `failures` array. It does not validate the report's `files` array, reconcile every listed path/hash/status/policy, rerun `audit-installer-pes.ps1`, or verify a signature/attestation over the report. The report's `release_ready` and `failures` fields are untrusted claims. The report is even selected from a local `releases` directory or committed evidence fallback (`:515-518`).

**Impact:** an operator or compromised local build process can write a small JSON with those expected scalar values, the exact installer hash, and empty failures. A green inventory gate then no longer proves that the embedded app, uninstaller and vendor PEs were inspected. This undercuts the primary A08-01/A08-04 payload-signature control.

**Recommended fix:** in the artifact/release gate, independently run the PE audit against the exact installer and fail on nonzero exit, or verify a signed/attested audit report bound to exact installer digest and validate every file entry, count, path and policy. Do not use shape/claim checks as a substitute for audit execution.

### NEW-02 — HIGH — Gitleaks RSA key allowlist suppresses real private-key findings

**Location:** `.gitleaks.toml:8-17`, specifically line 16.

`regexes` includes the unanchored literal RSA PEM header `[REDACTED PEM HEADER]` to allow a fake test fixture. A real RSA PEM private key contains the same header. Gitleaks allowlist regex matching is substring-based for finding content, so this exact header matches real RSA private-key findings too, not just the known fixture. This defeats the private-key rule for the most common legacy PEM format and makes the claimed history scan incomplete.

**Recommended fix:** remove the header allowlist. Allowlist only the exact fixture by path plus a narrowly scoped exact test value, or use a path-scoped allowlist for the fixture. Add a safe config regression check using a non-secret synthetic pattern/harness, not an actual key.

## Safe checks run (exact command/result)

Commands used the isolated target archive under `D:\P\wave5\.a08-review-snapshot-d7b0ca5`; not the dirty working tree.

1. `powershell -NoProfile -ExecutionPolicy Bypass -File 'D:\P\wave5\.a08-review-snapshot-d7b0ca5\scripts\tests\artifact-guard.tests.ps1'`  
   **Result:** exit 0; `artifact guard self-test: 12 passed, 0 failed, 0 NOT RUN (12 cases)`. This included real host-signed Python executable acceptance and wrong-publisher refusal. (No signing performed.)
2. `powershell -NoProfile -ExecutionPolicy Bypass -File 'D:\P\wave5\.a08-review-snapshot-d7b0ca5\scripts\verify-release-policy.ps1'`  
   **Result:** exit 0; `RELEASE POLICY: PASS`.
3. `git -C /d/CreatorOS rev-parse HEAD d7b0ca54d022a3cc5931195828f8ac31c1f51369 ca01305a469f27c0159b65cb1f3ef4eeba125cb9`  
   **Result:** `HEAD` and requested target both `d7b0ca54d022a3cc5931195828f8ac31c1f51369`; merge-base input `ca01305a469f27c0159b65cb1f3ef4eeba125cb9`.
4. `git -C /d/CreatorOS merge-base ca01305a469f27c0159b65cb1f3ef4eeba125cb9 d7b0ca54d022a3cc5931195828f8ac31c1f51369`  
   **Result:** `ca01305a469f27c0159b65cb1f3ef4eeba125cb9`.
5. `git -C /d/CreatorOS diff --check ca01305a469f27c0159b65cb1f3ef4eeba125cb9 d7b0ca54d022a3cc5931195828f8ac31c1f51369`  
   **Result:** exit 2. Reported whitespace issues in documentation files: blank line at EOF in `docs/release/PRODUCTION_BUILD_CONFIG.md:171`; trailing spaces in `docs/release/evidence/A08-68-pe-inventory-0.8.0.md:6` and `docs/release/evidence/A08-WAVE6-FINAL-CLOSURE.md:3-7`. Not an executable security defect.

**Not run (intentional):** `release-gate.ps1` Artifact/Release against install artifacts, installer build, installer extraction using a release binary, any signing command, production TSA/token flow, gitleaks (not available), or node_modules scanning. No release artifact was supplied for independent examination; source evidence and prior report claims were not substituted for direct verification.

## Final determination

**NOT APPROVED.** There are two new unapproved HIGH control defects, A08-02/A08-05 remain owner actions, and multiple supposedly remediated controls lack final signed-artifact/owner verification. “Independent technical subagent review” is the review label only; this is not external certification, release approval, publisher validation, SAC/Defender acceptance, or legal approval.

---
**Evidence-copy redaction note:** the two quoted PEM header literals above were replaced with `[REDACTED PEM HEADER]` so the public repository does not carry a key-shaped string. No finding or conclusion was changed. The unredacted review is preserved outside the repository; its MD SHA-256 is `0779c13b36a39af9ff44db9ef90d2cd307af395dd8c5a2b036dd47295af8cc6b`.
