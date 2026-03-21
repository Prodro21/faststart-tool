<#
    build.ps1 - One-step build script for Faststart Tool (Windows)

    Run in PowerShell:
      powershell -ExecutionPolicy Bypass -File build.ps1

    This will:
    1. Download ffmpeg/ffprobe if not present
    2. Install ps2exe if not present
    3. Compile FaststartTool.exe
    4. Create distribution zip
#>

$ErrorActionPreference = "Stop"
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }

Write-Host ""
Write-Host "=== Faststart Tool - Windows Build ===" -ForegroundColor Cyan
Write-Host ""

# --- Step 1: Check/download ffmpeg ---
$ffmpegPath = Join-Path $scriptDir "ffmpeg.exe"
$ffprobePath = Join-Path $scriptDir "ffprobe.exe"

if (-not (Test-Path $ffmpegPath) -or -not (Test-Path $ffprobePath)) {
    Write-Host "[1/4] Downloading ffmpeg..." -ForegroundColor Yellow
    & (Join-Path $scriptDir "setup_ffmpeg.ps1")
} else {
    Write-Host "[1/4] ffmpeg already present, skipping download." -ForegroundColor Green
}

# --- Step 2: Check/install ps2exe ---
Write-Host "[2/4] Checking ps2exe..." -ForegroundColor Yellow
if (-not (Get-Module -ListAvailable -Name ps2exe)) {
    Write-Host "  Installing ps2exe..." -ForegroundColor Yellow
    Install-Module -Name ps2exe -Scope CurrentUser -Force
}
Write-Host "  ps2exe ready." -ForegroundColor Green

# --- Step 3: Compile ---
Write-Host "[3/4] Compiling FaststartTool.exe..." -ForegroundColor Yellow
$inputFile = Join-Path $scriptDir "FaststartTool.ps1"
$outputFile = Join-Path $scriptDir "FaststartTool.exe"

Invoke-PS2EXE -InputFile $inputFile `
  -OutputFile $outputFile `
  -noConsole `
  -title "Faststart Tool" `
  -company "Pro" `
  -version "1.0.0.0"

Write-Host "  Compiled." -ForegroundColor Green

# --- Step 4: Create distribution zip ---
Write-Host "[4/4] Creating distribution zip..." -ForegroundColor Yellow
$distDir = Join-Path $scriptDir "dist"
$zipFile = Join-Path $scriptDir "FaststartTool-Windows.zip"

if (Test-Path $distDir) { Remove-Item -Recurse -Force $distDir }
if (Test-Path $zipFile) { Remove-Item -Force $zipFile }

New-Item -ItemType Directory -Path $distDir -Force | Out-Null
Copy-Item $outputFile (Join-Path $distDir "FaststartTool.exe")
Copy-Item $ffmpegPath (Join-Path $distDir "ffmpeg.exe")
Copy-Item $ffprobePath (Join-Path $distDir "ffprobe.exe")

Compress-Archive -Path "$distDir\*" -DestinationPath $zipFile -Force

$zipSize = [math]::Round((Get-Item $zipFile).Length / 1MB, 1)
Write-Host "  Created: $zipFile ($zipSize MB)" -ForegroundColor Green

# Cleanup
Remove-Item -Recurse -Force $distDir

Write-Host ""
Write-Host "=== Build Complete ===" -ForegroundColor Green
Write-Host ""
Write-Host "Distribution: $zipFile"
Write-Host "Share this zip - contains FaststartTool.exe + ffmpeg + ffprobe."
Write-Host ""
