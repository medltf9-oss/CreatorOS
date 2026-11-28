<#
.SYNOPSIS
    Enumerates every PE file in a CreatorOS release directory and classifies its signing policy.

.DESCRIPTION
    This is an audit tool, not a signer. It answers three questions for the exact bytes on disk:
      * which PE files are CreatorOS-owned and must carry a CreatorOS Authenticode signature;
      * which PE files are third-party and must keep their vendor signature;
      * which unsigned files are deliberate (for example wheel-provided .pyd) and must be pinned by hash.

    A release-ready audit exits 0 only with -RequireReleaseReady; the default is a report-only run so
    an unsigned candidate can be audited without pretending it is signed.

.PARAMETER ReleaseVersion
    Version under releases\<version>. Defaults to app\desktop\package.json.

.PARAMETER ReleaseDirectory
    Explicit release directory (overrides ReleaseVersion).

.PARAMETER JsonOut
    JSON report path. Default: docs\release\evidence\signing-target-audit-<version>.json.

.PARAMETER MarkdownOut
    Markdown report path. Default: docs\release\evidence\signing-target-audit-<version>.md.

.PARAMETER RequireReleaseReady
    Exit 1 when any must-sign PE is not Valid with a signtool /tw-verified timestamp, or a required installer/app shell is absent.
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\audit-signing-targets.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\audit-signing-targets.ps1 -RequireReleaseReady
#>
[CmdletBinding()]
param(
    [string]$ReleaseVersion = '',
    [string]$ReleaseDirectory = '',
    [string]$InstalledRoot = '',
    [string]$JsonOut = '',
    [string]$MarkdownOut = '',
    [switch]$RequireReleaseReady
)

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDir 'lib\signature-verification.ps1')
$repo = (Resolve-Path (Join-Path $scriptDir '..')).Path
if (-not $ReleaseVersion) {
    $ReleaseVersion = (Get-Content (Join-Path $repo 'app\desktop\package.json') -Raw | ConvertFrom-Json).version
}
$releaseDir = if ($ReleaseDirectory) { (Resolve-Path $ReleaseDirectory).Path } else { Join-Path $repo "releases\$ReleaseVersion" }
if (-not (Test-Path -LiteralPath $releaseDir)) { throw "release directory not found: $releaseDir" }
if ($InstalledRoot -and -not (Test-Path -LiteralPath $InstalledRoot)) { throw "installed root not found: $InstalledRoot" }
if (-not $JsonOut) { $JsonOut = Join-Path $repo "docs\release\evidence\signing-target-audit-$ReleaseVersion.json" }
if (-not $MarkdownOut) { $MarkdownOut = Join-Path $repo "docs\release\evidence\signing-target-audit-$ReleaseVersion.md" }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $JsonOut) | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $MarkdownOut) | Out-Null

function Test-PeFile {
    param([string]$Path)
    try {
        $stream = [System.IO.File]::OpenRead($Path)
        try {
            if ($stream.Length -lt 64) { return $false }
            $reader = New-Object System.IO.BinaryReader($stream)
            if ($reader.ReadByte() -ne 0x4D -or $reader.ReadByte() -ne 0x5A) { return $false }
            $stream.Position = 0x3C
            $offset = $reader.ReadInt32()
            if ($offset -lt 0 -or $offset + 4 -gt $stream.Length) { return $false }
            $stream.Position = $offset
            $sig = $reader.ReadBytes(4)
            return ($sig.Length -eq 4 -and $sig[0] -eq 0x50 -and $sig[1] -eq 0x45 -and $sig[2] -eq 0 -and $sig[3] -eq 0)
        } finally { $stream.Dispose() }
    } catch { return $false }
}

