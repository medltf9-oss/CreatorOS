<#
.SYNOPSIS
    Builds the complete CreatorOS release: icons, backend bundle, renderer, installer.

.DESCRIPTION
    One command, in dependency order, with a verification gate after every stage so a broken release
    fails here rather than on the user's machine:

      1. icons            re-render assets/brand/*.svg -> PNG set + build/icon.ico   (optional, -SkipIcons)
      2. backend bundle   signed interpreter + pure-Python payload -> installer_builds\backend
      3. renderer         vite build (typecheck first)
      4. installer        electron-builder -> releases\<version>\CreatorOS-Setup-<version>.exe
                           the afterPack hook signs CreatorOS.exe and the NSIS target signs the embedded
                           uninstaller before either is compressed into the installer
      5. signing          when -CertificateThumbprint is supplied: sign-release.ps1 re-signs the
                           installer and verifies the artefacts; -RequireSignature makes an unsigned build fail
      6. manifest         SHA-256 + size of every artefact into releases\<version>\SHA256SUMS.txt

    It does not install. Installing is `installer_builds\verify-install.ps1` (or double-clicking the
    setup exe); keeping the two apart means a failed packaging run never leaves a half-installed app
    on the machine.

.PARAMETER Version
    Overrides the version read from app\desktop\package.json. Must match the backend (see
    app\backend\pyproject.toml) or the build stops.

.PARAMETER SkipIcons
    Reuse the committed icon set instead of re-rendering it (~2 minutes).

.PARAMETER SkipBackend
    Reuse an existing installer_builds\backend (useful when only the renderer changed).

.PARAMETER CertificateThumbprint
    SHA-1 thumbprint of a CA-issued code-signing certificate in the Windows certificate store. The
    private key stays in the token/HSM and no password is passed on a command line.

.PARAMETER RequireSignature
    Fail before building if -CertificateThumbprint is not supplied. Use this for a release build; an
    unsigned build is only for local testing.
#>
[CmdletBinding()]
param(
    [string]$Version = '',
    [switch]$SkipIcons,
    [switch]$SkipBackend,
    [string]$CertificateThumbprint = '',
    [switch]$RequireSignature
)

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = (Resolve-Path (Join-Path $scriptDir '..')).Path
$desktop = Join-Path $repo 'app\desktop'
$backend = Join-Path $repo 'app\backend'

function Write-Step($message) { Write-Host "==> $message" -ForegroundColor Cyan }
function Assert-Exists($path, $what) {
    if (-not (Test-Path $path)) { throw "$what missing: $path" }
}

function Start-BuildTimestampRelay {
    param([string]$TimestampUrl)
    if ($TimestampUrl -notmatch '^https://') { throw "refusing a non-TLS timestamp URL: $TimestampUrl" }
    $node = (Get-Command node -ErrorAction Stop).Source
    $port = Get-Random -Minimum 49152 -Maximum 60000
    $out = Join-Path $env:TEMP ("creatoros-build-tsa-" + [Guid]::NewGuid().ToString('N') + '.out')
    $err = Join-Path $env:TEMP ("creatoros-build-tsa-" + [Guid]::NewGuid().ToString('N') + '.err')
    $process = Start-Process -FilePath $node -ArgumentList @((Join-Path $repo 'scripts\tsa-proxy.cjs'), '--port', $port, '--target', $TimestampUrl) -PassThru -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err
    $url = $null
    $deadline = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $deadline) {
        if (Test-Path -LiteralPath $out) {
            $line = Get-Content -LiteralPath $out -Raw -ErrorAction SilentlyContinue
            if ($line -match 'READY (http://127\.0\.0\.1:\d+/)') { $url = $Matches[1]; break }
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
function Stop-BuildTimestampRelay {
    param($Relay)
    if (-not $Relay) { return }
    if (-not $Relay.Process.HasExited) { Stop-Process -Id $Relay.Process.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $Relay.StdOut, $Relay.StdErr -Force -ErrorAction SilentlyContinue
}

# --- versions ------------------------------------------------------------------------------
$desktopVersion = (Get-Content (Join-Path $desktop 'package.json') -Raw | ConvertFrom-Json).version
$backendVersion = ((Select-String -Path (Join-Path $backend 'pyproject.toml') -Pattern '^version\s*=\s*"([^"]+)"').Matches[0].Groups[1].Value)
$settingsVersion = ((Select-String -Path (Join-Path $backend 'src\creatoros\core\settings.py') -Pattern 'version: str = "([^"]+)"').Matches[0].Groups[1].Value)
if ($Version) {
    if ($Version -ne $desktopVersion) { throw "-Version $Version does not match app\desktop\package.json ($desktopVersion)" }
}
Write-Step "release $desktopVersion"
if ($RequireSignature -and -not $CertificateThumbprint) {
    throw '-RequireSignature was set, but no -CertificateThumbprint is available; refusing to build an unsigned release'
}
# A PFX file forces electron-builder to pass a password on a child-process command line. Production
# signing uses the certificate store/token interface only; import the PFX into CurrentUser\My once.
$pfxEnvironment = @('CSC_LINK', 'WIN_CSC_LINK', 'CSC_KEY_PASSWORD', 'WIN_CSC_KEY_PASSWORD') | Where-Object { $_ -and (Test-Path Env:$_ ) }
if ($pfxEnvironment.Count -gt 0) {
    throw "CSC_LINK/PFX signing is not accepted for a release build (found $($pfxEnvironment -join ', ')): install the certificate in the Windows store and pass -CertificateThumbprint (the password stays out of process arguments)"
}
if ($backendVersion -ne $desktopVersion -or $settingsVersion -ne $desktopVersion) {
    throw "version mismatch: desktop=$desktopVersion backend/pyproject=$backendVersion backend/settings=$settingsVersion"
}

# The electron npm package is an exact-pinned downloader; since Electron 45 it has no postinstall
# script, so a clean pnpm install leaves node_modules/electron/dist absent. Materialise the pinned
# runtime explicitly, then verify its bytes against the committed manifest. The download is not
# trusted by itself: the hash gate below is what makes the bytes acceptable.
$electronDir = Join-Path $desktop 'node_modules\electron'
$electronExe = Join-Path $electronDir 'dist\electron.exe'
if (-not (Test-Path -LiteralPath $electronExe)) {
    $electronInstall = Join-Path $electronDir 'install.js'
    if (-not (Test-Path -LiteralPath $electronInstall)) {
        throw 'the Electron npm package is missing; run pnpm install --frozen-lockfile in app\desktop first'
    }
    Write-Step 'electron: materializing the pinned 45.4.1 runtime'
    Push-Location $desktop
    try {
        & node $electronInstall
        if ($LASTEXITCODE -ne 0) { throw 'the Electron runtime download/install failed' }
    } finally { Pop-Location }
}

# The Electron runtime is a large, unsigned native dependency. Refuse to package it unless the
# exact npm distribution matches the committed hash manifest and electron-builder uses that copy.
Write-Step 'verify: pinned Electron runtime'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $scriptDir 'verify-electron-runtime.ps1')
if ($LASTEXITCODE -ne 0) { throw 'the installed Electron runtime does not match the pinned hash manifest' }

# --- 1. icons -------------------------------------------------------------------------------
if ($SkipIcons) {
    Write-Step 'icons: reusing the committed set'
    Assert-Exists (Join-Path $desktop 'build\icon.ico') 'icon'
} else {
    Write-Step 'icons: rendering from assets/brand'
    Push-Location $desktop
    try {
        & node 'scripts/electron-run.cjs' 'scripts/make-icons.cjs'
        if ($LASTEXITCODE -ne 0) { throw 'icon rendering failed' }
    } finally { Pop-Location }
}
Assert-Exists (Join-Path $desktop 'build\installerIcon.ico') 'installer icon'

# --- 2. backend bundle ----------------------------------------------------------------------
if ($SkipBackend) {
    Write-Step 'backend: reusing installer_builds\backend (verified, not trusted blindly)'
    $reusedBackend = Join-Path $repo 'installer_builds\backend'
    Assert-Exists (Join-Path $reusedBackend 'python.exe') 'backend bundle'
    & (Join-Path $backend '.venv\Scripts\python.exe') -B (Join-Path $scriptDir 'runtime-inventory.py') `
        --payload $reusedBackend --no-sbom
    if ($LASTEXITCODE -ne 0) { throw 'the reused backend failed the runtime/provenance inventory' }
    & (Join-Path $backend '.venv\Scripts\python.exe') -B (Join-Path $scriptDir 'payload_metadata.py') `
        --check --payload $reusedBackend --project $backend
    if ($LASTEXITCODE -ne 0) { throw 'the reused backend first-party metadata does not match this commit' }
    & (Join-Path $backend '.venv\Scripts\python.exe') -B (Join-Path $scriptDir 'backend_lock.py') `
        --verify-payload $reusedBackend
    if ($LASTEXITCODE -ne 0) { throw 'the reused backend failed the committed Python hash pin' }
} else {
    Write-Step 'backend: assembling the interpreter bundle and verifying it'
    & (Join-Path $scriptDir 'build-backend.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'backend bundle build failed' }
}

# --- 3. renderer ----------------------------------------------------------------------------
Write-Step 'renderer: typecheck'
Push-Location $desktop
try {
    & (Join-Path $desktop 'node_modules\.bin\tsc.cmd') --noEmit
    if ($LASTEXITCODE -ne 0) { throw 'typecheck failed' }

    Write-Step 'renderer: unit tests'
    # Match the package's test script. A bare directory argument is not discovered consistently
    # across Node versions; the explicit glob is the supported form used by pnpm test.
    & node --test 'tests/*.test.*'
    if ($LASTEXITCODE -ne 0) { throw 'frontend tests failed' }

    Write-Step 'renderer: vite build'
    & (Join-Path $desktop 'node_modules\.bin\vite.cmd') build
    if ($LASTEXITCODE -ne 0) { throw 'vite build failed' }

    # --- 4. installer -----------------------------------------------------------------------
    Write-Step 'integrity: hashing the exact backend payload'
    $integrityManifest = Join-Path $desktop 'electron\integrity-manifest.json'
    $backendPayload = Join-Path $repo 'installer_builds\backend'
    & (Join-Path $backend '.venv\Scripts\python.exe') -B (Join-Path $scriptDir 'generate_backend_integrity.py') `
        --payload $backendPayload --output $integrityManifest
    if ($LASTEXITCODE -ne 0) { throw 'backend integrity manifest generation failed' }
    & (Join-Path $backend '.venv\Scripts\python.exe') -B (Join-Path $scriptDir 'generate_backend_integrity.py') `
        --payload $backendPayload --output $integrityManifest --check
    if ($LASTEXITCODE -ne 0) { throw 'backend integrity manifest does not match the built payload' }

    Write-Step 'installer: electron-builder'
    # The afterPack hook signs CreatorOS.exe before NSIS compresses it, and electron-builder signs the
    # generated uninstaller while packing. sign-release.ps1 runs only after this step, so it cannot
    # repair an unsigned app or uninstaller already embedded in the installer. The certificate
    # thumbprint selects a store/token key; no PFX path or password reaches a child process.
    $builderArguments = @('--config', 'electron-builder.yml', '--win', '--x64')
    $relay = $null
    try {
        if ($CertificateThumbprint) {
            $builderArguments += "--config.win.signtoolOptions.certificateSha1=$CertificateThumbprint"
            # electron-builder signs the app, uninstaller and outer installer itself. Point all of
            # its signtool calls at the loopback HTTPS relay; never let it use its HTTP default.
            $relay = Start-BuildTimestampRelay -TimestampUrl 'https://timestamp.digicert.com'
            $builderArguments += "--config.win.signtoolOptions.timeStampServer=$($relay.Url)"
            $builderArguments += "--config.win.signtoolOptions.rfc3161TimeStampServer=$($relay.Url)"
        }
        & (Join-Path $desktop 'node_modules\.bin\electron-builder.cmd') @builderArguments
        if ($LASTEXITCODE -ne 0) { throw 'electron-builder failed' }
    } finally {
        Stop-BuildTimestampRelay $relay
    }
} finally { Pop-Location }

$releaseDir = Join-Path $repo "releases\$desktopVersion"
$setup = Join-Path $releaseDir "CreatorOS-Setup-$desktopVersion.exe"
Assert-Exists $setup 'installer'
Assert-Exists (Join-Path $releaseDir 'win-unpacked\CreatorOS.exe') 'packaged app'
Assert-Exists (Join-Path $releaseDir 'win-unpacked\resources\backend\python.exe') 'bundled backend'
Assert-Exists (Join-Path $releaseDir 'win-unpacked\resources\icon.ico') 'brand icon resource'

Write-Step 'verify: Electron fuses and ASAR integrity resource'
& node (Join-Path $scriptDir 'verify-runtime-hardening.cjs') --app (Join-Path $releaseDir 'win-unpacked')
if ($LASTEXITCODE -ne 0) { throw 'the packaged app is missing the required Electron fuses or ASAR integrity resource' }

# Hash-pin the bytes that were actually copied into resources/backend, not only the build tree.
Write-Step 'verify: packaged Python payload hashes'
& (Join-Path $backend '.venv\Scripts\python.exe') -B (Join-Path $scriptDir 'backend_lock.py') `
    --verify-payload (Join-Path $releaseDir 'win-unpacked\resources\backend')
if ($LASTEXITCODE -ne 0) { throw 'the packaged Python payload failed the committed hash pin' }

# --- 5. signing (optional) --------------------------------------------------------------------
# No certificate means no signature, and the manifest says so instead of implying one. With a
# certificate, the signature is applied here - before the digests are taken - so SHA256SUMS.txt
# describes the bytes that actually ship.
$signatureLine = "# installer is unsigned (no code-signing certificate); see docs/CODE_SIGNING.md"
if ($CertificateThumbprint) {
    Write-Step 'signing: sign-release.ps1'
    $signArguments = @('-Sign', '-Version', $desktopVersion)
    if ($CertificateThumbprint) { $signArguments += @('-Thumbprint', $CertificateThumbprint) }
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'scripts\sign-release.ps1') @signArguments
    if ($LASTEXITCODE -ne 0) { throw 'signing failed' }
    $signatureLine = "# signed and timestamped; verified with signtool and Get-AuthenticodeSignature"

    # The installer signature is not evidence for the bytes it contains. Extract app-64.7z and the
    # generated uninstaller from the finished installer and verify those exact files too.
    Write-Step 'verify: embedded app and uninstaller'
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'scripts\verify-installer-payload.ps1') `
        -Installer $setup -RequireSignature
    if ($LASTEXITCODE -ne 0) { throw 'the installer payload is unsigned or does not match the signed app' }
} else {
    Write-Warning 'no certificate supplied: the installer will be unsigned (docs\CODE_SIGNING.md)'
}

# The outer signature does not cover the NSIS container. Reconcile every PE inside it, and require a
# timestamped CreatorOS signature on all three first-party images when a certificate was used.
Write-Step 'verify: complete installer-inclusive PE inventory'
$peAudit = Join-Path $releaseDir "A08-68-pe-inventory-$desktopVersion.json"
$peArguments = @('-Installer', $setup, '-ExpectedApp', (Join-Path $releaseDir 'win-unpacked\CreatorOS.exe'), '-OutputJson', $peAudit)
if ($CertificateThumbprint) { $peArguments += '-RequireReleaseReady' }
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'scripts\audit-installer-pes.ps1') @peArguments
if ($LASTEXITCODE -ne 0) { throw 'the installer-inclusive PE inventory failed the signing policy' }

# --- 6. manifest ----------------------------------------------------------------------------
Write-Step 'manifest: sizes and digests'
$lines = @()
foreach ($file in (Get-ChildItem $releaseDir -File | Where-Object { $_.Extension -in '.exe', '.blockmap' })) {
    $hash = (Get-FileHash $file.FullName -Algorithm SHA256).Hash.ToLower()
    $mb = [math]::Round($file.Length / 1MB, 1)
    $lines += "$hash  $($file.Name)  ($mb MB)"
    Write-Host "    $($file.Name)  $mb MB  $($hash.Substring(0,16))..."
}
$lines += ''
$lines += "# built $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz') on $env:COMPUTERNAME"
$lines += $signatureLine
$lines += "# Smart App Control state on the build machine: $(try { (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -Name VerifiedAndReputablePolicyState -ErrorAction Stop).VerifiedAndReputablePolicyState } catch { 'unknown' }) (0=off, 1=on, 2=evaluation)"
Set-Content -Path (Join-Path $releaseDir 'SHA256SUMS.txt') -Value $lines -Encoding ascii

# --- 7. distribution SBOM --------------------------------------------------------------------
# Generated after the digests so the document binds the installer hash that is actually shipping.
# Without --artifact the SBOM is provenance for a build, not for the released bytes.
Write-Step 'sbom: CycloneDX bound to the installer'
$sbomPython = Join-Path $repo 'app\backend\.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $sbomPython)) {
    throw "the backend virtualenv is required to generate the SBOM: $sbomPython"
}
$prerequisites = Join-Path $repo 'app\backend\src\creatoros\resources\prerequisites.v1.json'
$sbomPythonScript = Join-Path $repo 'scripts\generate_sbom.py'
$sourceSbomPath = Join-Path $releaseDir 'sbom-source.cdx.json'
$prereqSbomPath = Join-Path $releaseDir 'sbom-prerequisites.cdx.json'
$payloadDir = Join-Path $releaseDir 'win-unpacked\resources\backend'
Assert-Exists $payloadDir 'packaged backend payload'
$bundlePython = Join-Path $payloadDir 'python.exe'
$metadataScript = Join-Path $repo 'scripts\payload_metadata.py'
$sbomPath = Join-Path $releaseDir 'sbom.cdx.json'
# A source SBOM names a commit. Any modified or untracked non-ignored file would make that claim
# false, including files matched by packaging globs. Build outputs must be ignored by git.
$dirty = (& git -C $repo status --porcelain --untracked-files=all)
if ($dirty) { throw "release build from a dirty tree (tracked or untracked); commit, remove or ignore first:`n$dirty" }
$cleanTree = [string]::IsNullOrWhiteSpace([string]$dirty)
$sourceTimestamp = (& git -C $repo log -1 --format=%cI).Trim()
$sourceCommit = (& git -C $repo rev-parse HEAD).Trim()
if (-not $sourceTimestamp) { throw 'cannot read the source commit timestamp for a reproducible source SBOM' }
if ($sourceCommit -notmatch '^[0-9a-f]{40}$') { throw 'cannot read the exact source commit for the SBOM' }
& $sbomPython $sbomPythonScript --output $sourceSbomPath --repo-root $repo --version $desktopVersion --profile source --timestamp $sourceTimestamp --source-commit $sourceCommit --check
if ($LASTEXITCODE -ne 0) { throw 'source SBOM generation failed' }
& $sbomPython $sbomPythonScript --output $prereqSbomPath --repo-root $repo --version $desktopVersion --profile prerequisites --prerequisites $prerequisites --timestamp $sourceTimestamp --source-commit $sourceCommit --check
if ($LASTEXITCODE -ne 0) { throw 'prerequisite SBOM generation failed' }
& $sbomPython $sbomPythonScript --output $sbomPath --repo-root $repo --version $desktopVersion --profile artifact --prerequisites $prerequisites --artifact $setup --payload $payloadDir --source-commit $sourceCommit --check
if ($LASTEXITCODE -ne 0) { throw 'artifact SBOM generation failed' }

# --- 8. packaged runtime guard ----------------------------------------------------------------
# Independent of the generator: walk every payload file, verify RECORD hashes and sizes, reject
# development-only or unowned files, and compare the shipped distributions with the artifact SBOM.
Write-Step 'runtime: packaged payload inventory'
$inventoryScript = Join-Path $repo 'scripts\runtime-inventory.py'
$inventoryJson = Join-Path $releaseDir 'runtime-inventory.json'
$inventoryMarkdown = Join-Path $releaseDir 'runtime-inventory.md'
& $sbomPython $inventoryScript --payload $payloadDir --repo-root $repo --pyproject (Join-Path $repo 'app\backend\pyproject.toml') --sbom $sbomPath --json-out $inventoryJson --markdown-out $inventoryMarkdown
if ($LASTEXITCODE -ne 0) { throw "packaged runtime inventory failed; see $inventoryMarkdown" }
$inventory = Get-Content -LiteralPath $inventoryJson -Raw | ConvertFrom-Json
$sbomDocument = Get-Content -LiteralPath $sbomPath -Raw | ConvertFrom-Json
$sbomTree = ($sbomDocument.metadata.component.properties | Where-Object { $_.name -eq 'creatoros:payload-tree-sha256' }).value
if (-not $sbomTree) { throw 'artifact SBOM does not bind the payload tree hash' }
if ($inventory.payload.tree_sha256 -ne $sbomTree) {
    throw "payload tree hash disagreement: inventory $($inventory.payload.tree_sha256), SBOM $sbomTree"
}
if ([int]$inventory.payload.file_count -ne [int]($sbomDocument.metadata.component.properties | Where-Object { $_.name -eq 'creatoros:payload-files' }).value) {
    throw 'payload file count disagreement between inventory and artifact SBOM'
}
$sourceSbomDocument = Get-Content -LiteralPath $sourceSbomPath -Raw | ConvertFrom-Json
$sourcePypi = @($sourceSbomDocument.components | Where-Object { $_.purl -like 'pkg:pypi/*' } | ForEach-Object { $_.purl })
$artifactPypi = @($sbomDocument.components | Where-Object { $_.purl -like 'pkg:pypi/*' } | ForEach-Object { $_.purl })
$pypiDifference = Compare-Object -ReferenceObject $sourcePypi -DifferenceObject $artifactPypi
if ($pypiDifference) {
    throw "source/artifact Python component mismatch: $($pypiDifference | Out-String)"
}
foreach ($name in @('creatoros-backend', 'creatoros-desktop')) {
    $sourceApp = $sourceSbomDocument.components | Where-Object { $_.name -eq $name } | Select-Object -First 1
    $artifactApp = $sbomDocument.components | Where-Object { $_.name -eq $name } | Select-Object -First 1
    if (-not $sourceApp -or -not $artifactApp) { throw "$name is missing from a SBOM" }
    if ($sourceApp.version -ne $artifactApp.version) {
        throw "$name version mismatch: source $($sourceApp.version), artifact $($artifactApp.version)"
    }
}
& $bundlePython -B $metadataScript --check --payload $payloadDir --project (Join-Path $repo 'app\backend')
if ($LASTEXITCODE -ne 0) { throw 'packaged first-party metadata verification failed' }
Write-Host '  SBOM source/artifact Python sets and payload metadata agree' -ForegroundColor Green

# --- 9. build provenance -----------------------------------------------------------------------
# Only this script writes the stamp. The Artifact gate refuses an installer without one, so a
# hand-run electron-builder cannot leave bytes that look releasable even if every other file is fresh.
Write-Step 'provenance: stamping the exact build inputs and artifact'
$provenancePath = Join-Path $releaseDir 'release-provenance.json'
$runtimeManifestPath = Join-Path $repo 'app\backend\runtime-manifest.json'
Assert-Exists $runtimeManifestPath 'committed runtime manifest'
$artifactHash = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash.ToLowerInvariant()
$provenance = [ordered]@{
    schema = 'creatoros.release-provenance.v1'
    release = $desktopVersion
    source_commit = $sourceCommit
    source_timestamp = $sourceTimestamp
    builder = 'scripts/build-release.ps1'
    artifact_name = (Split-Path -Leaf $setup)
    artifact_sha256 = $artifactHash
    payload_tree_sha256 = [string]$inventory.payload.tree_sha256
    payload_file_count = [int]$inventory.payload.file_count
    runtime_manifest_sha256 = (Get-FileHash -LiteralPath $runtimeManifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
    source_sbom_sha256 = (Get-FileHash -LiteralPath $sourceSbomPath -Algorithm SHA256).Hash.ToLowerInvariant()
    prerequisites_sbom_sha256 = (Get-FileHash -LiteralPath $prereqSbomPath -Algorithm SHA256).Hash.ToLowerInvariant()
    artifact_sbom_sha256 = (Get-FileHash -LiteralPath $sbomPath -Algorithm SHA256).Hash.ToLowerInvariant()
    signed = [bool]$CertificateThumbprint
    clean_tree = $cleanTree
    built_at = (Get-Date).ToUniversalTime().ToString('o')
}
$provenance | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $provenancePath -Encoding utf8
Write-Host "  provenance: $provenancePath" -ForegroundColor Green
Write-Step 'done'
Write-Host "Installer: $setup"
Write-Host "Verify with: powershell -ExecutionPolicy Bypass -File scripts\verify-install.ps1"
