<#
.SYNOPSIS
    Reconciles every PE file that ships in a CreatorOS installer against the signing policy.

.DESCRIPTION
    The Authenticode signature on the outer installer does not cover the bytes inside the NSIS
    container. This script extracts the installer, the embedded application archive and the generated
    uninstaller, then inventories every PE image (MZ/PE header), including the outer installer, the
    embedded CreatorOS.exe, Uninstall CreatorOS.exe, NSIS plugin DLLs and every DLL/EXE/PYD in the
    application payload.

    It records SHA-256, signer subject, timestamp state and a policy class. Third-party vendor
    signatures are never replaced. Only the first-party installer, application and uninstaller may
    carry the CreatorOS publisher identity. Unsigned third-party binaries are allowed only when they
    are explicitly named below; an unexpected unsigned file fails the audit.

.PARAMETER Installer
    Path to CreatorOS-Setup-<version>.exe.

.PARAMETER ExpectedApp
    Optional win-unpacked CreatorOS.exe used to cross-check the embedded app hash.

.PARAMETER ExpectedPublisher
    Exact subject required on first-party files. Defaults to the outer installer signer subject.

.PARAMETER OutputJson
    Optional machine-readable inventory path; a sibling .md summary is written too.

.PARAMETER RequireReleaseReady
    Demand valid, timestamped CreatorOS signatures on all first-party files and exactly 68 PEs.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Installer,
    [string]$ExpectedApp = '',
    [string]$ExpectedPublisher = '',
    [string]$OutputJson = '',
    [switch]$RequireReleaseReady
)

$ErrorActionPreference = 'Stop'
$installerPath = (Resolve-Path -LiteralPath $Installer).Path
if (-not (Test-Path -LiteralPath $installerPath -PathType Leaf)) { throw "installer not found: $installerPath" }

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
    $kits = 'C:\Program Files (x86)\Windows Kits\10\bin'
    if (Test-Path -LiteralPath $kits) {
        $found = Get-ChildItem -LiteralPath $kits -Recurse -Filter 'signtool.exe' -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match '\\x64\\signtool\.exe$' } |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    return $null
}

