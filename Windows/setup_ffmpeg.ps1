<#
    setup_ffmpeg.ps1 - Download ffmpeg + ffprobe for Windows
    Places binaries next to this script for bundling with FaststartTool.

    Usage: powershell -ExecutionPolicy Bypass -File setup_ffmpeg.ps1
#>

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "=== Faststart Tool - FFmpeg Setup (Windows) ===" -ForegroundColor Cyan
Write-Host ""

$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }

# Download from gyan.dev (most reliable Windows builds)
$url = "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip"
$tempDir = Join-Path $env:TEMP "ffmpeg_setup_$(Get-Random)"
$zipFile = Join-Path $tempDir "ffmpeg.zip"

New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

Write-Host "Downloading ffmpeg essentials build..." -ForegroundColor Yellow
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = New-Object System.Net.WebClient
    $wc.DownloadFile($url, $zipFile)
    Write-Host "  Downloaded." -ForegroundColor Green
} catch {
    Write-Host "  Failed to download: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ""
    Write-Host "Manual alternative:" -ForegroundColor Yellow
    Write-Host "  1. Download from https://www.gyan.dev/ffmpeg/builds/"
    Write-Host "  2. Extract ffmpeg.exe and ffprobe.exe"
    Write-Host "  3. Place them in: $scriptDir"
    Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue
    exit 1
}

Write-Host "Extracting..." -ForegroundColor Yellow
$extractDir = Join-Path $tempDir "extracted"
Expand-Archive -Path $zipFile -DestinationPath $extractDir -Force

# Find the binaries (they're in a subfolder like ffmpeg-7.1-essentials_build/bin/)
$ffmpegBin = Get-ChildItem -Path $extractDir -Recurse -Filter "ffmpeg.exe" | Select-Object -First 1
$ffprobeBin = Get-ChildItem -Path $extractDir -Recurse -Filter "ffprobe.exe" | Select-Object -First 1

if (-not $ffmpegBin -or -not $ffprobeBin) {
    Write-Host "  Could not find binaries in archive." -ForegroundColor Red
    Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue
    exit 1
}

# Copy to script directory
Copy-Item $ffmpegBin.FullName (Join-Path $scriptDir "ffmpeg.exe") -Force
Copy-Item $ffprobeBin.FullName (Join-Path $scriptDir "ffprobe.exe") -Force

Write-Host "  Installed to $scriptDir" -ForegroundColor Green

# Cleanup
Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue

# Verify
Write-Host ""
Write-Host "Verifying..." -ForegroundColor Yellow
$ffmpegVersion = & (Join-Path $scriptDir "ffmpeg.exe") -version 2>&1 | Select-Object -First 1
$ffprobeVersion = & (Join-Path $scriptDir "ffprobe.exe") -version 2>&1 | Select-Object -First 1
Write-Host "  ffmpeg:  $ffmpegVersion" -ForegroundColor Gray
Write-Host "  ffprobe: $ffprobeVersion" -ForegroundColor Gray

# File sizes
$ffmpegSize = (Get-Item (Join-Path $scriptDir "ffmpeg.exe")).Length / 1MB
$ffprobeSize = (Get-Item (Join-Path $scriptDir "ffprobe.exe")).Length / 1MB
Write-Host "  ffmpeg:  $([math]::Round($ffmpegSize, 1)) MB" -ForegroundColor Gray
Write-Host "  ffprobe: $([math]::Round($ffprobeSize, 1)) MB" -ForegroundColor Gray

Write-Host ""
Write-Host "=== Setup complete! ===" -ForegroundColor Green
Write-Host ""
Write-Host "Files:"
Write-Host "  $(Join-Path $scriptDir 'ffmpeg.exe')"
Write-Host "  $(Join-Path $scriptDir 'ffprobe.exe')"
Write-Host ""
Write-Host "Next: Run FaststartTool.ps1 or compile to EXE with ps2exe."
Write-Host ""
