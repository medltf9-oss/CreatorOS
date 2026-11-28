#Requires -Version 5.1
<#
.SYNOPSIS
  Collect exact source-to-artifact provenance and signature evidence for one release directory.

.DESCRIPTION
  Reads release-provenance.json, the installer, the SBOMs, the runtime inventory and the PE signing
  audit, re-hashes every named file and writes one JSON record. With -RequireSigned, exits non-zero
  unless the installer is validly signed, has a verified RFC 3161 timestamp, matches -Publisher,
  production provenance is clean, and the PE audit is release-ready.

  This script does not build, sign, publish, tag, or change any artifact. Run it after the signed
  build and signing audit, before publishing.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$Artifact,
    [string]$Output,
    [string]$Publisher,
    [switch]$RequireSigned
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $repo (Join-Path 'releases' $Version)
if (-not (Test-Path -LiteralPath $releaseDir -PathType Container)) {
    throw "release directory not found: $releaseDir"
}
if ([string]::IsNullOrWhiteSpace($Artifact)) {
    $Artifact = Join-Path $releaseDir "CreatorOS-Setup-$Version.exe"
}
if (-not (Test-Path -LiteralPath $Artifact -PathType Leaf)) { throw "installer not found: $Artifact" }
$artifactItem = Get-Item -LiteralPath $Artifact
$artifactHash = (Get-FileHash -LiteralPath $Artifact -Algorithm SHA256).Hash.ToLowerInvariant()
$provenancePath = Join-Path $releaseDir 'release-provenance.json'
if (-not (Test-Path -LiteralPath $provenancePath)) { throw "provenance not found: $provenancePath" }
$provenance = Get-Content -LiteralPath $provenancePath -Raw | ConvertFrom-Json

function Find-SignTool {
    $kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
    $candidates = @()
    if (Test-Path -LiteralPath $kits) {
        $candidates = Get-ChildItem -LiteralPath $kits -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'x64\signtool.exe' }
    }
    $candidates += @(
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\App Certification Kit\signtool.exe'),
        (Join-Path $env:ProgramFiles 'Windows Kits\10\App Certification Kit\signtool.exe')
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $onPath = Get-Command signtool.exe -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    return $null
}

$failures = [System.Collections.Generic.List[string]]::new()
function Add-Failure([string]$message) { $script:failures.Add($message) }
function Get-FileRecord([string]$path, [string]$label) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    $item = Get-Item -LiteralPath $path
    return [ordered]@{
        label = $label
        name = $item.Name
        size_bytes = $item.Length
        sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}

$namedFiles = [ordered]@{}
$namedFiles['installer'] = Get-FileRecord $Artifact 'installer'
$namedFiles['provenance'] = Get-FileRecord $provenancePath 'release-provenance'
$namedFiles['sbom_artifact'] = Get-FileRecord (Join-Path $releaseDir 'sbom.cdx.json') 'artifact SBOM'
$namedFiles['sbom_source'] = Get-FileRecord (Join-Path $releaseDir 'sbom-source.cdx.json') 'source SBOM'
$namedFiles['sbom_prerequisites'] = Get-FileRecord (Join-Path $releaseDir 'sbom-prerequisites.cdx.json') 'prerequisites SBOM'
$namedFiles['runtime_inventory'] = Get-FileRecord (Join-Path $releaseDir 'runtime-inventory.json') 'runtime inventory'
$namedFiles['runtime_manifest'] = Get-FileRecord (Join-Path $repo 'app\backend\runtime-manifest.json') 'committed runtime manifest'
$namedFiles['sha256sums'] = Get-FileRecord (Join-Path $releaseDir 'SHA256SUMS.txt') 'SHA256SUMS'
$namedFiles['blockmap'] = Get-FileRecord (Join-Path $releaseDir "CreatorOS-Setup-$Version.exe.blockmap") 'blockmap'
$auditJson = Join-Path $repo (Join-Path 'docs\release\evidence' "signing-target-audit-$Version.json")
$namedFiles['signing_audit'] = Get-FileRecord $auditJson 'PE signing audit'

$sboms = [ordered]@{}
foreach ($key in @('sbom_artifact','sbom_source','sbom_prerequisites')) {
    $rec = $namedFiles[$key]
    if ($null -eq $rec) { Add-Failure "missing $key"; continue }
    try {
        $doc = Get-Content -LiteralPath (Join-Path $releaseDir $rec.name) -Raw | ConvertFrom-Json
        $sboms[$key] = [ordered]@{
            serial_number = $doc.serialNumber
            spec_version = $doc.specVersion
            component = $doc.metadata.component.name
            component_version = $doc.metadata.component.version
        }
    } catch { Add-Failure "$key is not valid JSON: $($_.Exception.Message)" }
}

