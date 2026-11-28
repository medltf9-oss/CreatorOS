# Publisher identity and certificate package

**Status:** template, owner-only. **Nothing here is purchased, validated or approved.**
**Prepared:** 2026-11-27. **Release:** CreatorOS v1.0.0 Windows x64.

This is the single package the owner takes to a CA. It combines the procurement decision, the exact
certificate requirements, the publisher-identity answers and the hardware-token procedure. Supporting
detail and current prices are in `CERTIFICATE_PROCUREMENT.md` and `OWNER_CERTIFICATE_ACTION.md`.

## 1. What the CA must issue

| Requirement | Exact acceptance test |
| --- | --- |
| Publicly trusted code-signing certificate | Chain terminates in a root distributed by the Microsoft Trusted Root Program; `certutil -verify -urlfetch` succeeds on a machine with normal Windows roots |
| Code Signing EKU | Extended Key Usage contains `1.3.6.1.5.5.7.3.3` (Code Signing) |
| Publisher identity | The Authenticode subject **exactly** matches the owner's validated legal name/entity and the public publisher string below (no substring matching) |
| Private-key protection | Key generated, stored and used in a suitable Hardware Crypto Module under CA/B Forum Code Signing BR 3.11.0 §6.2.7.4.2 (effective 2023-06-01); token unit design at least FIPS 140-2 Level 2 or Common Criteria EAL 4+ |
| Non-exportable key | `HasPrivateKey` is true for the certificate in the store; the CA/token does not permit exporting the private key |
| Validity | **No more than 460 days** for a certificate issued on or after 2026-03-01 (BR §6.3.2). A longer-dated certificate is not acceptable for this release |
| Signature algorithm | Authenticode SHA-256; `signtool sign /fd sha256` |
| Timestamp | RFC 3161 (`/tr <url> /td sha256`); the TSA certificate chain must verify |
| SmartScreen/SAC | **Not guaranteed by the certificate.** Reputation is separate; a fresh certificate can still warn. Do not promise otherwise |

CA/B Forum §6.2.7.4.1 (7-9) permits a hardware token with a unit design certified at FIPS 140-2 Level 2
or Common Criteria EAL 4+, among other methods. A cloud signing service is also acceptable only if
the CA documents that the private key remains inside its conforming Hardware Crypto Module. The
YubiKey FIPS route below is the concrete individual route recommended here; a CA may substitute an
equivalent conforming token.

## 2. Publisher identity answers (owner completes)

| Field | Owner entry |
| --- | --- |
| Exact legal name as printed on government ID | _pending_ |
| Given-name / family-name order the CA should use | _pending_ |
| Publisher type | individual / registered legal entity (circle one) |
| Registered entity name, registration number and country (if entity) | _pending / not applicable_ |
| Public country/region | Algeria (`DZ`) if the CA accepts it |
| Public publisher string to appear in Windows | _pending; must match the validated identity_ |
| Contact e-mail the CA may use | _pending_ |
| Telephone the CA may call | _pending_ |
| Public project URL | _pending; use the CreatorOS repository or release page_ |
| Token shipping address | _pending; complete postal address and phone_ |
| Billing/order contact | _pending_ |
| CA order number and purchase date | _pending after purchase_ |
| Certificate subject (as issued) | _pending_ |
| Certificate issuer and serial | _pending_ |
| Certificate SHA-1 thumbprint | _pending_ |
| Certificate validity (`NotBefore` / `NotAfter`) | _pending; verify max 460 days_ |
| Approved publisher string for the release gate | _pending; paste the full certificate subject exactly, including `CN=`, `O=` and `C=` components and separators_ |
| Approval signature / date | _owner_ |

Never put a passport number, national ID image, proof-of-address document, PIN, PFX or private key
in this repository. Those go only to the CA's own portal. The public certificate and the fields above
may be recorded here after issuance.

## 3. Procurement route (recommended, owner-only)

**SSL.com Individual Validation (IV) code signing + YubiKey FIPS token.** Existing engineering review
found Algeria on SSL.com's accepted-country list, an IV certificate available to an individual without
forming a company, and a FIPS token option. Prices were published figures at the time of review;
confirm at checkout, including international shipping, tax and customs.

| Item | Published figure (verify at checkout) |
| --- | --- |
| SSL.com IV Code Signing, 1 year | US$129.00 |
| YubiKey FIPS token | US$379.00, plus shipping |
| Delivery/validation | Token shipping to Algeria; CA validation typically several business days |
| Certificate lifetime | Max 460 days if issued on/after 2026-03-01 |

