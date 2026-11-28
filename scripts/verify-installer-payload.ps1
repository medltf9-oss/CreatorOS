<#
.SYNOPSIS
    Verifies the application and uninstaller embedded inside a CreatorOS NSIS installer.

.DESCRIPTION
    A valid signature on the installer says nothing about the files that the NSIS archive contains.
    electron-builder creates app-64.7z and the uninstaller before it builds the outer installer, so a
    post-build signature on win-unpacked\CreatorOS.exe is too late. This script extracts the installer
    with 7-Zip and checks the exact embedded bytes:

      * the embedded CreatorOS.exe (archive root) has the same SHA-256 as the expected win-unpacked app;
      * the extracted embedded app tree passes verify-runtime-hardening.cjs (fuses, ASAR integrity,
        and backend integrity manifest);
      * that embedded app is Valid, chain-trusted and has a verified RFC 3161 timestamp;
      * the generated Uninstall CreatorOS.exe is Valid and has a verified RFC 3161 timestamp;
      * optionally, both subjects exactly equal the approved publisher.

    It is a build-host verification, not a clean-machine acceptance test. 7-Zip is required.

.PARAMETER Installer
    Path to CreatorOS-Setup-<version>.exe.

.PARAMETER ExpectedApp
    The signed win-unpacked app to compare against. Default: sibling win-unpacked\CreatorOS.exe.

.PARAMETER ExpectedPublisher
    Exact certificate Subject to require, for example 'CN=CreatorOS, O=...'. A substring is refused.
    Default: the outer installer's signer subject; the embedded app and uninstaller must match it.

.PARAMETER RequireSignature
    Fail on any unsigned, untrusted, unpublished or untimestamped target.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\verify-installer-payload.ps1 `
      -Installer releases\1.0.0\CreatorOS-Setup-1.0.0.exe -RequireSignature
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Installer,
    [string]$ExpectedApp = '',
    [string]$ExpectedPublisher = '',
    [switch]$RequireSignature
)

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$installerPath = (Resolve-Path -LiteralPath $Installer).Path
if (-not (Test-Path -LiteralPath $installerPath -PathType Leaf)) { throw "installer not found: $installerPath" }
if (-not $ExpectedApp) {
    $ExpectedApp = Join-Path (Split-Path -Parent $installerPath) 'win-unpacked\CreatorOS.exe'
}
if (-not (Test-Path -LiteralPath $ExpectedApp -PathType Leaf)) { throw "expected app not found: $ExpectedApp" }
$ExpectedApp = (Resolve-Path -LiteralPath $ExpectedApp).Path

function Find-SevenZip {
    $command = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    foreach ($candidate in @('C:\Program Files\7-Zip\7z.exe', 'C:\Program Files (x86)\7-Zip\7z.exe')) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

function Find-SignTool {
    $command = Get-Command 'signtool.exe' -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
    if (Test-Path -LiteralPath $kits) {
        $found = Get-ChildItem -LiteralPath $kits -Recurse -Filter 'signtool.exe' -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match '\\x64\\signtool\.exe$' } |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    return $null
}

# Bind the embedded files to the outer installer's signer, not merely to "some valid signature".
if (-not $ExpectedPublisher) {
    $outerSignature = Get-AuthenticodeSignature -LiteralPath $installerPath
    if ($outerSignature.SignerCertificate) {
        $ExpectedPublisher = [string]$outerSignature.SignerCertificate.Subject
        Write-Host "publisher: derived from outer installer: $ExpectedPublisher"
    }
}

$sevenZip = Find-SevenZip
if (-not $sevenZip) { throw '7-Zip (7z.exe) is required to inspect the embedded installer payload' }
$signTool = Find-SignTool
if ($RequireSignature -and -not $signTool) { throw 'signtool.exe is required for -RequireSignature' }
$hardeningVerifier = Join-Path $scriptDir 'verify-runtime-hardening.cjs'
if (-not (Test-Path -LiteralPath $hardeningVerifier -PathType Leaf)) {
    throw "runtime hardening verifier not found: $hardeningVerifier"
}
$nodeCmd = Get-Command 'node' -ErrorAction SilentlyContinue
if (-not $nodeCmd) { throw 'Node.js (node) is required to verify embedded runtime hardening' }
$signatureFailures = @()

function Assert-EmbeddedSignature {
    param([string]$Path, [string]$Label)
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    $timestamped = [bool]$signature.TimeStamperCertificate
    $timestampVerified = $false
    if ($timestamped -and $signTool) {
        $previous = $ErrorActionPreference
        $ErrorActionPreference = 'SilentlyContinue'
        & $signTool verify /pa /tw /q $Path 2>&1 | Out-Null
        $verifyExit = $LASTEXITCODE
        $ErrorActionPreference = $previous
        $timestampVerified = ($verifyExit -eq 0)
    }
    $subject = if ($signature.SignerCertificate) { [string]$signature.SignerCertificate.Subject } else { '' }
    $publisherOk = (-not $ExpectedPublisher) -or ($subject -ceq $ExpectedPublisher)
    $ok = ($signature.Status -eq 'Valid') -and (-not $RequireSignature -or ($timestamped -and $timestampVerified -and $publisherOk))
    Write-Host ("  [{0}] {1}: status={2}, timestamp={3}, verified={4}, subject={5}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $Label, $signature.Status, $timestamped, $timestampVerified, $subject)
    if (-not $ok) {
        $reasons = @()
        if ($signature.Status -ne 'Valid') { $reasons += "status=$($signature.Status)" }
        if ($RequireSignature -and -not $timestamped) { $reasons += 'no timestamp' }
        if ($RequireSignature -and $timestamped -and -not $timestampVerified) { $reasons += 'timestamp/chains did not verify' }
        if ($RequireSignature -and -not $publisherOk) { $reasons += "subject is not exactly '$ExpectedPublisher'" }
        $script:signatureFailures += "$Label`: $($reasons -join '; ')"
    }
}

