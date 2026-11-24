[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$CloseBrowsers
)

$ErrorActionPreference = 'Stop'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ScriptDir) { $ScriptDir = $PSScriptRoot }
Set-Location -Path $ScriptDir

$logPath = Join-Path -Path $ScriptDir -ChildPath "sync-log.txt"
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

try {
    $genOutput = & python (Join-Path -Path $ScriptDir -ChildPath "generate_bookmarks.py") 2>&1
    $syncScript = Join-Path -Path $ScriptDir -ChildPath "Sync-BrowserBookmarks.ps1"

    if ($CloseBrowsers) {
        $syncOutput = & $syncScript -CloseBrowsers 2>&1
    } else {
        $syncOutput = & $syncScript 2>&1
    }

    $entry = @(
        "=== [$timestamp] ==="
        ($genOutput | Out-String).Trim()
        ($syncOutput | Out-String).Trim()
        ""
    ) -join [Environment]::NewLine

    Add-Content -Path $logPath -Value $entry -Encoding UTF8
    Write-Output $entry
} catch {
    $errEntry = "=== [$timestamp] ERROR ===`r`n$($_.Exception.Message)`r`n"
    Add-Content -Path $logPath -Value $errEntry -Encoding UTF8
    throw
}