Alternatives, recorded without recommendation for this release: Certum Open Source set/cloud (only if
the project remains strictly non-commercial open source and Certum approves eligibility; the subject
is `Open Source Developer` plus the holder's name), or an organisation-validation certificate if the
owner forms a legal entity. Microsoft Artifact Signing (Public Trust) is **not available** to an
individual resident in Algeria; a private-trust profile is not a publicly trusted code-signing
certificate.

## 4. Exact order and validation sequence

1. **Decide the publisher type and string.** Confirm the exact legal name and the order of names.
   This string becomes the Windows publisher; changing it later invalidates the approval.
2. **Order on the CA's official site.** Choose IV code signing, the YubiKey FIPS token and shipping to
   Algeria. Record the order number and total. Do not use a reseller that cannot evidence the chain.
3. **Complete the CA's identity portal.** Upload government photo ID and proof of address directly to
   the CA; complete any liveness/callback step. The agent never receives these documents.
4. **Return the subscriber agreement** in the owner's legal name. The CA may require a notarised or
   certified translation; follow its instructions, not a template from this repository.
5. **Receive and inspect the token.** Check the tamper-evident packaging and serial number against the
   CA's record. If the seal is broken or the serial differs, stop and contact the CA.
6. **Activate the token exactly as the CA instructs.** Install the CA's token middleware/driver, set a
   PIN (and PUK where supplied), and let the CA provision the certificate. Do not generate a CSR in a
   software keystore and import an exportable key; that defeats the hardware requirement.
7. **Confirm the certificate is present with a private key and Code Signing EKU** (next section).

## 5. Hardware-token and build-machine instructions

Run these on the signing workstation, as the account that will sign. The token must be physically
present for every signature; remove it when signing is finished.

```powershell
# 1. The certificate must be in the current-user store with a private key and Code Signing EKU.
Get-ChildItem Cert:\CurrentUser\My |
  Where-Object { $_.EnhancedKeyUsageList.ObjectId -contains '1.3.6.1.5.5.7.3.3' } |
  Format-List Subject,Issuer,Thumbprint,NotBefore,NotAfter,HasPrivateKey

# 2. Confirm the chain and the exact certificate details.
certutil -store My <thumbprint>
certutil -verify -urlfetch <public-certificate.cer>

# 3. Confirm the token middleware exposes the key without allowing export.
#    The CA's tool must show the key as non-exportable / hardware-backed.

# 4. Confirm the release scripts see the certificate.
powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Check
```

`sign-release.ps1 -Check` must show a CA-issued certificate, not a self-signed one. Then build with the
thumbprint so electron-builder signs the embedded uninstaller as well:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-release.ps1 `
  -CertificateThumbprint '<thumbprint>' -RequireSignature
```

The build signs the installer, the app shell and (through electron-builder) the embedded uninstaller.
`scripts\sign-release.ps1 -Verify` and the installed-tree audit must both pass. A PFX route is
acceptable only if the CA explicitly permits an exportable key; most public CAs do not.

## 6. What to send the release owner after issuance

- certificate subject, issuer, serial and SHA-1 thumbprint;
- `NotBefore` and `NotAfter` (confirm ≤460 days);
- public certificate `.cer`/`.crt` only;
- approval of the exact public publisher string;
- the signing workstation name and `sign-release.ps1 -Check` output (no PIN, no private key);
- the CA order number and renewal date.

**Never send:** PIN/PUK, PFX, private key, token password, identity-document images, or a copy of the
token's private key. The agent will not ask for them.

## 7. What the certificate does and does not prove

Proves: the artifact bytes were signed by the holder of that certificate's private key, and the
timestamp shows when. It supports the Windows publisher display and the release gate's publisher
check.

Does not prove: that the code is malware-free, that SmartScreen reputation is established, that Smart
App Control will allow it, or that the publisher is legally approved for every jurisdiction. Those are
separate acceptance and legal decisions.

## 8. Official references

- CA/Browser Forum Code Signing Baseline Requirements: <https://cabforum.org/working-groups/code-signing/requirements/>
- Microsoft Trusted Root Program: <https://learn.microsoft.com/en-us/security/trusted-root/program-requirements>
- Microsoft code-signing options: <https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options>
- Microsoft Artifact Signing eligibility: <https://learn.microsoft.com/en-us/azure/artifact-signing/quickstart>
- SSL.com IV code signing: <https://www.ssl.com/products/software-integrity/code-signing/iv/>
- SSL.com accepted countries: <https://secure.ssl.com/csrs/country_codes>
- Certum code signing: <https://shop.certum.eu/code-signing.html>
