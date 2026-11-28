# CreatorOS — A08 focused re-review of 8c9158f (delta only)

**Review label:** independent technical subagent review (not certification, not release approval)
**Verdict: CHANGES REQUIRED** (for this delta only)
**Target:** `8c9158f72f6a2538c66a9961f3789f6f1b86f582`, parent `2df1475192e5ab9cce40c38fe8d34d2efbd388ae`
**Scope:** `git diff 2df1475..8c9158f -- scripts/release-gate.ps1` only (+50/−7, one file, no binaries)
**Repository:** `D:\CreatorOS` (read-only; no edits, no commits, no build, no signing, no store writes)
**Prior review:** `D:\P\wave5\A08-REVIEW-2df1475.md`

## Claim-by-claim

| # | Claim | Result |
|---|---|---|
| 1 | Refuse untrusted/self-signed code-signing cert via X509Chain | **Sound** for the self-signed case; residual notes below (F-03) |
| 2 | Exact-line fixture allowlist by SHA-256 of trimmed line (R-2) | **Sound.** All 8 hashes match lines 12–19 exactly; no path-wide exclusion for `.gitleaks.toml` (but see F-02 for a *new* path exclusion) |
| 3 | Reject equivalent RSA private-key allowlist regex, not only literal (R-3) | **NOT MET.** Literal, dash and `\s+` forms are caught, but a generic `[REDACTED PEM HEADER]` allowlist regex without the token `RSA` passes (F-01) |
| 4 | Exact-publisher, PE-audit, fixed secret gates keep working | **Parses; not touched** by the delta except the cert filter. Not executed end-to-end on this host (F-05) |

## Findings

### F-01 — MEDIUM — OPEN — RSA guard is still bypassable by a generic allowlist regex
- `scripts/release-gate.ps1:310-311`: `$rsaHeaderPattern = '(?i)RSA.{0,12}[REDACTED PEM HEADER]'` requires the literal token `RSA`.
- Bypass verified with the exact guard regex: `'''(?i)-----BEGIN [A-Z ]*[REDACTED PEM HEADER]-----'''` → rsa-guard **False**, broad-scan **False**. The same holds for `(?i)-----BEGIN [A-Z]{2,4}\s+[REDACTED PEM HEADER]-----`. Such an entry suppresses RSA headers in gitleaks (the header is `[REDACTED PEM HEADER]`, which `BEGIN [A-Z ]*[REDACTED PEM HEADER]` matches) while passing every gate in release-gate.ps1. `security.tracked-secrets` and `-broad` (`:295`, `:301`) only match the literal `BEGIN (RSA |EC |OPENSSH |DSA )?[REDACTED PEM HEADER]`, which does not match the regex text.
- The same `agent_memory.py:57` style pattern already exists in the repo, so this is a realistic form, not a theoretical one.
- Fix (small): match any allowlist-looking line with `[REDACTED PEM HEADER]` (or `BEGIN.*PRIVATE`), not `RSA`-anchored. Keep the rule as a tripwire; gitleaks CI remains the authoritative scanner.

### F-02 — MEDIUM — OPEN — New path-wide exclusion in the broad secret scan (not in the claims)
- `scripts/release-gate.ps1:302`: `-notlike 'docs/release/evidence/A08-independent-review-* line *'`. This suppresses every broad-scan hit (private key header, GitHub/AWS/Slack tokens, literal `CSC_KEY_PASSWORD`) in any tracked file under that path.
- Currently zero tracked files match (`git ls-files` count 0), so there is no present hit hidden. But it is a path-wide exclusion of exactly the kind the delta's own comment rejects, and any future committed file under that prefix bypasses the broad gate. Gitleaks CI would still see it, so this is not zero coverage.
- Fix: remove the line, or replace it with exact file+line fixture hashes like claim 2.

### F-03 — LOW — residual — Chain check trust model (static reasoning)
- `:82-93`, call site `:511`. `Build` uses the system trust stores; `RevocationMode = NoCheck` (`:86`) means revoked code-signing certificates are accepted. A self-signed certificate that an operator has deliberately placed in LocalMachine/CurrentUser Trusted Root would also build a valid chain and pass. Both are local trust-store policy, not a bypass of the exact-publisher or Authenticode checks (the installer and the PE audit still verify the signature). The `Issuer -ne Subject` test (`:510`) is retained.
- Verified: a self-signed cert built in memory (no store write) returns **False** (`Test-TrustedCodeSigningCertificate`); a null input returns **False** without throwing; the `@()` wrap and `try/catch` handle a null/empty `ChainStatus` without a StrictMode crash. The chain-status filter rejects any non-NoError status. The function is not reachable with a null status in a way that returns True: if `Build` returns true, status is valid by definition, and an empty list is acceptable.
- Not run: a CA-issued trusted certificate (no store writes were permitted), so the positive path is verified by reading only.

### F-04 — LOW — OPEN — RSA guard window and line-break limits
- `:310` uses `.{0,12}` between tokens and `.` does not match newline. Verified: `BEGIN RSA` + 13 real spaces + `[REDACTED PEM HEADER]` → **False**; 12 spaces → True; newline between tokens → False. A key-header allowlist spelled with more than 12 separator characters evades the guard. Fold into F-01's fix (`[\s_-]*`).

