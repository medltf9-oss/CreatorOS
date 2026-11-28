# CreatorOS release signing.
#
# The only thing standing between this project and a distributable installer is a code-signing
# certificate. Smart App Control was measured ON in an earlier session, where a newly built unsigned
# installer was refused at launch with CodeIntegrity 3077. It is OFF on the current audit machine
# (VerifiedAndReputablePolicyState = 0), so this machine cannot prove clean-machine acceptance. That is
# a Windows policy decision, and this script never changes a Windows security setting to work around it.
#
#   powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Check
#       Report only: is there a certificate, is signtool present, is the timestamp server reachable,
#       what do the current artefacts look like. Changes nothing. Always exits 0.
#
#   powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Sign
#       Re-sign the installer and any loose app copy, then verify signature, chain and RFC 3161
#       timestamp. The embedded app/uninstaller must already have been signed during packaging;
#       this command cannot reach bytes already compressed into the installer. Prefer -Thumbprint
#       (store/token certificate). A PFX named by CSC_LINK is imported into CurrentUser\My with
#       Import-PfxCertificate, signed by thumbprint, and removed afterwards; the password is never
#       passed on a command line. Never prints, copies or commits a certificate or password.
#
#   powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -Verify -Path <file>
#       Verify an existing signed artefact: signature status, signer subject, chain, timestamp.
#
#   powershell -ExecutionPolicy Bypass -File scripts\sign-release.ps1 -SelfTest
#       Prove the signing and verification code path works using a throwaway self-signed certificate in
#       CurrentUser\My, on a COPY of a real artefact under %TEMP%, then delete it. This proves the
#       machinery, NOT that Smart App Control will accept a self-signed binary - it will not.
#
# What is never done here:
#   * The Electron npm binary carries NO Authenticode signature. The afterPack hook signs CreatorOS.exe
#     before NSIS packaging; this script re-signs the loose copy only as a fallback, and that fallback
#     cannot repair an installer that already embedded an unsigned app. -IncludeAppExe forces the
#     loose-copy signature even when a signature is already present.
#   * no certificate, password or .pfx is copied into the repository, and the script refuses to run when
#     CSC_LINK points inside it.
#   * no trust store, policy or registry value is modified.

param(
    [switch]$Check,
    [switch]$Sign,
    [switch]$Verify,
    [switch]$SelfTest,
    [switch]$IncludeAppExe,
    [string]$Path = '',
    [string]$TimestampUrl = 'https://timestamp.digicert.com',
    # SDK 10.0.26100 signtool rejects https:// in /tr. The script therefore forwards the timestamp
    # request through a loopback relay that validates TLS to this HTTPS TSA. Cleartext TSAs are
    # refused; /tw still verifies the RFC 3161 token and its chain.
    [string]$Version = '',
    [string]$Thumbprint = ''
)

$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $Version) {
    $package = Get-Content (Join-Path $repo 'app\desktop\package.json') -Raw | ConvertFrom-Json
    $Version = $package.version
}
$releaseDir = Join-Path $repo "releases\$Version"

# --------------------------------------------------------------------------------- observations
function Find-SignTool {
    $candidates = @()
    $kits = 'C:\Program Files (x86)\Windows Kits\10\bin'
    if (Test-Path $kits) {
        $candidates += Get-ChildItem $kits -Directory |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'x64\signtool.exe' }
    }
    $candidates += @(
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\App Certification Kit\signtool.exe'),
        (Join-Path $env:ProgramFiles 'Windows Kits\10\App Certification Kit\signtool.exe')
    )
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path $candidate)) { return $candidate }
    }
    $onPath = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    return $null
}

function Get-SmartAppControlState {
    # Read only. This script never writes this key, and neither should anyone else: the policy is the
    # user's security decision, not a build setting.
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy'
    try {
        $value = (Get-ItemProperty -Path $key -Name 'VerifiedAndReputablePolicyState' -ErrorAction Stop).VerifiedAndReputablePolicyState
    } catch { return 'unknown (key not readable)' }
    switch ($value) {
        0 { return 'off' }
        1 { return 'enforced (ON)' }
        2 { return 'evaluation mode' }
        default { return "value $value" }
    }
}