function Test-PeFile {
    param([string]$Path)
    try {
        $stream = [System.IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
        try {
            $reader = New-Object System.IO.BinaryReader($stream)
            if ($reader.ReadUInt16() -ne 0x5A4D) { return $false }
            $stream.Position = 0x3C
            $offset = $reader.ReadInt32()
            if ($offset -lt 0 -or ($offset + 4) -ge $stream.Length) { return $false }
            $stream.Position = $offset
            return ($reader.ReadUInt32() -eq 0x4550)
        } finally { $stream.Dispose() }
    } catch { return $false }
}

$sevenZip = Find-SevenZip
if (-not $sevenZip) { throw '7-Zip (7z.exe) is required to inspect the installer payload' }
$signTool = Find-SignTool
if (-not $signTool) { throw 'signtool.exe is required to verify timestamps' }

$installerSignature = Get-AuthenticodeSignature -LiteralPath $installerPath
if (-not $ExpectedPublisher -and $installerSignature.SignerCertificate) {
    $ExpectedPublisher = [string]$installerSignature.SignerCertificate.Subject
    Write-Host "publisher: derived from outer installer: $ExpectedPublisher"
}

# Unsigned vendor/NSIS outputs. They must keep their provenance; signing them with CreatorOS would be
# a false identity claim. Any other unsigned file fails the audit.
$allowedUnsignedVendor = @(
    '$PLUGINSDIR/nsDialogs.dll',
    '$PLUGINSDIR/nsExec.dll',
    '$PLUGINSDIR/nsis7z.dll',
    '$PLUGINSDIR/StdUtils.dll',
    '$PLUGINSDIR/System.dll',
    '$PLUGINSDIR/UAC.dll',
    '$PLUGINSDIR/WinShell.dll',
    'app/dxcompiler.dll',
    'app/electron_wer.dll',
    'app/ffmpeg.dll',
    'app/vk_swiftshader.dll',
    'app/vulkan-1.dll',
    'app/resources/elevate.exe',
    'app/resources/backend/Lib/site-packages/httptools/parser/parser.cp312-win_amd64.pyd',
    'app/resources/backend/Lib/site-packages/httptools/parser/url_parser.cp312-win_amd64.pyd',
    'app/resources/backend/Lib/site-packages/markupsafe/_speedups.cp312-win_amd64.pyd',
    'app/resources/backend/Lib/site-packages/psutil/_psutil_windows.pyd',
    'app/resources/backend/Lib/site-packages/pydantic_core/_pydantic_core.cp312-win_amd64.pyd',
    'app/resources/backend/Lib/site-packages/watchfiles/_rust_notify.pyd',
    'app/resources/backend/Lib/site-packages/websockets/speedups.cp312-win_amd64.pyd',
    'app/resources/backend/Lib/site-packages/yaml/_yaml.cp312-win_amd64.pyd'
)

$firstPartyPaths = @('installer', '$R0/Uninstall CreatorOS.exe', 'app/CreatorOS.exe')

$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("creatoros-pe-inventory-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    Write-Host "installer: $installerPath"
    & $sevenZip x $installerPath "-o$temp" -y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw '7-Zip could not extract the installer' }

    $appArchive = @(Get-ChildItem -LiteralPath $temp -Recurse -File -Filter 'app-64.7z' -ErrorAction SilentlyContinue)
    if ($appArchive.Count -ne 1) { throw "expected exactly one app-64.7z, found $($appArchive.Count)" }
    $appDir = Join-Path $temp 'app'
    New-Item -ItemType Directory -Path $appDir | Out-Null
    & $sevenZip x $appArchive[0].FullName "-o$appDir" -y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw '7-Zip could not extract app-64.7z' }

    if ($ExpectedApp) {
        $expectedAppPath = (Resolve-Path -LiteralPath $ExpectedApp).Path
        $expectedHash = (Get-FileHash -LiteralPath $expectedAppPath -Algorithm SHA256).Hash.ToLower()
        $embeddedApp = Join-Path $appDir 'CreatorOS.exe'
        $embeddedHash = (Get-FileHash -LiteralPath $embeddedApp -Algorithm SHA256).Hash.ToLower()
        if ($embeddedHash -ne $expectedHash) { throw "embedded app hash $embeddedHash does not match $expectedHash" }
        Write-Host "  embedded app hash matches $expectedAppPath"
    }

    $entries = @()
    $entries += [pscustomobject]@{ Path = 'installer'; FullPath = $installerPath; Scope = 'outer-installer' }
    foreach ($file in @(Get-ChildItem -LiteralPath $temp -Recurse -File -ErrorAction SilentlyContinue)) {
        if (-not (Test-PeFile -Path $file.FullName)) { continue }
        $relative = $file.FullName.Substring($temp.Length + 1).Replace('\', '/')
        $scope = if ($relative -like '$PLUGINSDIR/*') { 'nsis-plugin' } elseif ($relative -like '$R0/*') { 'uninstaller' } else { 'application' }
        $entries += [pscustomobject]@{ Path = $relative; FullPath = $file.FullName; Scope = $scope }
    }
    $entries = @($entries | Sort-Object Path -Unique)

    $inventory = foreach ($entry in $entries) {
        $hash = (Get-FileHash -LiteralPath $entry.FullPath -Algorithm SHA256).Hash.ToLower()
        $signature = Get-AuthenticodeSignature -LiteralPath $entry.FullPath
        $subject = if ($signature.SignerCertificate) { [string]$signature.SignerCertificate.Subject } else { '' }
        $timestampSubject = if ($signature.TimeStamperCertificate) { [string]$signature.TimeStamperCertificate.Subject } else { '' }
        $timestampVerified = $false
        if ($signature.TimeStamperCertificate) {
            # An untrusted/self-signed chain must produce a policy failure, not terminate the audit
            # before the report is written. Native stderr is non-terminating here.
            $previousErrorAction = $ErrorActionPreference
            try {
                $ErrorActionPreference = 'Continue'
                & $signTool verify /pa /tw /q $entry.FullPath 2>&1 | Out-Null
                $timestampVerified = ($LASTEXITCODE -eq 0)
            } finally {
                $ErrorActionPreference = $previousErrorAction
            }
        }
        $isFirstParty = $firstPartyPaths -contains $entry.Path
        $policy = ''
        $problems = @()
        if ($isFirstParty) {
            if ($signature.Status -eq 'Valid' -and $subject -ceq $ExpectedPublisher -and $timestampVerified) {
                $policy = 'first-party-signed'
            } else {
                $policy = 'first-party-unsigned'
                if ($RequireReleaseReady) {
                    if ($signature.Status -ne 'Valid') { $problems += "status=$($signature.Status)" }
                    if ($subject -cne $ExpectedPublisher) { $problems += "subject '$subject' is not '$ExpectedPublisher'" }
                    if (-not $timestampVerified) {
                        $problems += if ($timestampSubject) { 'timestamp token/chain not verified' } else { 'timestamp missing' }
                    }
                }
            }
        } elseif ($signature.Status -eq 'Valid') {
            if ($subject -like '*CreatorOS*') {
                $policy = 'unexpected-creatoros-signature'
                $problems += 'a third-party binary carries the CreatorOS identity'
            } elseif ($RequireReleaseReady -and -not $timestampVerified) {
                $policy = 'vendor-signed-untimestamped'
                $problems += 'vendor signature has no verified RFC 3161 timestamp'
            } else {
                $policy = 'vendor-signed'
            }
        } elseif ($allowedUnsignedVendor -contains $entry.Path) {
            $policy = 'allowed-unsigned-vendor'
        } else {
            $policy = 'unexpected-unsigned'
            $problems += 'unsigned and not in the vendor allowlist'
        }
        [pscustomobject]@{
            path = $entry.Path
            scope = $entry.Scope
            size = (Get-Item -LiteralPath $entry.FullPath).Length
            sha256 = $hash
            signature_status = [string]$signature.Status
            signer_subject = $subject
            timestamp_subject = $timestampSubject
            timestamp_verified = $timestampVerified
            policy = $policy
            problems = @($problems)
        }
    }
    $inventory = @($inventory | Sort-Object path)

    $failures = @($inventory | Where-Object { $_.problems.Count -gt 0 })
    if ($inventory.Count -ne 68) {
        $failures += [pscustomobject]@{ path = '<inventory>'; problems = @("expected 68 PE files, found $($inventory.Count)") }
    }
    if ($RequireReleaseReady -and -not $ExpectedPublisher) {
        $failures += [pscustomobject]@{ path = '<publisher>'; problems = @('no publisher subject available for first-party files') }
    }

    $summary = [ordered]@{
        schema = 'creatoros.a08.pe-inventory.v1'
        generated_utc = (Get-Date).ToUniversalTime().ToString('o')
        installer = (Split-Path -Leaf $installerPath)
        installer_sha256 = (Get-FileHash -LiteralPath $installerPath -Algorithm SHA256).Hash.ToLower()
        expected_publisher = $ExpectedPublisher
        release_ready = [bool]$RequireReleaseReady
        pe_count = $inventory.Count
        signed_count = @($inventory | Where-Object { $_.signature_status -eq 'Valid' }).Count
        unsigned_count = @($inventory | Where-Object { $_.signature_status -ne 'Valid' }).Count
        first_party_count = @($inventory | Where-Object { $firstPartyPaths -contains $_.path }).Count
        vendor_unsigned_count = @($inventory | Where-Object { $_.policy -eq 'allowed-unsigned-vendor' }).Count
        failures = @($failures | ForEach-Object { [ordered]@{ path = $_.path; problems = @($_.problems) } })
        files = $inventory
    }

    $json = $summary | ConvertTo-Json -Depth 8
    if ($OutputJson) {
        $directory = Split-Path -Parent $OutputJson
        if ($directory -and -not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
        Set-Content -LiteralPath $OutputJson -Value $json -Encoding utf8
        $mdPath = [System.IO.Path]::ChangeExtension($OutputJson, '.md')
        $lines = @(
            '# A08 complete installer-inclusive PE inventory',
            '',
            "Generated: $($summary.generated_utc)",
            "Installer: $($summary.installer)",
            "Installer SHA-256: $($summary.installer_sha256)",
            "Expected publisher: $($summary.expected_publisher)",
            '',
            "PE files: $($summary.pe_count) (signed Valid: $($summary.signed_count), unsigned: $($summary.unsigned_count), first-party: $($summary.first_party_count), allowed unsigned vendor: $($summary.vendor_unsigned_count))",
            '',
            '| # | Path | Scope | Signature | Policy | Signer |',
            '|---|------|-------|-----------|--------|--------|'
        )
        $index = 0
        foreach ($file in $inventory) {
            $index++
            $signer = $file.signer_subject.Replace('|', '/')
            $pathText = $file.path.Replace('|', '/')
            $lines += "| $index | $pathText | $($file.scope) | $($file.signature_status) | $($file.policy) | $signer |"
        }
        if ($failures.Count -gt 0) {
            $lines += ''
            $lines += '## Policy failures'
            $lines += ''
            foreach ($failure in $failures) { $lines += "- $($failure.path): $($failure.problems -join '; ')" }
        }
        Set-Content -LiteralPath $mdPath -Value $lines -Encoding utf8
        Write-Host "wrote $OutputJson and $mdPath"
    }

    Write-Host ("PE inventory: {0} files; {1} signed; {2} unsigned; {3} first-party; {4} allowed unsigned vendor" -f $summary.pe_count, $summary.signed_count, $summary.unsigned_count, $summary.first_party_count, $summary.vendor_unsigned_count)
    if ($failures.Count -gt 0) {
        foreach ($failure in $failures) { Write-Host "  FAIL $($failure.path): $($failure.problems -join '; ')" -ForegroundColor Red }
        throw "PE inventory policy failed ($($failures.Count) file(s))"
    }
    Write-Host 'PE INVENTORY: PASS' -ForegroundColor Green
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
