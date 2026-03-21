# Building Faststart Tool for Windows

## Quick Build (copy-paste these commands)

Open PowerShell as Administrator and run:

```powershell
# 1. Navigate to the Windows folder (adjust path as needed)
cd "C:\path\to\faststart-tool\Windows"

# 2. Download ffmpeg/ffprobe
powershell -ExecutionPolicy Bypass -File setup_ffmpeg.ps1

# 3. Install ps2exe (one-time)
Install-Module -Name ps2exe -Scope CurrentUser -Force

# 4. Compile to EXE
Invoke-PS2EXE -InputFile FaststartTool.ps1 `
  -OutputFile FaststartTool.exe `
  -noConsole `
  -title "Faststart Tool" `
  -company "Pro" `
  -version "1.0.0.0"

# 5. Create distribution folder
New-Item -ItemType Directory -Path ".\dist" -Force
Copy-Item "FaststartTool.exe" ".\dist\"
Copy-Item "ffmpeg.exe" ".\dist\"
Copy-Item "ffprobe.exe" ".\dist\"

# 6. Zip it
Compress-Archive -Path ".\dist\*" -DestinationPath ".\FaststartTool-Windows.zip" -Force

Write-Host "Done! FaststartTool-Windows.zip is ready to share." -ForegroundColor Green
```

## What Each Step Does

### Step 2 — Download ffmpeg
Downloads static ffmpeg + ffprobe binaries from gyan.dev and places them next to the script.

### Step 3 — Install ps2exe
ps2exe compiles PowerShell scripts into standalone .exe files. Only needed once.

### Step 4 — Compile
Converts FaststartTool.ps1 into FaststartTool.exe. Flags:
- `-noConsole` — no PowerShell window, just the GUI
- `-title` / `-company` / `-version` — EXE metadata

### Step 5-6 — Bundle
Creates a zip with all three files needed for distribution:
```
FaststartTool.exe    # The app
ffmpeg.exe           # Bundled dependency
ffprobe.exe          # Bundled dependency
```

## Testing Before Distributing

1. Extract the zip to a fresh folder
2. Double-click `FaststartTool.exe`
3. Drop an .mp4 file on it
4. Verify it detects faststart status
5. If not applied, click "Apply Faststart" and verify the fix

## Troubleshooting

**"ps2exe not recognized"** — Close and reopen PowerShell after installing the module.

**"Execution policy" error** — Run: `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned`

**"ffmpeg not found" in the app** — Make sure ffmpeg.exe and ffprobe.exe are in the same folder as FaststartTool.exe.

**SmartScreen warning** — Windows may show "Windows protected your PC" the first time. Click "More info" then "Run anyway". This is normal for unsigned EXEs. To avoid this, you'd need a Windows code signing certificate ($200-400/yr).