$signature = [ordered]@{
    status = 'Unknown'
    status_message = $null
    signer_subject = $null
    signer_issuer = $null
    signer_thumbprint = $null
    signer_serial = $null
    signer_not_before = $null
    signer_not_after = $null
    timestamp_present = $false
    timestamp_subject = $null
    timestamp_not_before = $null
    timestamp_not_after = $null
    signtool_verified = $false
    signtool_exit = $null
    signtool_output = $null
    publisher_matches = $false
}
$sig = Get-AuthenticodeSignature -LiteralPath $Artifact
$signature.status = [string]$sig.Status
$signature.status_message = [string]$sig.StatusMessage
if ($null -ne $sig.SignerCertificate) {
    $cert = $sig.SignerCertificate
    $signature.signer_subject = $cert.Subject
    $signature.signer_issuer = $cert.Issuer
    $signature.signer_thumbprint = $cert.Thumbprint
    $signature.signer_serial = $cert.SerialNumber
    $signature.signer_not_before = $cert.NotBefore.ToUniversalTime().ToString('o')
    $signature.signer_not_after = $cert.NotAfter.ToUniversalTime().ToString('o')
}
if ($null -ne $sig.TimeStamperCertificate) {
    $ts = $sig.TimeStamperCertificate
    $signature.timestamp_present = $true
    $signature.timestamp_subject = $ts.Subject
    $signature.timestamp_not_before = $ts.NotBefore.ToUniversalTime().ToString('o')
    $signature.timestamp_not_after = $ts.NotAfter.ToUniversalTime().ToString('o')
}
if (-not [string]::IsNullOrWhiteSpace($Publisher) -and $null -ne $sig.SignerCertificate) {
    $signature.publisher_matches = $sig.SignerCertificate.Subject -ceq $Publisher
}

$signtool = Find-SignTool
if ($null -ne $signtool) {
    $verifyOutput = & $signtool verify /pa /tw /q $Artifact 2>&1
    $signature.signtool_exit = $LASTEXITCODE
    $signature.signtool_output = (($verifyOutput | Out-String).Trim())
    $signature.signtool_verified = ($LASTEXITCODE -eq 0 -and $sig.Status -eq 'Valid' -and $signature.timestamp_present)
} else {
    $signature.signtool_output = 'signtool.exe not found; timestamp verification was not independently performed on this machine'
}

$inventory = $null
if ($null -ne $namedFiles['runtime_inventory']) {
    try { $inventory = Get-Content -LiteralPath (Join-Path $releaseDir 'runtime-inventory.json') -Raw | ConvertFrom-Json } catch { Add-Failure 'runtime inventory is not valid JSON' }
}
$audit = $null
if ($null -ne $namedFiles['signing_audit']) {
    try { $audit = Get-Content -LiteralPath $auditJson -Raw | ConvertFrom-Json } catch { Add-Failure 'signing audit is not valid JSON' }
}

$checks = [ordered]@{
    provenance_artifact_hash_matches = ($provenance.artifact_sha256 -eq $artifactHash)
    provenance_artifact_name_matches = ($provenance.artifact_name -eq $artifactItem.Name)
    provenance_release_matches = ([string]$provenance.release -eq [string]$Version)
    provenance_clean_tree = ($provenance.clean_tree -eq $true)
    artifact_sbom_hash_matches = ($null -ne $namedFiles['sbom_artifact'] -and $provenance.artifact_sbom_sha256 -eq $namedFiles['sbom_artifact'].sha256)
    source_sbom_hash_matches = ($null -ne $namedFiles['sbom_source'] -and $provenance.source_sbom_sha256 -eq $namedFiles['sbom_source'].sha256)
    prerequisites_sbom_hash_matches = ($null -ne $namedFiles['sbom_prerequisites'] -and $provenance.prerequisites_sbom_sha256 -eq $namedFiles['sbom_prerequisites'].sha256)
    runtime_manifest_hash_matches = ($null -ne $namedFiles['runtime_manifest'] -and $provenance.runtime_manifest_sha256 -eq $namedFiles['runtime_manifest'].sha256)
    runtime_inventory_payload_matches = ($null -ne $namedFiles['runtime_inventory'] -and $inventory.payload.tree_sha256 -eq $provenance.payload_tree_sha256 -and [int]$inventory.payload.file_count -eq [int]$provenance.payload_file_count)
    signature_valid = ($sig.Status -eq 'Valid')
    timestamp_present = ($signature.timestamp_present -eq $true)
    timestamp_verified = ($signature.signtool_verified -eq $true)
    publisher_matches = if ([string]::IsNullOrWhiteSpace($Publisher)) { $null } else { $signature.publisher_matches }
    signing_audit_release_ready = ($null -ne $audit -and $audit.release_ready -eq $true)
}
foreach ($key in $checks.Keys) {
    if ($checks[$key] -eq $false) { Add-Failure "check failed: $key" }
}
if ($null -eq $audit) { Add-Failure 'signing audit missing' }
if ($null -eq $signtool) { Add-Failure 'signtool unavailable, cannot verify timestamp' }
if ($RequireSigned -and [string]::IsNullOrWhiteSpace($Publisher)) { Add-Failure '-RequireSigned needs -Publisher with the approved publisher string' }