function Get-Classification {
    param([string]$RelativePath, [string]$Status, [string]$Signer)
    $p = $RelativePath -replace '/', '\'
    $p = $p -replace '^installed\\', ''
    $leaf = Split-Path -Leaf $p
    $isPython = $Signer -match 'Python Software Foundation'
    $isMicrosoft = $Signer -match 'Microsoft Corporation'
    $isElectron = $p -notmatch '\\resources\\backend\\' -and ($p -match '^win-unpacked\\(CreatorOS\.exe|.*\.dll)$' -or $p -match '^[^\\]+\.dll$')
    if ($p -eq "CreatorOS-Setup-$ReleaseVersion.exe") {
        return [pscustomobject]@{ category='installer'; policy='must-sign'; rationale='user-downloaded NSIS installer'; required=$true }
    }
    if ($leaf -match '^Uninstall.*\.exe$') {
        return [pscustomobject]@{ category='uninstaller'; policy='must-sign'; rationale='NSIS uninstaller executes locally with user privileges'; required=$true }
    }
    if ($p -eq 'win-unpacked\CreatorOS.exe' -or $p -eq 'CreatorOS.exe') {
        return [pscustomobject]@{ category='app-shell'; policy='must-sign'; rationale='installed application entry point'; required=$true }
    }
    if ($p -eq 'win-unpacked\resources\elevate.exe' -or $p -eq 'resources\elevate.exe') {
        return [pscustomobject]@{ category='installer-helper'; policy=if($Status -eq 'Valid'){'keep-vendor'}else{'keep-unsigned-pinned'}; rationale='electron-builder elevation helper; per-user install does not elevate and the file is covered by the signed app tree'; required=$false }
    }
    if ($p -match '^win-unpacked\\resources\\backend\\' -or $p -match '^resources\\backend\\') {
        if ($isPython -or $isMicrosoft) {
            return [pscustomobject]@{ category='runtime-vendor'; policy='keep-vendor'; rationale='signed CPython/Microsoft runtime; re-signing destroys the vendor chain'; required=$false }
        }
        if ($leaf -match '\.pyd$' -and $Status -eq 'NotSigned') {
            return [pscustomobject]@{ category='python-extension'; policy='keep-unsigned-pinned'; rationale='wheel native extension; SHA-256 and RECORD pin it; signing would imply CreatorOS authorship'; required=$false }
        }
        if ($leaf -match '^pythonw?\.exe$' -and $Status -eq 'NotSigned') {
            return [pscustomobject]@{ category='runtime-binary'; policy='review'; rationale='interpreter executable is not vendor-signed; replace with PSF build or document'; required=$false }
        }
        return [pscustomobject]@{ category='runtime-other'; policy=if($Status -eq 'Valid'){'keep-vendor'}else{'review'}; rationale='backend payload PE'; required=$false }
    }
    if ($isElectron) {
        return [pscustomobject]@{ category='electron-vendor'; policy=if($Status -eq 'Valid'){'keep-vendor'}else{'keep-unsigned-pinned'}; rationale='Electron runtime; CreatorOS must not re-sign vendor binaries'; required=$false }
    }
    if ($isPython -or $isMicrosoft) {
        return [pscustomobject]@{ category='vendor-signed'; policy='keep-vendor'; rationale='third-party signed PE'; required=$false }
    }
    return [pscustomobject]@{ category='other'; policy='review'; rationale='unclassified PE; decide before release'; required=$false }
}

