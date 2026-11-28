<#
.SYNOPSIS
    Shared Authenticode/RFC 3161 timestamp verification helpers.

.DESCRIPTION
    Get-AuthenticodeSignature reports that a timestamp certificate is present, not that the
    RFC 3161 token and its chain verify. This helper requires signtool verify /pa /tw and returns
    false when the token, signer chain or timestamp authority cannot be verified. Callers must
    fail closed for release evidence rather than treating presence as verification.
#>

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

function Test-Rfc3161Timestamp {
    param([Parameter(Mandatory = $true)][string]$Path)
    $signature = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction SilentlyContinue
    if (-not $signature -or $signature.Status -ne 'Valid' -or -not $signature.TimeStamperCertificate) {
        return $false
    }
    $signTool = Find-SignTool
    if (-not $signTool) { return $false }
    $previousErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        & $signTool verify /pa /tw /q $Path 2>&1 | Out-Null
        return ($LASTEXITCODE -eq 0)
    } finally {
        $ErrorActionPreference = $previousErrorAction
    }
}