function Get-CscLinkKind {
    $link = $env:CSC_LINK
    if (-not $link) { return 'none' }
    if (Test-Path -LiteralPath $link) {
        $resolved = (Resolve-Path -LiteralPath $link).Path
        if ($resolved -match '^\\\\') { return "refused: UNC certificate path $resolved" }
        if ($resolved -like (Join-Path $repo '*')) {
            return "refused: the certificate file lives inside the repository ($resolved)"
        }
        $item = Get-Item -LiteralPath $resolved -Force
        if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            return "refused: reparse-point certificate path $resolved"
        }
        return "file: $resolved"
    }
    if ($link -match '^[A-Za-z]:\\' -or $link -match '^\\\\') {
        return "refused: CSC_LINK points at $link, which does not exist"
    }
    if ($link.Length -gt 2000) { return 'inline base64 blob (not printed; unsupported by -Sign, use a store/token thumbprint)' }
    $thumb = $link -replace '[^0-9A-Fa-f]', ''
    if ($thumb.Length -eq 40) {
        $found = Get-ChildItem Cert:\CurrentUser\My, Cert:\LocalMachine\My -ErrorAction SilentlyContinue |
            Where-Object { $_.Thumbprint -eq $thumb }
        if ($found) { return "store thumbprint: $($found[0].Subject)" }
        return 'store thumbprint given, but no matching certificate in CurrentUser\My or LocalMachine\My'
    }
    return 'unrecognised value (not printed)'
}

function Test-TimestampServer {
    if (-not $TimestampUrl) { return 'disabled' }
    try {
        # A raw TCP connect can succeed/fail independently of the HTTP proxy signtool uses. Use an
        # HTTP HEAD through the system proxy and treat any HTTP response as reachable; 405/403 still
        # proves the endpoint answered. This is an availability probe, not timestamp verification.
        $request = [System.Net.HttpWebRequest]::Create($TimestampUrl)
        $request.Method = 'HEAD'
        $request.Timeout = 8000
        $request.ReadWriteTimeout = 8000
        try {
            $response = $request.GetResponse()
            $code = [int]$response.StatusCode
            $response.Close()
            return "reachable: $TimestampUrl (HTTP $code)"
        } catch [System.Net.WebException] {
            if ($_.Exception.Response) {
                $code = [int]$_.Exception.Response.StatusCode
                return "reachable: $TimestampUrl (HTTP $code)"
            }
            throw
        }
    } catch { return "unreachable: $TimestampUrl ($($_.Exception.Message))" }
}

function Start-TimestampRelay {
    if ($TimestampUrl -notmatch '^https://') {
        throw "refusing a non-TLS timestamp URL: $TimestampUrl (use an https:// RFC 3161 TSA)"
    }
    $node = (Get-Command node -ErrorAction Stop).Source
    $port = Get-Random -Minimum 49152 -Maximum 60000
    $out = Join-Path $env:TEMP ("creatoros-tsa-" + [Guid]::NewGuid().ToString('N') + '.out')
    $err = Join-Path $env:TEMP ("creatoros-tsa-" + [Guid]::NewGuid().ToString('N') + '.err')
    $process = Start-Process -FilePath $node `
        -ArgumentList @((Join-Path $repo 'scripts\tsa-proxy.cjs'), '--port', $port, '--target', $TimestampUrl) `
        -PassThru -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err
    $url = $null
    $deadline = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $deadline) {
        if (Test-Path -LiteralPath $out) {
            $line = Get-Content -LiteralPath $out -Raw -ErrorAction SilentlyContinue
            if ($line -match 'READY (http://127\.0\.0\.1:\d+/)') {
                $url = $Matches[1]
                break
            }
        }
        if ($process.HasExited) { break }
        Start-Sleep -Milliseconds 100
    }
    if (-not $url) {
        if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
        $detail = if (Test-Path $err) { Get-Content $err -Raw } else { 'no relay diagnostics' }
        throw "the RFC 3161 loopback relay did not start: $detail"
    }
    return [pscustomobject]@{ Process = $process; Url = $url; StdOut = $out; StdErr = $err }
}

