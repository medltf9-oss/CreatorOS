<#
.SYNOPSIS
    Verify the pinned Electron runtime before packaging.
.DESCRIPTION
    The Electron binary is the largest native executable in the product and is not code-signed by
    Electron. This check binds the exact npm Electron 45.4.1 distribution into the release build:
    the version must match, electronDist must point at that directory, and every listed file must
    match its SHA-256 and size. It complements the Python RECORD pin; it does not replace
    Authenticode or the runtime integrity checks.
#>
[CmdletBinding()]
param([string]$Desktop = "")

$ErrorActionPreference = "Stop"
if (-not $Desktop) { $Desktop = Join-Path (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)) "app\desktop" }
$Desktop = (Resolve-Path -LiteralPath $Desktop).Path
$manifestPath = Join-Path $Desktop "electron-runtime.hashes.json"
if (-not (Test-Path -LiteralPath $manifestPath)) { throw "Electron hash manifest not found: $manifestPath" }
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.schema -ne "creatoros.electron-runtime.v1") { throw "unsupported Electron hash manifest schema: $($manifest.schema)" }

$package = Get-Content -LiteralPath (Join-Path $Desktop "package.json") -Raw | ConvertFrom-Json
$declared = [string]$package.devDependencies.electron
if ($declared -ne [string]$manifest.version) { throw "package.json declares electron $declared but the hash manifest pins $($manifest.version)" }

$builder = Get-Content -LiteralPath (Join-Path $Desktop "electron-builder.yml") -Raw
if ($builder -notmatch "(?m)^electronDist:\s*node_modules/electron/dist\s*$") { throw "electron-builder.yml must use the pinned npm distribution: electronDist: node_modules/electron/dist" }

$electronPackagePath = Join-Path $Desktop "node_modules\electron\package.json"
if (-not (Test-Path -LiteralPath $electronPackagePath)) { throw "electron is not installed at $electronPackagePath" }
$electronPackage = Get-Content -LiteralPath $electronPackagePath -Raw | ConvertFrom-Json
if ([string]$electronPackage.version -ne [string]$manifest.version) { throw "installed electron is $($electronPackage.version), expected $($manifest.version)" }

$failures = New-Object System.Collections.Generic.List[string]
foreach ($required in @('electron.exe', 'dxcompiler.dll', 'electron_wer.dll', 'ffmpeg.dll', 'vk_swiftshader.dll', 'vulkan-1.dll', 'resources/default_app.asar')) {
    if (-not $manifest.files.PSObject.Properties[$required]) {
        $failures.Add("manifest does not pin required file $required")
    }
}
foreach ($property in $manifest.files.PSObject.Properties) {
    $relative = $property.Name.Replace("/", "\")
    $path = Join-Path (Join-Path $Desktop "node_modules\electron\dist") $relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $failures.Add("missing $relative"); continue }
    $item = Get-Item -LiteralPath $path
    $expected = $property.Value
    if ([long]$item.Length -ne [long]$expected.size) { $failures.Add("$relative size $($item.Length), expected $($expected.size)") }
    $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne [string]$expected.sha256) { $failures.Add("$relative sha256 $actual, expected $($expected.sha256)") }
}
if ($failures.Count -gt 0) {
    Write-Host "ELECTRON RUNTIME: FAIL" -ForegroundColor Red
    foreach ($failure in $failures) { Write-Host "  - $failure" -ForegroundColor Red }
    exit 1
}
$pinnedCount = @($manifest.files.PSObject.Properties).Count
Write-Host "ELECTRON RUNTIME: PASS (Electron $($manifest.version), $pinnedCount pinned files)" -ForegroundColor Green
