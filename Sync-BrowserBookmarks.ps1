[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$CloseBrowsers
)

$ErrorActionPreference = 'Stop'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ScriptDir) { $ScriptDir = $PSScriptRoot }
Set-Location -Path $ScriptDir

$jsonPath = Join-Path -Path $ScriptDir -ChildPath "projects-bookmarks.json"
if (-not (Test-Path -Path $jsonPath)) {
    throw [System.IO.FileNotFoundException]"projects-bookmarks.json not found. Run 'python generate_bookmarks.py' first."
}

$groupedProjects = Get-Content -Path $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

function Get-ChromiumTimestamp {
    $epoch = [DateTime]::new(1601, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
    $diff = [DateTime]::UtcNow - $epoch
    return [string][int64]($diff.TotalMilliseconds * 10000)
}

function Get-MaxBookmarkId {
    param($Node, [int]$CurrentMax = 100)
    $maxId = $CurrentMax
    if ($null -ne $Node.id) {
        $parsed = 0
        if ([int]::TryParse([string]$Node.id, [ref]$parsed)) {
            if ($parsed -ge $maxId) { $maxId = $parsed + 1 }
        }
    }
    if ($null -ne $Node.children) {
        foreach ($child in $Node.children) {
            $maxId = Get-MaxBookmarkId -Node $child -CurrentMax $maxId
        }
    }
    return $maxId
}

function Update-ChromiumBookmarks {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$BrowserName,
        [Parameter(Mandatory)][string]$ProcessName,
        [Parameter(Mandatory)][string]$BookmarksFilePath,
        [Parameter(Mandatory)]$Catalog
    )

    if (-not (Test-Path -Path $BookmarksFilePath)) {
        Write-Warning "$BrowserName bookmarks file not found at: $BookmarksFilePath"
        return
    }

    $running = @(Get-Process -Name $ProcessName -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        if ($CloseBrowsers) {
            if ($PSCmdlet.ShouldProcess($BrowserName, "Close running $ProcessName processes")) {
                Stop-Process -Name $ProcessName -Force -ErrorAction SilentlyContinue
                Start-Sleep -Seconds 2
            }
        } else {
            Write-Warning "$BrowserName is currently running. Close $BrowserName before running or pass -CloseBrowsers so it does not overwrite changes on exit."
            return
        }
    }

    $dateStamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $backupPath = "$BookmarksFilePath.bak.$dateStamp"
    Copy-Item -Path $BookmarksFilePath -Destination $backupPath -Force

    $rawJson = Get-Content -Path $BookmarksFilePath -Raw -Encoding UTF8
    $bookmarksObj = $rawJson | ConvertFrom-Json

    $script:nextId = 100
    $script:nextId = Get-MaxBookmarkId -Node $bookmarksObj.roots.bookmark_bar -CurrentMax $script:nextId
    $script:nextId = Get-MaxBookmarkId -Node $bookmarksObj.roots.other -CurrentMax $script:nextId
    $script:nextId = Get-MaxBookmarkId -Node $bookmarksObj.roots.synced -CurrentMax $script:nextId

    function Get-NextId {
        $val = [string]$script:nextId
        $script:nextId++
        return $val
    }

    $nowTs = Get-ChromiumTimestamp

    $rootFolder = [PSCustomObject]@{
        date_added     = $nowTs
        date_last_used = "0"
        date_modified  = $nowTs
        guid           = [Guid]::NewGuid().ToString()
        id             = Get-NextId
        name           = "Antigravity Projects"
        type           = "folder"
        children       = [System.Collections.ArrayList]::new()
    }

    foreach ($prop in $Catalog.PSObject.Properties) {
        $catName = $prop.Name
        $items = @($prop.Value)
        if ($items.Count -eq 0) { continue }

        $subFolder = [PSCustomObject]@{
            date_added     = $nowTs
            date_last_used = "0"
            date_modified  = $nowTs
            guid           = [Guid]::NewGuid().ToString()
            id             = Get-NextId
            name           = $catName
            type           = "folder"
            children       = [System.Collections.ArrayList]::new()
        }

        foreach ($item in $items) {
            [void]$subFolder.children.Add([PSCustomObject]@{
                date_added     = $nowTs
                date_last_used = "0"
                guid           = [Guid]::NewGuid().ToString()
                id             = Get-NextId
                name           = $item.title
                type           = "url"
                url            = $item.url
            })
        }

        [void]$rootFolder.children.Add($subFolder)
    }

    # Remove previous "Antigravity Projects" folder if present to keep sync idempotent
    $existingBar = [System.Collections.ArrayList]::new()
    foreach ($child in @($bookmarksObj.roots.bookmark_bar.children)) {
        if ($null -ne $child -and $child.name -ne "Antigravity Projects") {
            [void]$existingBar.Add($child)
        }
    }
    [void]$existingBar.Insert(0, $rootFolder)
    $bookmarksObj.roots.bookmark_bar.children = $existingBar.ToArray()

    if ($PSCmdlet.ShouldProcess($BookmarksFilePath, "Write updated $BrowserName bookmarks")) {
        $jsonOut = $bookmarksObj | ConvertTo-Json -Depth 20
        [System.IO.File]::WriteAllText($BookmarksFilePath, $jsonOut, [System.Text.UTF8Encoding]::new($false))
        Write-Output "Updated $BrowserName bookmarks ($BookmarksFilePath). Backup: $backupPath"
    }
}

$chromeBookmarks = Join-Path -Path $env:LOCALAPPDATA -ChildPath "Google\Chrome\User Data\Default\Bookmarks"
$edgeBookmarks   = Join-Path -Path $env:LOCALAPPDATA -ChildPath "Microsoft\Edge\User Data\Default\Bookmarks"

Update-ChromiumBookmarks -BrowserName "Chrome" -ProcessName "chrome" -BookmarksFilePath $chromeBookmarks -Catalog $groupedProjects
Update-ChromiumBookmarks -BrowserName "Edge"   -ProcessName "msedge" -BookmarksFilePath $edgeBookmarks   -Catalog $groupedProjects
