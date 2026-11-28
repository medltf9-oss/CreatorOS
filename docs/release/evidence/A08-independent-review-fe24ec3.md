# CreatorOS — A08 focused re-review of fe24ec3 (delta only)

**Review label:** independent technical review (performed in-thread by the reviewing agent; no delegated subagent was spawned). Not certification, not release approval, not SAC/Defender acceptance, not owner sign-off.
**Verdict: CHANGES REQUIRED** (for this delta only)
**Target:** `fe24ec3aece5fce7deafd24335e8825b96d98b0c`, parent `8c9158f72f6a2538c66a9961f3789f6f1b86f582`
**Scope:** `git diff 8c9158f..fe24ec3 -- scripts/release-gate.ps1` only (+20/−5 lines, one file)
**Repository:** `D:\CreatorOS` (read-only; no edits, commits, builds, signing or publishing)
**Prior review:** `D:\P\wave5\A08-REVIEW-8c9158f.md`

## Claim-by-claim

| # | Claim | Result |
|---|---|---|
| 1 | RSA guard matches any `[REDACTED PEM HEADER]`, so generic regexes and long separator runs fail | **Partly met.** Literal, `RSA\s+[REDACTED PEM HEADER]-----`, `[REDACTED PEM HEADER]`, and 13–20 separators are rejected. 21+ separators and character-class obfuscation (`P[R]IVATE KEY`) still pass (F-01 residual, see below) |
| 2 | Wildcard evidence exclusion replaced by exact-file, exact-line SHA-256 allowlist (two lines) | **Met.** Only `A08-independent-review-d7b0ca5.md` lines 44 and 63 are allowed; other lines, files and near-miss paths return False |
| 3 | No other gate changed | **Met.** Diff has three hunks: new helper function, broad-scan filter line, RSA pattern line. The `Test-KnownGitleaksConfigHit` path, the fixture-hash list and other gates are unchanged |

## Findings

### F-01 — MEDIUM — PARTIALLY CLOSED (residual) — Separator window still bounded
- `scripts/release-gate.ps1:331`: `$rsaHeaderPattern = '(?i)[REDACTED PEM HEADER]'`.
- Verified with the AST-extracted gate regex (pwsh 7):
  - Rejected (True): `[REDACTED PEM HEADER]`; `-----BEGIN [A-Z ]*[REDACTED PEM HEADER]`; `BEGIN RSA` + 13 spaces + `[REDACTED PEM HEADER]`; `ssh private key notes`.
  - **Not rejected (False):** `[REDACTED PEM HEADER]`; `\x50RIVATE KEY`; `-----BEGIN [A-Z ]*[P]RIVATE KEY-----`; `[REDACTED PEM HEADER]` (`.` does not cross newline; gitleaks allowlist entries are line-based so this form is less relevant).
- The brief's F-01 class was "13+ separators were missed". The 13–20 range is now closed. The unbounded form is not. The same bypass the prior review demonstrated still works with a 21+ separator run.
- Verified in the same run: `[REDACTED PEM HEADER]` (unbounded) rejects 21 and 40 spaces, `[REDACTED PEM HEADER]`, and the literal header, and passes the current config (no `private` text in `.gitleaks.toml`). It still does not reject `P[R]IVATE KEY`.
- Current config: `(?i)[REDACTED PEM HEADER]` against `git show fe24ec3:.gitleaks.toml` → False. No allowlist currently hides a header, so no present hit is suppressed.
- Fix (one line): `$rsaHeaderPattern = '(?i)[REDACTED PEM HEADER]'`. Accept the residual character-class/escape obfuscation as a tripwire limit; gitleaks CI remains the authoritative scanner.

### F-02 — MEDIUM — CLOSED
- The old `-notlike 'docs/release/evidence/A08-independent-review-* line *'` is removed from the broad scan.
- `Test-KnownReviewEvidenceHit` (`scripts/release-gate.ps1:122-141`):
  - requires the exact path `docs/release/evidence/A08-independent-review-d7b0ca5.md` as a `-like` prefix, followed by `line <int>` only (`TryParse`, no trailing text);
  - reads that one file and bounds the line number;
  - compares the SHA-256 of the trimmed line against two hashes.
- Verified (AST-extracted, run in pwsh against the working-tree copy, which is identical to `fe24ec3` per `cmp`):
  - `…d7b0ca5.md line 44` → True; `…d7b0ca5.md line 63` → True; these are the only True lines in the file (scan of all 86 lines).
  - False for: `line 1`, `line 0`, `line 17`, `line 999`, `line 16x`, `line 016` (same line content as 16 is not allowed, so 016 is false only because line 16 is not a match), `…d7b0ca5.md line 16 extra`, `…8c9158f.md line 16`, `…d7b0ca5.json line 16`, `…d7b0ca5.md.bak line 16`, `README.md line 16`, `x/docs/release/evidence/…d7b0ca5.md line 16`.
