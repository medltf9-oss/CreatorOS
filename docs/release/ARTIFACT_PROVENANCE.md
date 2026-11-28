# Artifact provenance - CreatorOS v1.0.0

**Status:** no v1.0.0 release artifact exists. The evidence below describes the accepted unsigned
0.8.0 baseline and the later CI-attested unsigned audit build. It is not a signed 1.0.0 release.

## 1. Source and build identity

| Field | Accepted baseline | Wave 6 CI audit artifact |
| --- | --- | --- |
| Version | 0.8.0 | 0.8.0 |
| Source commit | `35924e536590c1aa61cab6f0bf2d418363f7f3c1` | `670ff48e5970be08feb2952c60f6bb4f90c57eb1` |
| Tree | `722f820b75cb273c60a031e1e48a4534b16b1f52` | recorded by the CI checkout |
| Clean tree | true | true |
| Builder | local `scripts/build-release.ps1` | GitHub Actions `windows-latest`, run `46187421347` |
| Installer | `CreatorOS-Setup-0.8.0.exe` | `CreatorOS-Setup-0.8.0.exe` |
| Size | 139,882,940 B | 139,882,940 B (same unsigned build recipe) |
| SHA-256 | `a45ffb1e4e499a9c1ae055232774d339e8fe109f52717cf5b42befa7c66d7352` | `4641ee50ef154edee66a493f8dd984be674db51e150e4ea6974584d0d04efb48` |
| Authenticode | `NotSigned` | `NotSigned` |
| Attestations | none | build provenance `73529845`; SBOM `73529851` |

The CI artifact's SHA-256 differs from the accepted baseline because the builds ran on different
hosts/checkouts. Both are unsigned; neither is a 1.0.0 candidate.

## 2. Payload and manifests

| Field | Value |
| --- | --- |
| Payload files | 2,645 |
| Payload bytes | 62,520,376 |
| Payload tree SHA-256 | `0475d2b19897da44df336280b86ef4f44637ec0a8d1a282253d6fcc49d549941` |
| Runtime manifest SHA-256 | `e6b25a84725b2bf3375131fc36f5b4757aa64430c35251da8e95f50ef2ff7b0d` |
| Python distributions | 32, bound to canonical wheel content hashes (schema v2) |
| Electron | 45.4.1, pinned `electron-runtime.hashes.json` |
| Native PE inventory | 68 PEs: 44 valid vendor signatures, 24 unsigned, 3 first-party |

## 3. SBOMs

| Document | Components | Serial | SHA-256 |
| --- | ---: | --- | --- |
| Source `sbom-source.cdx.json` | 48 | `b9d20cd7-8dc8-5a56-86c9-4e68e06db4fc` | `8722fbd7e46a670373aca279e9c37cab8e56ec2fae105a5e10a48b657df7c113` |
| Prerequisites `sbom-prerequisites.cdx.json` | 3 | `5937cb04-9cba-5f42-ad48-b8ace7914ff5` | `eda64f9f305da76413eab06902171914b842124404ef3aeeb27aa1c71ede0954` |
| Artifact `sbom.cdx.json` | 51 | `ca732e3e-ad78-527c-a30f-a9a0a22e1383` | `3442b0cc34431eaf20311560fb13431e028a729af55d2b7a9ec59a135c035e1a` |

The artifact SBOM binds the installer, payload tree, runtime manifest, source commit and 33 Python
components. The CI SBOM attestation covers the unsigned audit artifact, not a future signed build.

## 4. GitHub attestations

- `https://github.com/medltf9-oss/CreatorOS/attestations/73529845` (build provenance)
- `https://github.com/medltf9-oss/CreatorOS/attestations/73529851` (SBOM)

Both are CI provenance/SBOM statements for the unsigned artifact. They are **not** Authenticode, a
timestamp, a code-signing certificate, a clean-machine result or release approval. The GitHub API
`/attestations/{id}` endpoint returned 404 for these IDs; the public web pages returned HTTP 200.

## 5. What is missing for a real 1.0.0 provenance record

A final record must name: the exact 1.0.0 commit and tree; the clean checkout; the signed installer
and blockmap sizes/SHA-256; the signer subject, thumbprint, serial, issuer, validity and timestamp
token; the `/tw` verification output; all 68 PEs with exact-publisher/timestamp policy; the
clean-machine capture; and the independent reviewer's identity/date. None of that exists yet.

Do not copy the 0.8.0 hashes into a 1.0.0 release page. Do not call GitHub attestations "signed".
