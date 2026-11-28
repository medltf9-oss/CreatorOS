<#
.SYNOPSIS
    Static release-security policy checks that can run in CI without a certificate.
.DESCRIPTION
    These are deliberately source-level checks: they catch a regression that would silently turn off
    ASAR integrity, re-enable an insecure timestamp fallback, put a PFX password back on a command
    line, or drop the Python hash pin. Runtime artifacts are checked separately by
    verify-runtime-hardening.cjs, release-gate.ps1 and audit-installer-pes.ps1.
#>
[CmdletBinding()]
param([string]$Repo = '')

$ErrorActionPreference = 'Stop'
if (-not $Repo) { $Repo = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$Repo = (Resolve-Path -LiteralPath $Repo).Path
$failures = New-Object System.Collections.Generic.List[string]

function Read-Text([string]$Relative) {
    $path = Join-Path $Repo $Relative
    if (-not (Test-Path -LiteralPath $path)) { $failures.Add("missing $Relative"); return '' }
    return Get-Content -LiteralPath $path -Raw
}
function Require-Contains([string]$Text, [string]$Needle, [string]$Label) {
    if (-not $Text.Contains($Needle)) { $failures.Add("$Label is missing: $Needle") }
}
function Require-Absent([string]$Text, [string]$Needle, [string]$Label) {
    if ($Text.Contains($Needle)) { $failures.Add("$Label still contains: $Needle") }
}
function Require-AbsentPattern([string]$Text, [string]$Pattern, [string]$Label) {
    if ([regex]::IsMatch($Text, $Pattern)) { $failures.Add("$Label still matches: $Pattern") }
}
function Require-Count([string]$Text, [string]$Pattern, [int]$Expected, [string]$Label) {
    $count = ([regex]::Matches($Text, $Pattern)).Count
    if ($count -ne $Expected) { $failures.Add("$Label expected $Expected, found $count") }
}

$builder = Read-Text 'app/desktop/electron-builder.yml'
Require-Contains $builder 'afterPack: build/after-pack.cjs' 'electron-builder afterPack'
Require-Contains $builder 'disableAsarIntegrity: false' 'ASAR integrity'
Require-Contains $builder 'signAndEditExecutable: false' 'custom signing flow marker'
Require-Contains $builder 'electron/integrity-manifest.json' 'packed backend manifest'
Require-Contains $builder 'perMachine: false' 'per-user install'
Require-Contains $builder 'electronDist: node_modules/electron/dist' 'pinned Electron distribution'
Require-Contains $builder 'signingHashAlgorithms:' 'builder signing hash list'
Require-Contains $builder '- sha256' 'builder SHA-256 digest'
Require-Contains $builder 'timeStampServer: https://timestamp.digicert.com' 'HTTPS builder timestamp'
Require-Contains $builder 'rfc3161TimeStampServer: https://timestamp.digicert.com' 'HTTPS builder RFC3161 timestamp'
Require-Absent $builder 'http://timestamp' 'builder HTTP TSA fallback'

$packageJson = Read-Text 'app/desktop/package.json'
Require-Contains $packageJson '"electron": "45.4.1"' 'exact Electron version'
$lock = Read-Text 'app/desktop/pnpm-lock.yaml'
Require-Contains $lock 'specifier: 45.4.1' 'exact Electron lockfile specifier'

$afterPack = Read-Text 'app/desktop/build/after-pack.cjs'
Require-Contains $afterPack 'addElectronFuses' 'afterPack fuses'
Require-Contains $afterPack '0: false' 'RunAsNode disabled'
Require-Contains $afterPack '1: true' 'cookie encryption enabled'
Require-Contains $afterPack '2: false' 'NODE_OPTIONS ignored'
Require-Contains $afterPack '3: false' 'Node CLI inspect arguments ignored'
Require-Contains $afterPack '4: true' 'embedded ASAR integrity enabled'
Require-Contains $afterPack '5: true' 'only load from ASAR enabled'
Require-Contains $afterPack 'signIf' 'app signing before NSIS'
Require-Contains $afterPack 'throw new Error' 'fail closed on unsigned certified build'

$main = Read-Text 'app/desktop/electron/main.cjs'
Require-Contains $main 'verifyBackendIntegrity' 'runtime backend integrity call'
Require-Contains $main 'app.quit()' 'fail-closed startup'
Require-Contains $main 'isAllowedNavigationUrl' 'navigation URL helper'
Require-Contains $main 'isWithinRoot' 'openPath root containment helper'
$paths = Read-Text 'app/desktop/electron/paths.cjs'
Require-Contains $paths 'if (!isPackaged)' 'packaged backend override refusal'

$sign = Read-Text 'scripts/sign-release.ps1'
Require-Contains $sign "TimestampUrl = 'https://timestamp.digicert.com'" 'HTTPS RFC3161 TSA'
Require-Absent $sign 'TimestampFallbackUrls' 'insecure timestamp fallback'
Require-AbsentPattern $sign '(?i)(?:^|[\s"''])/p(?:[\s"'']|$)' 'signtool password argument' # /pa is allowed; /p is not
Require-Contains $sign 'tsa-proxy.cjs' 'loopback TLS relay'
Require-Contains $sign 'Import-PfxCertificate' 'PFX import without argv'
Require-Contains $sign 'Stop-TimestampRelay' 'relay cleanup'

$build = Read-Text 'scripts/build-release.ps1'
Require-Contains $build 'CSC_LINK/PFX signing is not accepted' 'PFX refusal in release build'
Require-Contains $build 'WIN_CSC_LINK' 'Windows PFX environment alias refusal'
Require-Contains $build "certificateSha1=" 'thumbprint passed to electron-builder'
Require-Contains $build 'verify-runtime-hardening.cjs' 'hardening verifier in build'
Require-Contains $build 'verify-electron-runtime.ps1' 'Electron hash pin in build'
Require-Contains $build 'Start-BuildTimestampRelay' 'builder TSA relay'
Require-Contains $build 'timeStampServer=$($relay.Url)' 'builder relay override'
Require-Contains $build 'rfc3161TimeStampServer=$($relay.Url)' 'builder RFC3161 relay override'
Require-Absent $build 'http://timestamp' 'build HTTP TSA fallback'
Require-Contains $build 'backend_lock.py' 'Python hash pin in build'

$timestampHelper = Read-Text 'scripts/lib/signature-verification.ps1'
Require-Contains $timestampHelper 'signtool verify /pa /tw' 'RFC3161 token/chain verification helper'
$guard = Read-Text 'scripts/lib/artifact-guard.ps1'
Require-Contains $guard 'Test-Rfc3161Timestamp' 'artifact guard uses verified timestamps'
$verifyInstall = Read-Text 'scripts/verify-install.ps1'
Require-Contains $verifyInstall 'Test-Rfc3161Timestamp' 'installed app/uninstaller timestamp verification'
$verifyPayload = Read-Text 'scripts/verify-installer-payload.ps1'
Require-Contains $verifyPayload 'verify-runtime-hardening.cjs' 'embedded payload hardening verification'

$gate = Read-Text 'scripts/release-gate.ps1'
Require-Contains $gate 'artifact.runtime-hardening' 'runtime hardening gate'
Require-Contains $gate 'artifact.pe-inventory' '68-PE inventory gate'
Require-Contains $gate 'Test-Rfc3161Timestamp' 'release gate verified timestamp'
Require-Contains $gate 'security.tracked-secrets-broad' 'broad tracked-secret scan'
Require-Contains $gate 'security.tracked-secret-files' 'tracked secret-file check'
Require-Contains $gate 'release.bypass' 'release-stage bypass refusal'

$verifyInstall = Read-Text 'scripts/verify-install.ps1'
Require-Contains $verifyInstall 'Get-InstallAclProblems' 'install-directory ACL assertion'
Require-AbsentPattern $verifyInstall 'icacls\b[^\r\n]*\s/deny\b' 'install-directory deny ACE'

$signingAudit = Read-Text 'scripts/audit-signing-targets.ps1'
Require-Contains $signingAudit 'Test-Rfc3161Timestamp' 'signing audit verified timestamp'

$audit = Read-Text 'scripts/audit-installer-pes.ps1'
Require-Contains $audit 'expected 68 PE files' '68-file reconciliation'
Require-Contains $audit 'allowed-unsigned-vendor' 'third-party unsigned policy'

$electronHashesPath = Join-Path $Repo 'app/desktop/electron-runtime.hashes.json'
if (-not (Test-Path -LiteralPath $electronHashesPath)) {
    $failures.Add('missing app/desktop/electron-runtime.hashes.json')
} else {
    $electronHashes = Get-Content -LiteralPath $electronHashesPath -Raw | ConvertFrom-Json
    if ($electronHashes.schema -ne 'creatoros.electron-runtime.v1') { $failures.Add('Electron hash manifest schema is not v1') }
    $requiredElectronFiles = @(
        'electron.exe',
        'resources/default_app.asar',
        'dxcompiler.dll',
        'electron_wer.dll',
        'ffmpeg.dll',
        'vk_swiftshader.dll',
        'vulkan-1.dll'
    )
    foreach ($reqFile in $requiredElectronFiles) {
        if (-not ($electronHashes.files.PSObject.Properties.Name -contains $reqFile)) {
            $failures.Add("Electron hash manifest omits required pinned file: $reqFile")
        }
    }
    foreach ($property in $electronHashes.files.PSObject.Properties) {
        if ([string]$property.Value.sha256 -notmatch '^[0-9a-f]{64}$') { $failures.Add("Electron hash manifest has no valid hash for $($property.Name)") }
        if ([long]$property.Value.size -le 0) { $failures.Add("Electron hash manifest has no valid size for $($property.Name)") }
    }
}

$hashesPath = Join-Path $Repo 'app/backend/requirements-runtime.hashes.json'
if (-not (Test-Path -LiteralPath $hashesPath)) {
    $failures.Add('missing app/backend/requirements-runtime.hashes.json')
} else {
    $hashes = Get-Content -LiteralPath $hashesPath -Raw | ConvertFrom-Json
    if ($hashes.schema -ne 'creatoros.python-runtime-hashes.v2') { $failures.Add('runtime hash manifest schema is not v2') }
    $count = @($hashes.distributions.PSObject.Properties).Count
    if ($count -ne 32) { $failures.Add("runtime hash manifest expected 32 distributions, found $count") }
    foreach ($property in $hashes.distributions.PSObject.Properties) {
        if ([string]$property.Value.content_sha256 -notmatch '^[0-9a-f]{64}$') {
            $failures.Add("runtime hash manifest has no valid content hash for $($property.Name)")
        }
    }
}

$ci = Read-Text '.github/workflows/ci.yml'
Require-Contains $ci 'verify-release-policy.ps1' 'CI policy job'
Require-Contains $ci 'attest-build-provenance' 'CI build provenance attestation'
Require-Contains $ci 'attest-sbom' 'CI SBOM attestation'
Require-Contains $ci 'attestations: write' 'CI attestation permission'
Require-Contains $ci 'ffmpeg-9.1-essentials_build.zip' 'pinned CI FFmpeg archive'
Require-Contains $ci 'B9BBBB3ACECE000CBEEC994F856649354E52C773807841E78908374B24D658FD' 'CI FFmpeg archive SHA-256'
Require-Absent $ci 'choco install ffmpeg' 'unpinned Chocolatey FFmpeg'
$usesMatches = [regex]::Matches($ci, '(?m)^\s*-?\s*uses:\s*([^\s#]+)')
if ($usesMatches.Count -eq 0) {
    $failures.Add('CI workflow has no uses: action references')
} else {
    foreach ($m in $usesMatches) {
        $actionRef = $m.Groups[1].Value
        if ($actionRef -notmatch '^[^@]+@[0-9a-f]{40}$') {
            $failures.Add("CI action is not pinned to a 40-char commit SHA: $actionRef")
        }
    }
}

if ($failures.Count -gt 0) {
    Write-Host "RELEASE POLICY: FAIL ($($failures.Count) problem(s))" -ForegroundColor Red
    foreach ($failure in $failures) { Write-Host "  - $failure" -ForegroundColor Red }
    exit 1
}
Write-Host 'RELEASE POLICY: PASS' -ForegroundColor Green
