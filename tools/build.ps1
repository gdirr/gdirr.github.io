<#
.SYNOPSIS
    Builds assets/GDprojects.pdf and assets/og.png from index.html.

.DESCRIPTION
    The page is the single source. Its print stylesheet turns every section into one
    1280 x 720 slide, so headless Chrome can print the deck without any other tooling.
    Run this after every change to index.html or assets/site.css.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot

# --- Locate a Chromium browser ---

$candidates = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
$browser = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) {
    throw 'Neither Chrome nor Edge was found.'
}

# --- Warn about placeholders that must not go live ---

$todo = Select-String -Path (Join-Path $root 'index.html') -Pattern 'data-todo="([^"]+)"' -AllMatches
foreach ($match in $todo.Matches) {
    Write-Warning "Open placeholder in index.html: $($match.Groups[1].Value)"
}

# --- Render ---

function Invoke-Browser {
    param([string[]] $Arguments)

    # A throwaway profile keeps the run independent of any open browser window.
    $profileDir = Join-Path ([IO.Path]::GetTempPath()) ("deck-build-" + [Guid]::NewGuid().ToString('N'))
    $all = @('--headless=new', '--disable-gpu', '--hide-scrollbars', "--user-data-dir=$profileDir",
        '--virtual-time-budget=8000') + $Arguments
    $process = Start-Process -FilePath $browser -ArgumentList $all -Wait -PassThru -NoNewWindow
    Remove-Item -Recurse -Force $profileDir -ErrorAction SilentlyContinue
    if ($process.ExitCode -ne 0) {
        throw "Browser exited with code $($process.ExitCode)."
    }
}

$pageUrl = ([Uri](Join-Path $root 'index.html')).AbsoluteUri
$ogUrl = ([Uri](Join-Path $root 'tools\og.html')).AbsoluteUri
$pdf = Join-Path $root 'assets\GDprojects.pdf'
$og = Join-Path $root 'assets\og.png'

Invoke-Browser @("--print-to-pdf=`"$pdf`"", '--no-pdf-header-footer', $pageUrl)
Invoke-Browser @("--screenshot=`"$og`"", '--window-size=1200,630', '--force-device-scale-factor=1', $ogUrl)

Get-Item $pdf, $og | Select-Object Name, Length, LastWriteTime
