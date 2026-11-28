# v1.0.0 release gate matrix - final

**Status date:** 2026-11-28
**Release:** CreatorOS v1.0.0, Windows x64
**Code baseline:** `ea48fc046253bce1c8e38c861df0fd89b045304b` (exact-publisher guard, CI secret scan, fresh PE audit, RSA allowlist fix, trusted certificate chain, focused-review fixes)
**Artifact baseline:** accepted unsigned 0.8.0 at `35924e5`; CI-attested unsigned audit artifact at `670ff48`
**Public release:** none. The latest published release remains v0.8.0 source-only.

A gate passes only with evidence for the exact release commit **and** artifact. `FAIL`, `BLOCKED`,
`NOT RUN` and `UNKNOWN` all block publication. This matrix supersedes earlier status tables but does
not replace the underlying evidence files.

| # | Gate | Status | Evidence and what still closes it |
| ---: | --- | --- | --- |
| 1 | Source integrity | **PARTIAL** | Code tree at `ea48fc0`; `verify-release-policy.ps1` PASS. A final source-gate run and source SBOM must be produced at the eventual release commit. |
| 2 | CI on the exact commit | **PARTIAL** | Run `46187421347` at `670ff48` was green end-to-end, including unsigned build and attestations. Run `46189979002` at docs-only `949dada` was green. The new secret-scan job and `ea48fc0` need a fresh CI run. |
| 3 | Backend/frontend tests | **PASS at `670ff48`** | Backend 1,693 passed/9 skipped; desktop 233 passed; combined 1,926/9. No product code changed after `670ff48`; the RSA-fixture test passes 19/19 in `ea48fc0`. Re-run at final head. |
| 4 | Typecheck, build, lint, policy | **PASS at `670ff48`** | Typecheck, unit tests, production bundle, lint and release policy passed. New artifact-guard tests 12/12. |
| 5 | CA-issued certificate | **BLOCKED** | No certificate in the store; `sign-release.ps1 -Check` finds none. Owner must order and validate one. |
| 6 | Private-key protection | **BLOCKED** | No token/HSM/CA signing service exists. |
| 7 | Signature inventory | **PASS (baseline); NOT RUN on signed candidate** | 68 PEs: 44 valid, 24 unsigned, 3 first-party, 21 vendor-allowed, 0 policy failures. The gate now re-runs the audit and reconciles every record; regenerate on signed 1.0.0. |
| 8 | Authenticode on every CreatorOS PE | **NOT RUN (production)** | Throwaway self-signed test proved app/uninstaller/outer signing order. No CA signature. |
| 9 | RFC 3161 timestamp | **BLOCKED (public TSA)** | Fail-closed HTTPS relay exists; public 443 blocked in this environment. A real signed token/chain must be verified with `/tw`. |
| 10 | Publisher identity matches owner approval | **BLOCKED** | Exact subject not chosen. |
| 11 | Smart App Control enforced | **BLOCKED** | Audit machine reports `VerifiedAndReputablePolicyState = 0`; needs a SAC-on machine. |
| 12 | Defender active, no detection/exclusions | **UNKNOWN** | No clean-machine capture. |
| 13 | SmartScreen behaviour | **NOT RUN** | No signed/published asset. Record the actual prompt; do not promise no warning. |
| 14 | Clean install of exact artifact | **BLOCKED** | Depends on gates 5, 11 and a signed 1.0.0 installer. |
| 15 | App startup and health | **PASS for 0.8.0 payload; INSTALL NOT RUN** | Payload 2,645 files/62,520,376 B, 32 distributions, `/health/live`; no install of the signed candidate. |
| 16 | Prerequisites: versions, hashes, signatures, consent | **TOOLING PASS; FINAL NOT RUN** | `prerequisites.v1.json` pins Ollama 0.40.18 and FFmpeg/ffprobe 9.1; presence is stat-only; Ollama consent recorded. Verify exact bytes on the clean machine. |
| 17 | Data preservation across upgrade/uninstall | **PASS for superseded build; NOT RUN** | 17/17 result belongs to older `AD8B7772...`; rerun on signed 1.0.0, labelled non-SAC for the 0.8.0 leg. |
| 18 | FFmpeg rights | **BLOCKED** | GPLv3 build, `approved_for_bundling:false`; owner must approve present-only external route, verified download or compliant redistribution. |
| 19 | Ollama rights | **BLOCKED** | Official installer verified but `approved_for_bundling:false`; owner must approve official-source consent route or redistribution. |
| 20 | Offline/online payload measured | **BLOCKED (measured)** | Bundle total 2,314,435,908 B, 166,952,260 B over GitHub's 2 GiB limit. Preferred external route keeps installer ~140 MB. |
| 21 | SBOMs | **PASS for 0.8.0; NOT RUN for 1.0.0** | Source 48 (SHA `8722fbd7...`), prerequisites 3 (`eda64f9f...`), artifact 51 (`3442b0cc...`). Regenerate for signed 1.0.0. |
| 22 | Checksums for final assets | **PASS for 0.8.0 evidence; FINAL NOT RUN** | Baseline installer/blockmap hashes verified; no 1.0.0 assets. |
| 23 | Screenshots | **NOT RUN** | No 1.0.0 build. Capture 10-14 genuine screenshots from the installed candidate. |
| 24 | README/release metadata | **PARTIAL** | 0.8.0 README is accurate; 1.0.0 notes exist only as planned, not published. |
| 25 | Published asset re-downloaded and hashed | **BLOCKED** | No v1.0.0 release asset. |
| 26 | `v1.0.0` tag on approved commit | **BLOCKED** | Gates 5-25 not closed. |

## Summary

- **Passing now:** regression suite, typecheck/build/policy, CI at `670ff48`, 68-PE baseline, SBOMs
  for 0.8.0, artifact-guard tests, secret history scan.
- **Blocked by owner:** certificate/identity, clean SAC-on machine, FFmpeg route, Ollama route,
  independent review, release approval.
- **Blocked by absent artifact:** real Authenticode, public RFC 3161, SmartScreen, clean install,
  upgrade/uninstall, screenshots, published-asset verification, tag.
- **No gate 5-14 or 18-20, 23-26 passes.** Publication is not authorised.

**Final verdict: NOT READY.**