### F-05 — INFO — Not executed end to end
- The gate was parsed (0 errors) but not run, because a full run requires signing and tooling absent on this host. The exact-publisher, PE-audit and secret gates are unchanged except for the cert filter and the secret-hit filter. Those paths were verified statically only.

### F-06 — INFO — Code hygiene (no action required)
- `$gitleaksConfigPath` is now defined twice (`:286` and `:308`). Harmless (same value). `$script:GitleaksConfigLines` reads the working tree, consistent with `Get-TrackedTextMatch` (`Select-String` on the working-tree path), so line numbers match.
- Secret-literal check: the delta contains no secret literals. The eight fixture hashes are SHA-256 digests of the fixture lines, which are already in the repo and are fake fixtures.

## Verified-by-execution checks

- Hash fixture matching: `python` SHA-256 over `line.strip()` for every line of `.gitleaks.toml`: lines 12–19 match all eight digests; the list has no unmatched entries; no other line matches.
- `Test-KnownGitleaksConfigHit` (extracted from the file by AST and run in pwsh): `.gitleaks.toml line 12` / `line 19` → True; `line 0`, `line 21`, `line 3x`, `line 1 `, and `scripts/x.ps1 line 12` → False.
- `Test-TrustedCodeSigningCertificate` with an in-memory self-signed EKU=code-signing certificate → False; null → False, no throw.
- RSA guard `(?i)RSA.{0,12}[REDACTED PEM HEADER]`: True for `[REDACTED PEM HEADER]`, `BEGIN RSA-[REDACTED PEM HEADER]`, `rsa_private_key`, `BEGIN RSA` + 11 spaces + `[REDACTED PEM HEADER]`, and the `RSA`-anchored `(?i)-----BEGIN \s*(RSA|EC) [REDACTED PEM HEADER]-----`. False for ordinary text (`ssh private key notes`, `RSA is an algorithm; private keys live in KMS`, `[REDACTED PEM HEADER]`) and for the current `.gitleaks.toml`.

## Commands run

| Command | Result |
|---|---|
| `git rev-parse --verify 8c9158f^{commit}` / `2df1475^{commit}` | both resolve |
| `git diff --stat 2df1475..8c9158f` / `--numstat` / `--name-only` | 1 file, 50 insertions, 7 deletions; only `scripts/release-gate.ps1` |
| `git show 8c9158f:scripts/release-gate.ps1 > <temp>` and `[Parser]::ParseFile` | 0 parse errors |
| `pwsh check.ps1` (AST-extracted functions, in-memory self-signed cert, hash and regex cases) | results above |
| `pwsh check2.ps1` (generic-regex bypass, broad-scan pattern) | bypass confirmed (F-01) |
| `pwsh` 13-space / 12-space / newline gap test | results above (F-04) |
| `python` SHA-256 of `.gitleaks.toml` trimmed lines | 8/8 fixture hashes match lines 12–19 |
| `git ls-files | grep docs/release/evidence/A08-independent-review-` | 0 tracked files (F-02 latent) |
| `git status --short -- scripts/release-gate.ps1` | 0 changes in the working tree |

## Not run

- Full release build, signing, installer extraction, PE audit success path, `verify-release-policy.ps1`, `artifact-guard.tests.ps1`, gitleaks (not installed), backend pytest.
- Creation of any certificate in the Windows store. Trusted-chain positive path not exercised.
- Working-tree state: `git status` shows pre-existing uncommitted changes under `docs/release/` by other work. Not touched.

## Residual risks

1. F-01/F-04: an allowlist entry that suppresses RSA headers without the token `RSA` passes the release-gate tripwire; gitleaks CI remains the only control for that form.
2. F-02: future tracked files under `docs/release/evidence/A08-independent-review-*` skip the broad secret scan.
3. F-03: revoked certificates are accepted (NoCheck); a deliberately trusted self-signed root passes the chain check; Authenticode and exact-publisher checks still apply downstream.
4. Gate reads the working-tree copy of `.gitleaks.toml` and the working-tree scripts (R-5 from the prior review, unchanged).
5. The delta does not, by itself, close the R-1 CI history-scan item from `A08-REVIEW-2df1475.md`.

## Verdict

**CHANGES REQUIRED** for this delta. Claims 1 and 2 are sound and verified. Claim 3 is not met for the generic `[REDACTED PEM HEADER]` allowlist form (F-01), and the delta adds an unlisted path-wide exclusion (F-02). No HIGH or CRITICAL defect was found in this delta.

Once F-01 and F-02 are fixed, this delta would be **APPROVED for this delta only**. That would not imply release approval: the R-1 history scan, the end-to-end PE/publisher run and owner actions are all outside this review.

Label: independent technical subagent review; not certification, not release approval, not SAC/Defender acceptance, not owner sign-off.

---
**Committed-copy redaction:** key-shaped PEM examples were replaced with `[REDACTED PEM HEADER]` for the public repository. No finding or conclusion changed. Original SHA-256: `3c46038dddfbf5ceee9a3cee30d0eda142e8c1af8963eb7c847fb5cfa9188af4`.
