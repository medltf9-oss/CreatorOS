# CreatorOS — A08 one-line delta review of a8fc13c (F-01 follow-up)

**Review label:** independent technical review (performed in-thread by the reviewing agent; no delegated subagent spawned). Not certification, not release approval, not SAC/Defender acceptance, not owner sign-off.
**Verdict: APPROVED** (for this one-line delta only)
**Target:** `a8fc13c2d36b91d22c87562aba359cce707c6b3f`, parent `fe24ec3aece5fce7deafd24335e8825b96d98b0c`
**Scope:** `git diff fe24ec3..a8fc13c -- scripts/release-gate.ps1` only (+1/−1 line, one file)
**Repository:** `D:\CreatorOS` (read-only; no edits, commits, builds, signing or publishing)
**Prior review:** `D:\P\wave5\A08-REVIEW-fe24ec3.md` (F-01)

## Delta

```
-$rsaHeaderPattern = '(?i)[REDACTED PEM HEADER]'
+$rsaHeaderPattern = '(?i)[REDACTED PEM HEADER]'
```

Single use site: `scripts/release-gate.ps1:332` (`$rsaAllowlisted = $gitleaksConfig -match $rsaHeaderPattern`), which feeds `security.secret-scan-rsa`. No other line changed.

## Checks

| # | Requirement | Result |
|---|---|---|
| 1 | Pattern is now `(?i)[REDACTED PEM HEADER]` | **Met.** Confirmed in the a8fc13c tree at line 331 and in the diff. |
| 2a | Rejects literal `[REDACTED PEM HEADER]` | **Met** (True). |
| 2b | Rejects `RSA\s+[REDACTED PEM HEADER]` (regex text) | **Met** (True). |
| 2c | Rejects `-----BEGIN [A-Z ]*[REDACTED PEM HEADER]-----` | **Met** (True). |
| 2d | Rejects `[REDACTED PEM HEADER]` | **Met** (True). |
| 2e | Rejects 21+ separator characters (21 spaces; 200 dashes) | **Met** (True for both). The old `{0,20}` pattern returned False for 21 spaces, so this is the closed bypass. |
| 2f | `P[R]IVATE KEY` | **Not rejected** (False), and the reason is structural. Decision below. |
| 3 | No false positive on current `.gitleaks.toml` | **Met.** Run against the a8fc13c `.gitleaks.toml`: False. The file contains no `private` text (case-insensitive grep). |
| 4 | No new HIGH/CRITICAL defect | **Met.** See below. |

### Decision on `P[R]IVATE KEY`

The brief asked for an honest call on whether this is a bypass. My answer:

- The **literal** string `P[R]IVATE KEY` does not contain contiguous `[REDACTED PEM HEADER]` can match it. Read as a literal, it is not a PEM header and is not a key.
- Read as a **gitleaks allowlist regex**, `P[R]IVATE KEY` matches the text `[REDACTED PEM HEADER]`, so an entry like that would suppress the generic header. In that sense it is a real way around the tripwire's intent.
- The same is true of `PRI.ATE KEY`, `\x50RIVATE KEY`, and other character-class or escape forms. Any single substring regex over the raw config text has this limit. The only general fix would be to evaluate allowlist regexes semantically, which is out of scope for a one-line change.
- The prior review (F-01 residual) already accepted this class as a documented tripwire limit, and gitleaks CI remains the authoritative scanner.

**Conclusion:** F-01 as the prior review defined it (separator window) is closed. The character-class/escape form is a residual LOW-class limit of the tripwire. It is not a new defect, and it does not block this delta.

## Additional checks

- **Multi-line behavior:** `.` does not match `\n` in .NET, so `[REDACTED PEM HEADER]` on a later line do not match. A 21-space gap with a newline is False. This is the intended line-scoped behavior.
- **False-positive surface:** any future config line containing `private` followed later on the same line by `key` (e.g. a comment or `privateKey`) will now fail the gate. That is the intended fail-closed trade-off. None exists today.
- **Regex cost:** a single linear-ish scan of a short config file. No ReDoS concern.
- **Scope:** the pattern is consumed only at line 332, so no other gate's behavior changed.