$gitTree = $null
$gitCommitDate = $null
$git = Get-Command git.exe -ErrorAction SilentlyContinue
if ($null -ne $git -and $provenance.source_commit) {
    Push-Location $repo
    try {
        $gitTree = (& $git.Source rev-parse "$($provenance.source_commit)^{tree}" 2>$null | Out-String).Trim()
        $gitCommitDate = (& $git.Source show -s --format=%cI $provenance.source_commit 2>$null | Out-String).Trim()
        $currentHead = (& $git.Source rev-parse HEAD 2>$null | Out-String).Trim()
        $currentTimestamp = (& $git.Source log -1 --format=%cI 2>$null | Out-String).Trim()
        if ([string]$provenance.source_commit -ne $currentHead) {
            Add-Failure "provenance source_commit $($provenance.source_commit) is not the checked-out HEAD $currentHead"
        }
        if ([string]$provenance.source_timestamp -ne $currentTimestamp) {
            Add-Failure 'provenance source_timestamp does not match the checked-out commit'
        }
    } finally { Pop-Location }
}

$record = [ordered]@{
    schema = 'creatoros.release-evidence.v1'
    generated_at = (Get-Date).ToUniversalTime().ToString('o')
    release = [string]$Version
    artifact = [ordered]@{
        name = $artifactItem.Name
        size_bytes = $artifactItem.Length
        sha256 = $artifactHash
    }
    source = [ordered]@{
        commit = $provenance.source_commit
        commit_date = $gitCommitDate
        tree = $gitTree
        clean_tree = $provenance.clean_tree
        source_timestamp = $provenance.source_timestamp
    }
    build = [ordered]@{
        builder = $provenance.builder
        built_at = $provenance.built_at
        payload_tree_sha256 = $provenance.payload_tree_sha256
        payload_file_count = $provenance.payload_file_count
        runtime_manifest_sha256 = $provenance.runtime_manifest_sha256
    }
    signature = $signature
    sboms = $sboms
    signing_audit = if ($null -eq $audit) { $null } else { [ordered]@{
        path = $auditJson.Substring($repo.Length).TrimStart('\')
        sha256 = $namedFiles['signing_audit'].sha256
        pe_files = $audit.pe_file_count
        must_sign = $audit.required_count
        must_sign_failures = $audit.required_bad_count
        vendor_failures = $audit.vendor_bad_count
        review_required = $audit.review_count
        release_ready = $audit.release_ready
    } }
    files = $namedFiles
    checks = $checks
    failures = @($failures)
    release_ready = ($failures.Count -eq 0)
}

if ([string]::IsNullOrWhiteSpace($Output)) {
    $Output = Join-Path $releaseDir "release-evidence-$Version.json"
}
$outDir = Split-Path -Parent $Output
if (-not (Test-Path -LiteralPath $outDir -PathType Container)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
$record | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $Output -Encoding UTF8
Write-Output "Release evidence: $Output"
Write-Output "Artifact: $($artifactItem.Name) $($artifactItem.Length) bytes $artifactHash"
Write-Output "Signature: $($signature.status); timestamp present: $($signature.timestamp_present); signtool verified: $($signature.signtool_verified); publisher match: $($signature.publisher_matches)"
Write-Output "Release ready: $($record.release_ready)"
foreach ($f in $failures) { Write-Output "FAIL: $f" }
if ($RequireSigned -and -not $record.release_ready) { exit 1 }
exit 0