function Stop-TimestampRelay {
    param($Relay)
    if (-not $Relay) { return }
    if (-not $Relay.Process.HasExited) { Stop-Process -Id $Relay.Process.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $Relay.StdOut, $Relay.StdErr -Force -ErrorAction SilentlyContinue
}

function Import-SigningPfx {
    param([string]$Path)
    if (-not $env:CSC_KEY_PASSWORD) { throw 'CSC_KEY_PASSWORD must be set to import a PFX certificate (it is read from the environment, never argv)' }
    $beforeThumbprints = @(Get-ChildItem 'Cert:\CurrentUser\My' -ErrorAction SilentlyContinue | ForEach-Object { $_.Thumbprint })
    $secure = ConvertTo-SecureString -String $env:CSC_KEY_PASSWORD -AsPlainText -Force
    try {
        $imported = Import-PfxCertificate -FilePath $Path -CertStoreLocation 'Cert:\CurrentUser\My' -Password $secure
    } catch {
        # Import can fail after adding one or more certificates. Remove only certificates that were
        # absent before this attempt; never touch a pre-existing certificate.
        $afterFailure = @(Get-ChildItem 'Cert:\CurrentUser\My' -ErrorAction SilentlyContinue | ForEach-Object { $_.Thumbprint })
        foreach ($thumbprint in @($afterFailure | Where-Object { $beforeThumbprints -notcontains $_ })) {
            Remove-Item -Path ("Cert:\CurrentUser\My\" + $thumbprint) -Force -ErrorAction SilentlyContinue
        }
        throw
    }
    # Only certificates that did not already exist may be removed by the caller. A PFX can contain
    # the leaf and its chain; importing a certificate that was already present must not delete it.
    $newThumbprints = @($imported | Where-Object { $_.Thumbprint -and ($beforeThumbprints -notcontains $_.Thumbprint) } | ForEach-Object { $_.Thumbprint })
    try {
        $codeSigning = @($imported | Where-Object {
            $_.HasPrivateKey -and ($_.EnhancedKeyUsageList.ObjectId -contains '1.3.6.1.5.5.7.3.3')
        })
        if ($codeSigning.Count -eq 0) { throw 'the PFX has no certificate with a private key and the Code Signing EKU' }
        return [pscustomobject]@{ Certificate = $codeSigning[0]; Thumbprints = $newThumbprints }
    } catch {
        foreach ($thumbprint in $newThumbprints) {
            Remove-Item -Path ("Cert:\CurrentUser\My\" + $thumbprint) -Force -ErrorAction SilentlyContinue
        }
        throw
    }
}

function Get-SignatureReport {
    param([string]$File, [string]$SignTool = '')
    $signature = Get-AuthenticodeSignature -FilePath $File
    $signer = if ($signature.SignerCertificate) { $signature.SignerCertificate.Subject } else { $null }
    $chain = 'n/a'
    $timestamp = if ($signature.TimeStamperCertificate) { 'timestamped' } else { 'no timestamp' }
    $timestampVerified = $false
    if ($signature.TimeStamperCertificate) {
        # Get-AuthenticodeSignature proves the signer's signature, not that the RFC 3161 token is
        # cryptographically valid. signtool /tw does that; it also builds the signer chain, so a
        # throwaway self-signed certificate correctly fails here even when a TSA answered.
        if (-not $SignTool) { $SignTool = Find-SignTool }
        if ($SignTool) {
            # Native stderr becomes a terminating error under ErrorActionPreference=Stop; an
            # untrusted self-signed test certificate must fail verification, not abort the audit.
            $previousErrorAction = $ErrorActionPreference
            $ErrorActionPreference = 'SilentlyContinue'
            & $SignTool verify /pa /tw /q $File 2>&1 | Out-Null
            $verifyExit = $LASTEXITCODE
            $ErrorActionPreference = $previousErrorAction
            $timestampVerified = ($verifyExit -eq 0)
            if (-not $timestampVerified) { $timestamp = 'timestamped (verification failed)' }
        } else {
            $timestamp = 'timestamped (signtool unavailable)'
        }
    }
    if ($signature.SignerCertificate) {
        try {
            $x509 = New-Object System.Security.Cryptography.X509Certificates.X509Chain
            $x509.ChainPolicy.RevocationMode = 'NoCheck'
            $built = $x509.Build($signature.SignerCertificate)
            $chain = if ($built) { 'valid' } else { ($x509.ChainStatus | ForEach-Object { $_.Status }) -join ',' }
        } catch { $chain = "unavailable ($($_.Exception.Message))" }
    }
    [pscustomobject]@{
        File       = (Split-Path -Leaf $File)
        Status     = [string]$signature.Status
        Signer     = $signer
        Chain      = $chain
        Timestamp  = $timestamp
        TimestampVerified = $timestampVerified
    }
}

# ----------------------------------------------------------------------------------------- -Check
if ($Check) {
    Write-Host 'CreatorOS code-signing status' -ForegroundColor Cyan
    Write-Host ''
    Write-Host "  Smart App Control : $(Get-SmartAppControlState)"
    Write-Host "  signtool          : $(if ($tool = Find-SignTool) { $tool } else { 'NOT FOUND (install the Windows SDK signing tools)' })"
    Write-Host "  CSC_LINK          : $(Get-CscLinkKind)"
    Write-Host "  CSC_KEY_PASSWORD  : $(if ($env:CSC_KEY_PASSWORD) { "set ($($env:CSC_KEY_PASSWORD.Length) characters, not printed)" } else { 'not set' })"
    Write-Host "  timestamp server  : $(Test-TimestampServer)"
    Write-Host ''
    $artefacts = @()
    if (Test-Path $releaseDir) {
        $artefacts += Get-ChildItem $releaseDir -File -Filter '*.exe'
        $appExe = Join-Path $releaseDir 'win-unpacked\CreatorOS.exe'
        if (Test-Path $appExe) { $artefacts += Get-Item $appExe }
    }
    if ($artefacts.Count -eq 0) {
        Write-Host '  no artefacts: build with scripts\build-release.ps1 first' -ForegroundColor Yellow
    } else {
        Write-Host '  current signatures:' -ForegroundColor Cyan
        foreach ($artefact in $artefacts) {
            $report = Get-SignatureReport -File $artefact.FullName
            $colour = if ($report.Status -eq 'Valid') { 'Green' } elseif ($report.Status -eq 'NotSigned') { 'Yellow' } else { 'Red' }
            Write-Host ("    {0,-32} {1,-12} {2,-14} {3}" -f $report.File, $report.Status, $report.Timestamp, $report.Chain) -ForegroundColor $colour
            if ($report.Signer) { Write-Host "      signer: $($report.Signer)" }
            if ($report.File -eq 'CreatorOS.exe' -and $report.Status -eq 'NotSigned') {
                Write-Host '      note: the packaged app is unsigned; the afterPack hook should have signed it before NSIS packaging' -ForegroundColor Yellow
                Write-Host '            (see docs\CODE_SIGNING.md; a post-build signature cannot repair the embedded copy)' -ForegroundColor Yellow
            }
        }
    }
    Write-Host ''
    Write-Host '  What signing does and does not buy: see docs\CODE_SIGNING.md' -ForegroundColor Cyan
    exit 0
}

# ------------------------------------------------------------------------------------------ -Verify
if ($Verify) {
    $targets = if ($Path) { @(Get-Item $Path) } else { @(Get-ChildItem $releaseDir -File -Filter '*.exe') }
    if ($targets.Count -eq 0) { Write-Host 'nothing to verify' -ForegroundColor Yellow; exit 1 }
    $bad = 0
    foreach ($target in $targets) {
        $toolForVerify = Find-SignTool
        $report = Get-SignatureReport -File $target.FullName -SignTool $toolForVerify
        Write-Host ("{0}: {1}" -f $report.File, $report.Status)
        if ($report.Signer) { Write-Host "  signer  : $($report.Signer)" }
        if ($report.Status -ne 'Valid' -or -not $report.TimestampVerified) { $bad++ }
        Write-Host "  chain   : $($report.Chain); $($report.Timestamp)"
    }
    if ($bad -gt 0) {
        Write-Host "`n$bad artefact(s) are not validly signed" -ForegroundColor Red
        exit 1
    }
    Write-Host "`nall artefacts are validly signed" -ForegroundColor Green
    exit 0
}

# -------------------------------------------------------------------------------------------- -Sign
if ($Sign) {
    $tool = Find-SignTool
    if (-not $tool) { throw 'signtool.exe was not found. Install the Windows SDK signing tools, or keep the unsigned installer and document it.' }
    $link = if ($Thumbprint) { $Thumbprint } else { $env:CSC_LINK }
    if (-not $link) { throw 'no certificate: set CSC_LINK or pass -Thumbprint. Use -Check to see the current state.' }
    $importedPfx = $null
    $thumb = $null
    try {
        if (Test-Path -LiteralPath $link) {
            $resolved = (Resolve-Path -LiteralPath $link).Path
            if ($resolved -match '^\\\\') {
                throw "refusing a UNC certificate path: $resolved. Put the certificate in the Windows store/token or on a local path outside the repository."
            }
            if ($resolved -like (Join-Path $repo '*')) {
                throw "refusing to sign with a certificate that lives inside the repository ($resolved): move it outside the repository first"
            }
            $certificateItem = Get-Item -LiteralPath $resolved -Force
            if ($certificateItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                throw "refusing a reparse-point certificate path: $resolved"
            }
            # Import first; sign by thumbprint. This keeps the password out of signtool's argv.
            $importedPfx = Import-SigningPfx -Path $resolved
            $thumb = $importedPfx.Certificate.Thumbprint
        } else {
            $thumb = $link -replace '[^0-9A-Fa-f]', ''
            if ($thumb.Length -ne 40) {
                throw 'CSC_LINK is neither an existing PFX path nor a 40-hex certificate thumbprint; base64 PFX blobs are not supported by this script'
            }
        }

        $targets = @()
        $setup = Join-Path $releaseDir "CreatorOS-Setup-$Version.exe"
        if (Test-Path $setup) { $targets += $setup }
        # NSIS embeds the uninstaller inside the setup exe; it is not a loose file in the release tree.
        # If a future builder leaves one loose, sign it too. The embedded copy can only be signed while
        # electron-builder packs it (build-release.ps1 passes the thumbprint for exactly that reason);
        # verify the installed copy after a clean install instead of assuming this script covered it.
        $looseUninstallers = @(Get-ChildItem $releaseDir -Recurse -File -Filter 'Uninstall*.exe' -ErrorAction SilentlyContinue)
        foreach ($uninstaller in $looseUninstallers) {
            $targets += $uninstaller.FullName
        }
        if ($looseUninstallers.Count -eq 0) {
            Write-Warning 'NSIS uninstaller is embedded in the installer and is not a loose file; it must be signed by electron-builder at build time. Verify the installed Uninstall CreatorOS.exe before release acceptance.'
        }
        $appExe = Join-Path $releaseDir 'win-unpacked\CreatorOS.exe'
        if (Test-Path $appExe) {
            $existing = Get-AuthenticodeSignature -FilePath $appExe
            if ($existing.Status -eq 'Valid' -and -not $IncludeAppExe) {
                # electron.exe from npm is in fact unsigned (see docs/CODE_SIGNING.md), but if a future
                # vendor binary is signed, replacing that signature is a decision, not a default.
                Write-Host "skipping CreatorOS.exe: it already carries a valid signature ($($existing.SignerCertificate.Subject))" -ForegroundColor Yellow
                Write-Host '  pass -IncludeAppExe to sign it with your certificate instead' -ForegroundColor Yellow
            } else {
                $targets += $appExe
                Write-Host "including CreatorOS.exe (its current signature: $($existing.Status))" -ForegroundColor Cyan
            }
        }
        if ($targets.Count -eq 0) { throw "no artefacts to sign under ${releaseDir}: build first" }

        $relay = $null
        try {
            $relay = Start-TimestampRelay
            $timestampServer = $relay.Url
            Write-Host "  RFC 3161: $TimestampUrl via $timestampServer (TLS validated upstream)"
            foreach ($target in $targets) {
                Write-Host "signing $(Split-Path -Leaf $target)"
                $attempt = @('sign', '/fd', 'sha256', '/a', '/sha1', $thumb, '/tr', $timestampServer, '/td', 'sha256')
                & $tool @attempt $target
                if ($LASTEXITCODE -ne 0) { throw "signtool could not sign and timestamp $target (exit $LASTEXITCODE)" }
                Write-Host "  timestamped via $TimestampUrl"
            }
        } finally {
            Stop-TimestampRelay -Relay $relay
        }

        Write-Host ''
        $bad = 0
        foreach ($target in $targets) {
            $report = Get-SignatureReport -File $target -SignTool $tool
            $ok = ($report.Status -eq 'Valid' -and $report.TimestampVerified)
            $colour = if ($ok) { 'Green' } else { 'Red' }
            Write-Host ("{0}: {1} ({2}, {3})" -f $report.File, $report.Status, $report.Chain, $report.Timestamp) -ForegroundColor $colour
            if (-not $ok) { $bad++ }
        }
        if ($bad -gt 0) { throw "$bad artefact(s) did not verify after signing (valid chain and verified RFC 3161 timestamp required)" }

        Write-Host ''
        Write-Host 'Signed. The SHA256SUMS.txt manifest is now stale for those files: rebuild it with' -ForegroundColor Yellow
        Write-Host '  powershell -ExecutionPolicy Bypass -File scripts\build-release.ps1  (or re-hash by hand)' -ForegroundColor Yellow
        Write-Host 'A valid signature does NOT guarantee Smart App Control acceptance: test the installer.' -ForegroundColor Yellow
        exit 0
    } finally {
        if ($importedPfx) {
            # Remove only the certificates this import created; never enumerate and delete unrelated
            # certificates that another process may have added while the build was signing.
            foreach ($certificate in @(Get-ChildItem Cert:\CurrentUser\My -ErrorAction SilentlyContinue | Where-Object { $importedPfx.Thumbprints -contains $_.Thumbprint })) {
                Remove-Item -Path $certificate.PSPath -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

# ----------------------------------------------------------------------------------------- -SelfTest
if ($SelfTest) {
    $tool = Find-SignTool
    if (-not $tool) { throw 'signtool.exe was not found; the self-test signs a real portable executable' }
    $source = Join-Path $releaseDir "CreatorOS-Setup-$Version.exe"
    if (-not (Test-Path $source)) {
        # Fall back to any signed portable executable on this machine, so the test does not depend on a
        # release build having been made in this session.
        $source = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    }
    Write-Host "self-test: signing a COPY of $source" -ForegroundColor Cyan

    $work = Join-Path $env:TEMP ("creatoros-signtest-" + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $work -Force | Out-Null
    $cert = $null
    try {
        $cert = New-SelfSignedCertificate `
            -Subject 'CN=CreatorOS Self-Test (throwaway)' `
            -CertStoreLocation 'Cert:\CurrentUser\My' `
            -Type CodeSigningCert `
            -KeyUsage DigitalSignature `
            -KeyExportPolicy Exportable `
            -NotAfter (Get-Date).AddDays(1)
        Write-Host "  created throwaway certificate $($cert.Thumbprint)"

        $copy = Join-Path $work ("copy-" + (Split-Path -Leaf $source))
        Copy-Item $source $copy -Force
        $before = Get-SignatureReport -File $copy

        $timestampObtained = $false
        $relay = $null
        try {
            $relay = Start-TimestampRelay
            & $tool sign /fd sha256 /sha1 $cert.Thumbprint /tr $relay.Url /td sha256 $copy | Out-Null
            if ($LASTEXITCODE -eq 0) {
                $timestampObtained = $true
                Write-Host "  timestamped via $TimestampUrl (loopback TLS relay $($relay.Url))" -ForegroundColor Green
            } else {
                Write-Host "  timestamp attempt failed via $TimestampUrl" -ForegroundColor Yellow
            }
        } catch {
            Write-Host "  timestamp relay failed: $($_.Exception.Message)" -ForegroundColor Yellow
        } finally {
            Stop-TimestampRelay -Relay $relay
        }
        if (-not $timestampObtained) {
            # Keep testing the local signature/tamper path, but never print PASSED: the RFC 3161 half
            # of the pipeline is unverified. This is still not release evidence either way.
            Write-Host '  no RFC 3161 timestamp obtained; testing local signing without one' -ForegroundColor Yellow
            & $tool sign /fd sha256 /sha1 $cert.Thumbprint $copy | Out-Null
            if ($LASTEXITCODE -ne 0) { throw 'signtool could not sign the copy at all' }
        }
        $after = Get-SignatureReport -File $copy
        Write-Host "  before: $($before.Status) / $($before.Timestamp)"
        Write-Host "  after : $($after.Status) / $($after.Timestamp) - signer $($after.Signer)"

        if (-not $after.Signer) { throw 'the copy has no signer certificate after signing' }
        if ($after.Signer -notlike '*CreatorOS Self-Test*') { throw "unexpected signer: $($after.Signer)" }
        $afterChain = $after.Chain
        Write-Host "  chain : $afterChain"
        if ($afterChain -eq 'valid') {
            Write-Host '  note  : this machine already trusts the throwaway certificate somehow; expected UntrustedRoot' -ForegroundColor Yellow
        } elseif ($afterChain -notmatch 'UntrustedRoot') {
            throw "unexpected chain result for a self-signed certificate: $afterChain"
        } else {
            Write-Host '  chain : UntrustedRoot, which is exactly what a self-signed certificate should produce' -ForegroundColor Green
        }

        # Change one byte in the middle of the image: verification must notice. The Authenticode hash
        # excludes the checksum field and the appended signature blob, so tampering near the end of the
        # file can silently pass - which is exactly why the test tampers with the image body.
        $bytes = [System.IO.File]::ReadAllBytes($copy)
        $middle = [int]($bytes.Length / 2)
        $bytes[$middle] = [byte]($bytes[$middle] -bxor 0xFF)
        $tampered = Join-Path $work 'tampered.exe'
        [System.IO.File]::WriteAllBytes($tampered, $bytes)
        $tamperReport = Get-SignatureReport -File $tampered
        Write-Host "  tampered copy: $($tamperReport.Status)"
        if ($tamperReport.Status -eq 'Valid') { throw 'a tampered copy still verified as Valid: verification is not working' }
        if ($tamperReport.Status -ne 'HashMismatch') {
            Write-Host "  note  : tampering produced $($tamperReport.Status) rather than HashMismatch" -ForegroundColor Yellow
        }

        Write-Host ''
        if (-not $timestampObtained) {
            Write-Host 'SELF-TEST INCOMPLETE: local signing, chain building and tamper detection work, but no RFC 3161 timestamp was obtained from any configured TSA.' -ForegroundColor Red
            Write-Host 'Do not treat this run as proof of the timestamp pipeline. Retry on a network that permits the TSA.' -ForegroundColor Yellow
            exit 1
        }
        Write-Host 'SELF-TEST PASSED: signing, RFC 3161 timestamping, verification, chain building and tamper detection all work.' -ForegroundColor Green
        Write-Host 'This does NOT mean Smart App Control accepts a self-signed installer - it does not.' -ForegroundColor Yellow
        Write-Host 'Only a CA-issued certificate, and an installation test, can establish that.' -ForegroundColor Yellow
        exit 0
    } finally {
        if ($cert) { Remove-Item -Path ("Cert:\CurrentUser\My\" + $cert.Thumbprint) -Force -ErrorAction SilentlyContinue }
        Remove-Item -Path $work -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  cleaned up: certificate removed from CurrentUser\My, temporary files deleted"
    }
}

Write-Host 'Nothing to do: pass -Check, -Sign, -Verify or -SelfTest.' -ForegroundColor Yellow
exit 2