$roots = @([pscustomobject]@{ Path=$releaseDir; Prefix='' })
if ($InstalledRoot) { $roots += [pscustomobject]@{ Path=(Resolve-Path $InstalledRoot).Path; Prefix='installed\' } }
$files = @()
foreach ($root in $roots) {
    $files += @(Get-ChildItem -LiteralPath $root.Path -Recurse -File | Where-Object { Test-PeFile $_.FullName } | ForEach-Object { [pscustomobject]@{ File=$_; Root=$root } })
}
$rows = foreach ($item in $files) {
    $file = $item.File
    $sig = $null
    try { $sig = Get-AuthenticodeSignature -LiteralPath $file.FullName } catch { }
    $status = if ($sig) { [string]$sig.Status } else { 'Unknown' }
    $signer = if ($sig -and $sig.SignerCertificate) { $sig.SignerCertificate.Subject } else { '' }
    $issuer = if ($sig -and $sig.SignerCertificate) { $sig.SignerCertificate.Issuer } else { '' }
    $thumbprint = if ($sig -and $sig.SignerCertificate) { $sig.SignerCertificate.Thumbprint } else { '' }
    $timestamped = [bool]($sig -and $sig.TimeStamperCertificate)
    $relative = $item.Root.Prefix + $file.FullName.Substring($item.Root.Path.Length + 1)
    $class = Get-Classification -RelativePath $relative -Status $status -Signer $signer
    $timestampVerified = if ($class.required -and $timestamped) { Test-Rfc3161Timestamp -Path $file.FullName } elseif (-not $class.required) { $null } else { $false }
    [pscustomobject][ordered]@{
        path = $relative
        size = $file.Length
        sha256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        category = $class.category
        policy = $class.policy
        required = [bool]$class.required
        rationale = $class.rationale
        signature_status = $status
        signer_subject = $signer
        signer_issuer = $issuer
        signer_thumbprint = $thumbprint
        timestamped = $timestamped
        timestamp_verified = $timestampVerified
        product_version = $file.VersionInfo.ProductVersion
        file_version = $file.VersionInfo.FileVersion
    }
}
$rows = @($rows | Sort-Object category, path)
$required = @($rows | Where-Object { $_.required })
$requiredBad = @($required | Where-Object { $_.signature_status -ne 'Valid' -or -not $_.timestamp_verified })
$vendorBad = @($rows | Where-Object { $_.policy -eq 'keep-vendor' -and $_.signature_status -ne 'Valid' })
$unsafe = @($rows | Where-Object { $_.policy -in @('review','review-remove-or-accept') })
$missing = @()
if (-not ($rows | Where-Object { $_.category -eq 'installer' })) { $missing += 'installer' }
if (-not ($rows | Where-Object { $_.category -eq 'app-shell' })) { $missing += 'app-shell' }
$releaseReady = ($requiredBad.Count -eq 0 -and $vendorBad.Count -eq 0 -and $unsafe.Count -eq 0 -and $missing.Count -eq 0)
$report = [ordered]@{
    schema = 'creatoros.signing-target-audit.v1'
    generated_at = (Get-Date).ToUniversalTime().ToString('o')
    release_version = $ReleaseVersion
    release_directory = $releaseDir
    installed_root = $InstalledRoot
    pe_file_count = $rows.Count
    required_count = $required.Count
    required_bad_count = $requiredBad.Count
    vendor_bad_count = $vendorBad.Count
    review_count = $unsafe.Count
    missing = $missing
    release_ready = $releaseReady
    files = $rows
}
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $JsonOut -Encoding utf8

$md = New-Object System.Collections.Generic.List[string]
$md.Add("# Signing target audit - CreatorOS $ReleaseVersion")
$md.Add('')
$md.Add("Generated: $($report.generated_at)")
$md.Add('')
$md.Add("Release directory: ``$releaseDir``")
$md.Add('')
$md.Add('| Metric | Value |')
$md.Add('| --- | ---: |')
$md.Add("| PE files | $($rows.Count) |")
$md.Add("| Must-sign targets | $($required.Count) |")
$md.Add("| Must-sign failures | $($requiredBad.Count) |")
$md.Add("| Vendor-signature failures | $($vendorBad.Count) |")
$md.Add("| Review-required files | $($unsafe.Count) |")
$md.Add("| Release ready | $releaseReady |")
$md.Add('')
$md.Add('| Path | Category | Policy | Sig status | Timestamp | Signer | SHA-256 |')
$md.Add('| --- | --- | --- | --- | --- | --- | --- |')
foreach ($row in $rows) {
    $signer = if ($row.signer_subject) { $row.signer_subject -replace '\|','/' } else { '(none)' }
    $md.Add("| ``$($row.path)`` | $($row.category) | $($row.policy) | $($row.signature_status) | $($row.timestamped) | $signer | ``$($row.sha256.Substring(0,16))...`` |")
}
$md.Add('')
$md.Add('## Required signing targets')
$md.Add('')
if ($required.Count -eq 0) { $md.Add('None found.') }
else {
    foreach ($row in $required) {
        $state = if ($row.signature_status -eq 'Valid' -and $row.timestamp_verified) { 'PASS' } else { '**FAIL**' }
        $md.Add("- $state ``$($row.path)`` - $($row.signature_status), timestamp_present=$($row.timestamped), timestamp_verified=$($row.timestamp_verified)")
    }
}
$md.Add('')
$md.Add('## Review items')
$md.Add('')
if ($unsafe.Count -eq 0) { $md.Add('None.') }
else { foreach ($row in $unsafe) { $md.Add("- ``$($row.path)`` - $($row.category): $($row.rationale)") } }
$md.Add('')
$md.Add('This audit does not prove Smart App Control or SmartScreen acceptance. That requires a signed artifact on a clean SAC-enforced machine.')
Set-Content -LiteralPath $MarkdownOut -Value $md -Encoding utf8

Write-Host "PE files: $($rows.Count)"
Write-Host "Must-sign targets: $($required.Count); failures: $($requiredBad.Count)"
Write-Host "Review required: $($unsafe.Count); vendor signature failures: $($vendorBad.Count)"
Write-Host "JSON: $JsonOut"
Write-Host "Markdown: $MarkdownOut"
if ($RequireReleaseReady -and -not $releaseReady) {
    Write-Host 'SIGNING TARGET AUDIT: NOT RELEASE READY' -ForegroundColor Red
    exit 1
}
Write-Host 'SIGNING TARGET AUDIT: report-only' -ForegroundColor Yellow
