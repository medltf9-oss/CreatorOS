## Summary

Wave 6 A08 remediation and final release-readiness closure for CreatorOS. This PR does **not**
publish, tag, sign with a CA certificate or approve v1.0.0. It preserves the accepted Wave 1-5 work
and the public 0.8.0 baseline while adding the missing security controls and a truthful release gate.

**Verdict: NOT READY** - see `docs/release/FINAL_RELEASE_VERDICT.md`.

## Security changes

- Exact, case-sensitive publisher verification in `scripts/lib/artifact-guard.ps1`
  (`-ExpectedPublisher`), with real-signed-fixture accept and wrong-subject refusal tests (12/12).
- Pinned gitleaks 8.30.1 CI install (digest-verified) plus `.gitleaks.toml` exact-fixture allowlist; local
  full-history scan reports 0 findings. The RSA-header allowlist was removed after independent review.
  The committed review copy redacts two quoted PEM headers, and `.gitleaksignore` pins only that one
  historical unredacted commit/file/rule/line.
- The release gate now **re-runs** the 68-PE audit against the exact installer and reconciles every
  file record instead of trusting a pre-existing JSON report.
- Existing release policy, ASAR integrity, fuses, backend tree digest, timestamp `/tw` checks,
  PFX/argv refusal, clean-tree provenance remain intact.
- CI keeps all actions commit-SHA pinned and retains opt-in unsigned build/provenance/SBOM attestations.

## Evidence

- Backend: **1,693 passed, 9 skipped**; desktop: **233 passed, 0 failed**; combined 1,926/9.
- Release policy: **PASS**.
- Artifact guard self-test: **12 passed, 0 failed**.
- Independent technical subagent review of `d7b0ca5`: **NOT APPROVED**, two HIGH defects found and
  fixed in `2df1475`. Focused re-review: **APPROVED closing both**, conditional on the CI history scan
  (local scan is 0). A later hardening review returned **CHANGES REQUIRED** (two MEDIUM, no HIGH); the
  fixes are at `fe24ec3`/`a8fc13c`; a focused review **APPROVED** the final one-line guard (LOW
  obfuscated-regex residual). A final review **APPROVED** the redacted-evidence binding at `7e0ee38`.
  Code-control approval only; not external certification and not release approval.
- CI at `670ff48` (code-bearing): run **`46187421347` SUCCESS**, including unsigned build and
  68-PE reconciliation; artifact SHA-256 `4641ee50...fb48`, **unsigned**.
- CI at docs-only `949dada`: run **`46189979002` SUCCESS**.
- CI at final code/test head `1c3a3c0`: run **`46201364954` PASS** (backend, desktop, release policy,
  secret scan); unsigned build skipped by design.
- 68-PE baseline: 68 total, 44 valid vendor signatures, 24 unsigned, 3 first-party, 21 vendor-allowed.
- SBOMs: source 48, prerequisites 3, artifact 51.
- GitHub attestations `73529845` (provenance) and `73529851` (SBOM) are CI provenance only, not
  Authenticode and not release approval.

## Explicit blockers (owner-only)

- Publicly trusted code-signing certificate, exact legal publisher identity and hardware token/HSM.
- Clean Windows 11 machine with Smart App Control enforced and Defender active, no exclusions.
- FFmpeg GPLv3 distribution decision; Ollama redistribution decision; both remain
  `approved_for_bundling: false`.
- Independent review of the exact signed artifact; no approval exists.
- Owner publication approval naming the exact SHA-256 and reviewer.

The consolidated checklist is `docs/release/OWNER_ACTION_PACKAGE.md`. Do not merge this PR as a
release approval; merge only the remediation, then follow the signing/acceptance gates.

## Test plan

- [x] `python -m pytest -q` (seeded root)
- [x] `pnpm typecheck`, `pnpm test`, `pnpm build`
- [x] `pwsh -NoProfile -File scripts/verify-release-policy.ps1`
- [x] `powershell -File scripts/tests/artifact-guard.tests.ps1`
- [x] `gitleaks git . --log-opts=--all --config .gitleaks.toml` (full history, 0 findings)
- [ ] CA-signed build and `/tw` verification on a network permitting public TSA
- [ ] Clean SAC-on acceptance
- [ ] Independent review of the signed artifact

## Release state

No tag, no GitHub release, no installer upload, no version bump. The public release remains 0.8.0
source-only. This PR is a draft until the owner has reviewed the blockers.