- The broad-scan regex matches exactly these two lines (lines 44 and 63 each contain `[REDACTED PEM HEADER]`, so the hit strings are `… line 44` and `… line 63`). Both are the documented fake fixture text in a review note, not a key.
- Secret-hiding check: the helper cannot suppress a hit in any other file or any other line of this file, because the path and line content are both compared. A real key pasted into this file would have different content and would be reported.
- Info: `Get-Content` decodes the file with the host default encoding. A non-ASCII line under Windows PowerShell 5.1 could hash differently. That fails closed (the hit is reported), so it is not a bypass.

### F-03 — LOW — residual, carried from prior review (unchanged)
- Trust-model notes from `A08-REVIEW-8c9158f.md` F-03 are unchanged by this delta: `RevocationMode = NoCheck`, the gate reads the working-tree `.gitleaks.toml` and scripts, and a locally trusted self-signed root passes the chain check.

### F-04 — INFO — No new HIGH/CRITICAL defect
- Reviewed the three hunks for new behavior. The helper is read-only (no writes, no network), uses `Join-Path` on a fixed repo-relative path, and only returns a boolean. No secret literal was added by the delta. The added hashes are SHA-256 digests of benign text.

## Verified-by-execution checks

| Check | Result |
|---|---|
| `[Parser]::ParseFile` on `git show fe24ec3:scripts/release-gate.ps1` | 0 parse errors |
| `git cat-file -t fe24ec3…` | `commit` |
| `git diff --stat 8c9158f..fe24ec3 -- scripts/release-gate.ps1` and full hunk read | one file, three hunks, as described |
| Evidence file in worktree vs `fe24ec3` (`cmp`) | identical |
| Helper true lines on the evidence file (PowerShell `Get-Content`, 86 lines) | 44, 63 only |
| Helper negative cases (above) | all False |
| Gate RSA regex vs F-01 forms (above) | 13–20 separators, literal, `RSA\s+[REDACTED PEM HEADER]` rejected; 21+ separators and `P[R]IVATE` accepted |
| Gate RSA regex vs current `.gitleaks.toml` | False (no allowlist header present) |
| Unbounded candidate `(?i)[REDACTED PEM HEADER]` (not applied, test only) | rejects 21/40 separators; passes current config |

Temporary files created under `C:/Users/bomba/AppData/Local/Temp/` for these checks were removed. No repo files were modified. Working-tree changes shown by `git status` (under `docs/release/` and two untracked 8c9158f evidence files) were already present and were not touched.

## Not run

- Full gate run, `verify-release-policy.ps1`, `artifact-guard.tests.ps1`, gitleaks (not installed here), backend tests, build, signing, PE audit success path.
- Chain-trust positive path (no certificate store writes).

## Residual risks

1. F-01: a PEM-style allowlist entry with a 21+ character gap or a character-class obfuscation of `[REDACTED PEM HEADER]` passes the release-gate tripwire. Gitleaks CI remains the only control for those forms.
2. F-03 (carried): revocation not checked; locally trusted self-signed roots pass the chain check. Authenticode and exact-publisher checks still apply downstream.
3. Working-tree reads (R-5 from prior review) are unchanged.
4. The delta does not close the R-1 history-scan item from `A08-REVIEW-2df1475.md`.

## Verdict

**CHANGES REQUIRED** for this delta.

- F-02 is closed and verified: exact path, exact line, two SHA-256 hashes, no path-wide exclusion, and no effect on any other file or line.
- F-01 is only partly closed: the 13–20 separator and listed generic forms are rejected, but a 21+ separator run still bypasses the guard (verified). Fix: change the pattern to `(?i)[REDACTED PEM HEADER]`.
- No new HIGH or CRITICAL defect was found.

Once the one-line F-01 fix is in and re-verified, this delta would be **APPROVED for this delta only**. That would not imply release approval: the R-1 history scan, the end-to-end PE/publisher run and owner actions are all outside this review.

Label: independent technical review (in-thread, no subagent spawned); not certification, not release approval, not SAC/Defender acceptance, not owner sign-off.

---
**Committed-copy redaction:** key-shaped PEM examples were replaced with `[REDACTED PEM HEADER]` for the public repository. No finding or conclusion changed. Original SHA-256: `f8661ab2dc3dd5a934648c24b5dd1f8aebc96a1f6186e552e5307b6bd1965d5c`.
