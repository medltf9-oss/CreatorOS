# Owner action package - CreatorOS v1.0.0

**Status:** blocking. **Date:** 2026-11-28. **Code/test baseline:** `1c3a3c0c1a6678e81c6d4d92f12659e08a74c7af`
(reviewed security code through `7e0ee38`; `1c3a3c0` is CI secret-scan delivery only; CI run `46201364954` PASS).
**Verdict unless every item below is completed and independently checked: NOT READY.**

This is the one consolidated list of actions that only the owner can perform. It replaces scattered
questions in older documents; those documents remain as detailed references. Nothing here authorises
publication, a version bump, a tag, or a production signature.

## 1. Choose the legal publisher identity (owner decision)

| Question | Answer required |
| --- | --- |
| Publisher type | Individual (`CN=First Last`) or a registered legal entity (`CN=Legal Entity Name`) |
| Exact legal name | The name on government ID or the entity registration; not a pseudonym and not `CreatorOS` alone |
| Country | Country of residence/registration the CA will validate, expected `DZ` |
| Address/phone | Details the CA will validate; do not put them in Git |
| Public contact | A monitored email address the CA can use |

The exact subject string must be frozen before the certificate order. It must match the certificate
exactly and is what the release gate compares with a case-sensitive `-ceq`. Do not use a name or
entity you do not control.

## 2. Obtain a publicly trusted code-signing certificate (owner purchase)

Recommended route for an individual in Algeria, subject to the CA accepting the order:

- **SSL.com Individual Validation (IV) Code Signing**, published at **US$129/year**, plus a
  **YubiKey FIPS** token published at **US$379** plus shipping. SSL.com's published country list
  included Algeria (DZ) when checked on 2026-11-25; confirm at checkout, because export and shipping
  rules can change.
- Alternative: **Certum Open Source Code Signing**, roughly **EUR 105-120** delivered when the
  project qualifies, with a card reader; confirm the subject can carry `DZ` before ordering.
- Alternative: a Sectigo individual/OV certificate through an authorised reseller; this adds a
  reseller and shipping layer.

The certificate must: chain to a Microsoft-trusted root; carry the Code Signing EKU; use a
hardware token/HSM or CA-hosted signing service (no exportable private key); be valid for no more
than 460 days for certificates issued on or after 2026-03-01; and be issued to the exact publisher
identity. A self-signed or internal certificate is only a test fixture and can never close this gate.

**Never send a PIN, private key, PFX password, token serial secret or identity documents through this
chat.** Enter them only in the CA's own portal and the operating system's signing prompt.

## 3. Install the token and prove the production path (owner machine)

- Install the CA middleware/driver and initialise the token PIN locally.
- Import/activate the certificate in the Windows certificate store under `CurrentUser\My`.
- Run `powershell -NoProfile -File scripts\sign-release.ps1 -Check` and confirm it finds exactly the
  intended Code Signing certificate.
- Confirm `signtool` can sign and timestamp a throwaway local file through the token, and that
  `signtool verify /pa /all /tw` accepts it. Do not use a self-signed certificate as release evidence.
- Record the certificate subject, thumbprint, serial, issuer, validity dates and public certificate
  only. The thumbprint is public; the PIN is not.

## 4. Decide the FFmpeg distribution route (owner/legal decision)

FFmpeg is a GPLv3 build (`gyan.dev` 9.1 essentials) and is marked `approved_for_bundling: false`.
The recommended route is **present-only external prerequisite**: detect an existing `ffmpeg.exe` and
`ffprobe.exe` under the data root or `CREATOROS_FFMPEG_DIR`; never download, execute or redistribute
them without a separate decision.

Alternatives, both requiring written legal review:

- verified, user-consented download from the pinned upstream URL with SHA-256 checking; or
- redistribution with the complete corresponding source, licence notices and a GPLv3 compliance plan.

Until the owner records one route, no FFmpeg binary may be placed in the installer or release assets.

## 5. Decide the Ollama distribution route (owner/legal decision)

Ollama 0.40.18 is MIT-licensed code, but its installer, model weights and GPU runtimes have separate
terms. The current manifest says `approved_for_bundling: false`. The recommended route is the
**official-source, user-consented download**: link to `https://ollama.com/download`, record consent,
verify the downloaded installer's size, SHA-256 and Authenticode signer, and never bundle it unless
written redistribution approval exists. Model weights are never part of the CreatorOS installer.

## 6. Provide a clean Windows acceptance machine (owner evidence)

The audit machine has Smart App Control state `0` (off) and cannot produce SAC evidence. The owner
must provide a fresh Windows 11 x64 VM or physical machine with:

- Smart App Control **on** (`VerifiedAndReputablePolicyState = 1`) and no excluded folders;
- Microsoft Defender real-time protection **on**, no exclusions and up-to-date signatures;
- no CreatorOS installed, no developer tools and no pre-existing backend/data root;
- a snapshot taken before the test and network access for the signed download;
- a second ordinary user account for the upgrade/uninstall/data-preservation leg.

Run `docs/release/CLEAN_MACHINE_ACCEPTANCE.md` and return the raw captures with timestamps. Do not
claim SAC, SmartScreen or Defender acceptance from the build machine.

## 7. Commission the independent review (owner/reviewer)

An independent human reviewer, or a separately operated AI reviewer, must re-test the exact signed
commit and artifact. If the reviewer is AI-only, the result is labelled **independent technical
subagent review**, never external certification. The previous A08 review at `8849c34` is historical
and returned **NOT APPROVED**. An independent technical subagent review of `d7b0ca5` also returned
**NOT APPROVED** with two new HIGH defects; both were fixed in `2df1475`, and a focused re-review
**APPROVED closing both** (code controls only, conditional on the CI history scan). The later `8c9158f`
hardening review returned **CHANGES REQUIRED** (two MEDIUM, no HIGH); `fe24ec3` closed F-02 and partly
closed F-01, and `a8fc13c` makes the RSA guard separator-independent; a focused review **APPROVED**
that delta (LOW residual: obfuscated regexes, covered by gitleaks CI). `ea48fc0` only rebinds hashes
after evidence redaction and adds one exact historical `.gitleaksignore` fingerprint; a focused review
**APPROVED** that evidence-binding delta (`7e0ee38`) but it is not artifact approval. The implementer's fixes are not a substitute for the reviewer's final approval of
the signed artifact.

## 8. Approve or refuse publication (owner signature)

Only after items 1-7, a CA-signed artifact, a passing clean-machine acceptance and a written
independent review may the owner approve publication. The approval must state the exact version,
commit, installer SHA-256, publisher subject, timestamp authority, SAC result and reviewer. No
agent may supply that approval.

## Completion checklist

- [ ] Exact publisher identity chosen and frozen.
- [ ] Certificate ordered, identity validated, token received.
- [ ] Public certificate data recorded; private key never left the token/HSM.
- [ ] Production signing and `/tw` timestamp verified on a throwaway file.
- [ ] FFmpeg route chosen in writing.
- [ ] Ollama route chosen in writing.
- [ ] Clean SAC-on machine captured with Defender active and no exclusions.
- [ ] Independent review report received for the exact signed artifact.
- [ ] Owner release approval signed, including artifact digest.

Until all boxes are checked, the only correct release state is **NOT READY**.