## Findings

### F-01 — MEDIUM → **CLOSED** (separator window)
- `[REDACTED PEM HEADER]` closes the 21+ separator bypass verified in the prior review (21 and 200 characters now rejected).
- Residual character-class/escape obfuscation (`P[R]IVATE KEY`, `\x50RIVATE KEY`, `PRI.ATE KEY`) is carried as **R-F01a, LOW** (accepted tripwire limit; see decision above).

### F-04 — INFO — No new HIGH/CRITICAL defect
- The delta is one regex literal. It adds no code path, no write, no network call, and no secret literal.
- The only behavioral change is that a config line containing `private … key` now fails the gate (fail-closed, no current hit).

## Verified-by-execution checks

Run with `pwsh` 7 against the literal regex text from the a8fc13c gate, applied with `-match` (same operator as the gate). Temp files were under `C:/Users/bomba/AppData/Local/Temp/` and were removed.

| Input | Pattern `(?i)[REDACTED PEM HEADER]` |
|---|---|
| `[REDACTED PEM HEADER]` | True |
| `RSA\s+[REDACTED PEM HEADER]` | True |
| `-----BEGIN [A-Z ]*[REDACTED PEM HEADER]-----` | True |
| `[REDACTED PEM HEADER]` | True |
| `ssh private key` (lowercase) | True |
| `[REDACTED PEM HEADER]` | True |
| `[REDACTED PEM HEADER]` | True |
| `[REDACTED PEM HEADER]` | False (line-scoped, intended) |
| `P[R]IVATE KEY` (literal) | False (residual, see decision) |
| `\x50RIVATE KEY` | False (residual) |
| `-----BEGIN RSA` newline `[REDACTED PEM HEADER]-----` | False (line-scoped) |
| Current `.gitleaks.toml` at a8fc13c | **False** (no false positive) |

Sanity controls: the old `[REDACTED PEM HEADER]` returned False for 21 spaces and for `P[R]IVATE KEY`, confirming the test harness reproduces the prior review's bypass.

Other checks: `git cat-file -t a8fc13c` → `commit`; `git diff --stat fe24ec3..a8fc13c` → 1 file, 1 insertion, 1 deletion.

## Not run

- Full `release-gate.ps1` run, `verify-release-policy.ps1`, `artifact-guard.tests.ps1`, gitleaks (not installed), backend tests, build, signing, PE audit, chain-trust positive path.
- History scan (R-1 from `A08-REVIEW-2df1475.md`) — not in the scope of this delta.

## Residual risks (carried)

1. R-F01a (LOW): character-class and escape obfuscation of `[REDACTED PEM HEADER]` in allowlist regexes is not caught by the tripwire. Gitleaks CI remains the control for those forms.
2. F-03 (carried from `A08-REVIEW-8c9158f.md`): revocation not checked (`NoCheck`); locally trusted self-signed roots pass the chain check.
3. Working-tree reads of `.gitleaks.toml` and scripts (R-5), unchanged.
4. R-1 history-scan item, not closed by this delta.

## Verdict

**APPROVED — for this one-line delta only.**

- F-01 (separator window) is closed: `[REDACTED PEM HEADER]` rejects 21+ separator runs, the literal header, `RSA\s+[REDACTED PEM HEADER]`.
- No false positive against the current `.gitleaks.toml`.
- No new HIGH or CRITICAL defect.
- Character-class obfuscation is a documented LOW residual, not a blocker.

This approval does not imply release approval. The residual items above and the owner actions in the release package are outside this review.

Label: independent technical review (in-thread, no subagent spawned); not certification, not release approval, not SAC/Defender acceptance, not owner sign-off.

---
**Committed-copy redaction:** key-shaped PEM examples were replaced with `[REDACTED PEM HEADER]` for the public repository. No finding or conclusion changed. Original SHA-256: `437fe55971dfae3d96c2f26f02316803f539c3efae467a3c9670b051ca5e173c`.
