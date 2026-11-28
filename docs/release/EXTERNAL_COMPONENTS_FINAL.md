# External components: final proposed route

**Status:** prepared, **pending owner approval**. No application code, installer payload or
`prerequisites.v1.json` value is changed by this document.

This is the preferred route for v1.0.0: **FFmpeg present-only** and **Ollama official-download**, with
neither component redistributed inside the CreatorOS installer. The engineering evidence and the
alternatives are in `DISTRIBUTION_DECISIONS.md`; this file is the exact operational decision.

## 1. Why not bundle

| Constraint | Fact |
| --- | --- |
| GitHub per-file limit | 2,147,483,648 bytes |
| Current signed installer | 139,882,940 bytes |
| Pinned Ollama installer | 1,953,587,080 bytes |
| FFmpeg + ffprobe | 220,965,888 bytes |
| All three bundled | 2,314,435,908 bytes, **166,952,260 bytes over** the GitHub limit |
| FFmpeg licence | GPLv3 build (`--enable-gpl --enable-version3 --enable-libx264`); redistribution needs corresponding source, build scripts and notices for this exact binary, which are not in the repository |
| Ollama | Separate vendor product; its installer also carries GPU runtime components under their own terms |

Bundling would also make every FFmpeg/Ollama security update a CreatorOS release. The present-only
and official-download routes keep the installer small, keep the GPL surface out of CreatorOS's
conveyance, and let users obtain the vendor's current signed build.

## 2. FFmpeg and ffprobe - present-only

**Current application behavior:** the setup check `media.ffmpeg` is required. The app expects two
files at:

```text
%USERPROFILE%\CreatorOS\tools\ffmpeg\bin\ffmpeg.exe
%USERPROFILE%\CreatorOS\tools\ffmpeg\bin\ffprobe.exe
```

It verifies each file's size and SHA-256 against the pinned manifest; it does not execute them during
detection.

| Field | Pinned value |
| --- | --- |
| Version | `9.1-essentials_build-www.gyan.dev` |
| Source | <https://www.gyan.dev/ffmpeg/builds/> |
| `ffmpeg.exe` | 110,590,976 bytes, SHA-256 `ed8f66cb877087a96f5bbb40a2944f0e764f2ad8870d5cb647360d912e62bc07` |
| `ffprobe.exe` | 110,374,912 bytes, SHA-256 `df0199f606faa88e9ad192732a7c3987acfb647663534c297772e17730611a08` |
| Signature | none from the vendor; pinned by hash |
| Bundling approval | `approved_for_bundling: false` (unchanged) |

**Proposed release behavior (no code change needed):** the installer does not contain FFmpeg. The
first-run wizard reports `media.ffmpeg` missing with a clear instruction and the official download
link; it never downloads or executes FFmpeg silently. The tester stages the two files at the paths
above, confirms the hashes and completes setup. The primary workflow then uses the user-supplied
binaries; the runtime does not re-hash on every media call, a documented residual risk (D-7).

**Owner decision required:** accept that CreatorOS does not redistribute FFmpeg and that a user who
wants media features must obtain the GPL build themselves. This is not a legal opinion; if the owner
wants a bundled, source-complete GPL distribution, that is a different project with a different
installer and source-offer obligation.

## 3. Ollama - official download

**Current application behavior:** Ollama is `required: false`. The pinned catalog points at the
official Ollama release:

- version `0.40.18`;
- URL <https://github.com/ollama/ollama/releases/download/v0.40.18/OllamaSetup.exe>;
- size 1,953,587,080 bytes; SHA-256 `ad2bb47aa969b21cf8dd81b2d9f9a6d5030270ed242ef55087118c37c510acc2`;
- expected signer `CN=Ollama Inc., O=Ollama Inc., L=Toronto, S=Ontario, C=CA`; timestamp required.

**Proposed release behavior (no code change needed):** the installer does not contain Ollama. If the
user chooses the AI feature, the app offers the official download after explicit consent, verifies the
pinned hash and vendor signature, and installs from the vendor package. No silent download, no
CreatorOS-hosted mirror.

The pinned version is a verification target, not a promise that only that version works. A newer
Ollama build with a different hash/signer fails verification until the manifest is deliberately
updated and re-reviewed. Do not bypass the check to "make it work".

**Owner decision required:** approve official-download acquisition and the exact pinned version, or
direct that Ollama is not offered in v1.0.0. Bundling it is not recommended and would exceed the
GitHub limit by itself when combined with the current installer.

## 4. Build configuration to keep

- `app/desktop/electron-builder.yml` `extraResources` remains backend, icon, `LICENSE`, `NOTICE` and
  `THIRD_PARTY_NOTICES.md`; no FFmpeg/Ollama entries;
- `app/backend/src/creatoros/resources/prerequisites.v1.json` remains `approved_for_bundling: false`
  for both components;
- no updater feed and no post-install downloader are added;
- the installer remains the current ~139.9 MB signed setup, not a 2.15 GiB bundle.

These are the current values. The only change this route needs is the owner's written approval of the
distribution posture and the user-facing instructions; it does not need a new build.

## 5. Acceptance for the route

1. Install the signed 1.0.0 setup on the clean machine with no FFmpeg present. The wizard must report
   `media.ffmpeg` as missing, explain the official source and not hang or silently download.
2. Place the pinned `ffmpeg.exe` and `ffprobe.exe` at the paths above. Re-run detection; both must
   verify by size and SHA-256. A file with the right name but wrong hash must fail with the expected
   hash, not be accepted.
3. Complete setup and run a media probe/import. Record the versions and hashes.
4. With Ollama absent, verify the AI feature is optional and reports unavailable; with the pinned
   official installer, verify hash and signer before installation, then confirm CreatorOS discovers
   the local service. Do not test with an unsigned/unpinned build.
5. Record that neither binary is present in the installed payload or the installer. The signed
   installer must not contain them.

## 6. What is not approved

- Bundling FFmpeg/ffprobe or Ollama in the installer.
- Downloading FFmpeg automatically or from an unofficial mirror.
- Relaxing the hash or signature checks to accept a different build.
- Treating this engineering proposal as the owner's legal redistribution approval.