$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("creatoros-installer-payload-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    Write-Host "installer: $installerPath"
    & $sevenZip x $installerPath "-o$temp" -y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw '7-Zip could not extract the installer' }

    $appArchive = @(Get-ChildItem -LiteralPath $temp -Recurse -File -Filter 'app-64.7z' -ErrorAction SilentlyContinue)
    if ($appArchive.Count -ne 1) { throw "expected exactly one app-64.7z in the installer, found $($appArchive.Count)" }
    $appDir = Join-Path $temp 'embedded-app'
    New-Item -ItemType Directory -Path $appDir | Out-Null
    & $sevenZip x $appArchive[0].FullName "-o$appDir" -y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw '7-Zip could not extract app-64.7z' }

    $embeddedApp = Join-Path $appDir 'CreatorOS.exe'
    if (-not (Test-Path -LiteralPath $embeddedApp -PathType Leaf)) { throw "embedded app not found: $embeddedApp" }
    $embeddedHash = (Get-FileHash -LiteralPath $embeddedApp -Algorithm SHA256).Hash.ToLower()
    $expectedHash = (Get-FileHash -LiteralPath $ExpectedApp -Algorithm SHA256).Hash.ToLower()
    if ($embeddedHash -ne $expectedHash) { throw "embedded app hash $embeddedHash does not match win-unpacked app $expectedHash" }
    Write-Host "  [PASS] embedded app hash matches win-unpacked\CreatorOS.exe: $embeddedHash"

    & $nodeCmd.Source $hardeningVerifier --app $appDir
    if ($LASTEXITCODE -ne 0) { throw 'embedded app failed runtime hardening verification' }

    Assert-EmbeddedSignature -Path $embeddedApp -Label 'embedded CreatorOS.exe'

    $uninstaller = @(Get-ChildItem -LiteralPath $temp -Recurse -File -Filter 'Uninstall*.exe' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notlike "$appDir*" })
    if ($uninstaller.Count -ne 1) { throw "expected exactly one embedded uninstaller, found $($uninstaller.Count)" }
    Assert-EmbeddedSignature -Path $uninstaller[0].FullName -Label 'embedded uninstaller'

    Assert-EmbeddedSignature -Path $installerPath -Label 'outer installer'
    if ($signatureFailures.Count -gt 0) {
        throw "installer payload failed: $($signatureFailures -join ' | ')"
    }
    Write-Host 'INSTALLER PAYLOAD: PASS' -ForegroundColor Green
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
