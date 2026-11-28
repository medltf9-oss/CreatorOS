# Distribution and licensing - CreatorOS 1.0.0

**Status:** owner/legal decision required for FFmpeg and Ollama. The repository is Apache-2.0; the
installer payload contains third-party components under their own licences. This is an engineering
summary, not legal advice.

## 1. CreatorOS

- Source: Apache License 2.0 (`LICENSE`, SPDX `Apache-2.0`).
- Copyright: 2026 CreatorOS contributors (`NOTICE`).
- The licence grants no trademark rights in the CreatorOS name or logo.
- `THIRD_PARTY_NOTICES.md` is the human-readable notice index; the CycloneDX SBOMs are the machine
  inventory. Both must ship with a release.

## 2. Components in the installer

| Component | Version | Licence/terms | Distribution state |
| --- | --- | --- | --- |
| Electron | 45.4.1 | MIT plus Chromium/third-party notices | Bundled; notices required |
| CPython | 3.12.10 | PSF License | Bundled, signed by PSF |
| Python packages | pinned in `requirements-runtime.lock` | per-package licences | Bundled; SBOM + notices |
| NSIS/plugins | electron-builder toolchain | zlib/libpng and plugin licences | Installer machinery, not separately redistributed |
| FFmpeg/ffprobe | 9.1 essentials (`gyan.dev`) | **GPLv3** (build includes GPL components) | **Not approved for bundling** |
| Ollama | 0.40.18 | MIT code; installer/models/runtimes have separate terms | **Not approved for bundling** |

## 3. FFmpeg

The pinned build is GPLv3, not LGPL. `EXTERNAL_COMPONENTS_FINAL.md` and `DISTRIBUTION_DECISIONS.md`
record the open questions: source offer, modification/aggregation analysis, notices, and whether
shipping the binaries conveys GPL obligations. The manifest deliberately keeps
`approved_for_bundling: false`.

**Default route:** external, present-only prerequisite. CreatorOS detects an existing `ffmpeg.exe`
and `ffprobe.exe` and never downloads or executes an unverified copy. This avoids redistribution
while keeping the feature available to users who install FFmpeg themselves.

Any other route requires the owner's written decision and, for redistribution, complete corresponding
source and GPLv3 compliance. Do not add FFmpeg to `extraResources` or the installer before that.

## 4. Ollama

Ollama's repository code is MIT, but the Windows installer is a signed third-party binary and model
weights/GPU runtimes carry their own terms. The installer is 1,953,587,080 B and would push a bundled
release over GitHub's 2 GiB per-file limit. The manifest keeps `approved_for_bundling: false`.

**Default route:** official-source, consent-based download. The setup UI links to
`https://ollama.com/download`, records consent, verifies size/SHA-256/Authenticode signer and never
silently installs. Model weights are not part of CreatorOS.

Redistribution requires written approval for the exact installer and a reviewed inventory of models
and GPU runtimes. No such approval exists.

## 5. Size and hosting

| Route | Approximate installer | GitHub 2 GiB limit |
| --- | ---: | --- |
| Present-only external FFmpeg + Ollama | ~140 MB | passes |
| Bundle FFmpeg + Ollama | 2,314,435,908 B | **exceeds by 166,952,260 B** |

The external route is the only route that fits the current hosting without a separate asset store.

## 6. Release checklist

- [ ] `THIRD_PARTY_NOTICES.md` covers every bundled component and version.
- [ ] Source, prerequisites and artifact SBOMs are attached and hash-indexed.
- [ ] FFmpeg route is recorded in writing; no unapproved binary is in the installer.
- [ ] Ollama route is recorded in writing; no unapproved installer/model is bundled.
- [ ] Apache-2.0 and third-party notices are visible in the installed app and the release page.
- [ ] The owner/legal reviewer accepts the aggregation and notice position.

Until then, distribution is limited to source and the existing unsigned 0.8.0 record; no 1.0.0
binary may be published.
