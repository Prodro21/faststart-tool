# Faststart Tool

A standalone macOS app that checks and fixes MP4 faststart (moov atom positioning) with drag-and-drop simplicity. Built for preparing video files for MT import.

## What It Does

MP4 files store metadata (the "moov atom") that can be at either the beginning or end of the file. When it's at the end, players and tools like MT have to download/read the entire file before they can start playing. **Faststart** moves the moov atom to the front, enabling instant playback.

1. **Drop** a video file onto the app
2. It automatically **checks** if faststart is applied (`ffprobe`)
3. If not, **one click** to fix it (`ffmpeg -c copy -movflags +faststart`)
4. Auto-**verifies** the output
5. **Reveal in Finder** to import into MT

No re-encoding — just remuxes the container, so it's fast even on large files.

## Download

Check [Releases](../../releases) for a pre-built, signed, and notarized `.app` that works on any Mac (Apple Silicon + Intel).

## Building from Source

### 1. Clone

```bash
git clone https://github.com/Prodro21/faststart-tool.git
cd faststart-tool/FaststartTool
```

### 2. Download FFmpeg Binaries

```bash
chmod +x setup_ffmpeg.sh
./setup_ffmpeg.sh
```

This detects your architecture (Apple Silicon or Intel) and downloads static ffmpeg/ffprobe binaries into `FaststartTool/Resources/`.

> **Note:** The app falls back to system ffmpeg if bundled binaries aren't found, but bundling makes it standalone.

### 3. Build with Xcode

```bash
xcodebuild -project FaststartTool.xcodeproj \
  -scheme FaststartTool \
  -configuration Release \
  -derivedDataPath ./build \
  MACOSX_DEPLOYMENT_TARGET=13.0 \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO
```

### 4. Bundle FFmpeg into the App

The xcodeproj doesn't include ffmpeg in its build phases, so copy them manually:

```bash
APP="build/Build/Products/Release/FaststartTool.app"
mkdir -p "$APP/Contents/Resources"
cp FaststartTool/Resources/ffmpeg "$APP/Contents/Resources/ffmpeg"
cp FaststartTool/Resources/ffprobe "$APP/Contents/Resources/ffprobe"
chmod +x "$APP/Contents/Resources/ffmpeg" "$APP/Contents/Resources/ffprobe"
codesign -s - --force --deep "$APP"
```

The app is now at `build/Build/Products/Release/FaststartTool.app`.

## Building a Universal Binary (arm64 + Intel)

To support both Apple Silicon and Intel Macs:

### 1. Download both architectures

```bash
# Run setup_ffmpeg.sh for your native arch first, then download the other:
TEMP=$(mktemp -d)

# Download Intel binaries
curl -L -o "$TEMP/ffmpeg-intel.zip" "https://ffmpeg.martin-riedl.de/redirect/latest/macos/amd64/release/ffmpeg.zip"
curl -L -o "$TEMP/ffprobe-intel.zip" "https://ffmpeg.martin-riedl.de/redirect/latest/macos/amd64/release/ffprobe.zip"
unzip -o -q "$TEMP/ffmpeg-intel.zip" -d "$TEMP/ffmpeg-intel"
unzip -o -q "$TEMP/ffprobe-intel.zip" -d "$TEMP/ffprobe-intel"

# Create universal fat binaries
lipo -create FaststartTool/Resources/ffmpeg $(find "$TEMP/ffmpeg-intel" -name "ffmpeg" -type f) \
  -output FaststartTool/Resources/ffmpeg-universal
lipo -create FaststartTool/Resources/ffprobe $(find "$TEMP/ffprobe-intel" -name "ffprobe" -type f) \
  -output FaststartTool/Resources/ffprobe-universal

rm -rf "$TEMP"
```

### 2. Build universal app

```bash
xcodebuild -project FaststartTool.xcodeproj \
  -scheme FaststartTool \
  -configuration Release \
  -derivedDataPath ./build \
  MACOSX_DEPLOYMENT_TARGET=13.0 \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO
```

### 3. Bundle universal binaries

```bash
APP="build/Build/Products/Release/FaststartTool.app"
mkdir -p "$APP/Contents/Resources"
cp FaststartTool/Resources/ffmpeg-universal "$APP/Contents/Resources/ffmpeg"
cp FaststartTool/Resources/ffprobe-universal "$APP/Contents/Resources/ffprobe"
chmod +x "$APP/Contents/Resources/ffmpeg" "$APP/Contents/Resources/ffprobe"
codesign -s - --force --deep "$APP"
```

## Signing and Notarization

To distribute without Gatekeeper warnings, you need an Apple Developer ID certificate ($99/yr).

### 1. Build with Developer ID

```bash
xcodebuild -project FaststartTool.xcodeproj \
  -scheme FaststartTool \
  -configuration Release \
  -derivedDataPath ./build \
  MACOSX_DEPLOYMENT_TARGET=13.0 \
  CODE_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
  CODE_SIGN_STYLE=Manual \
  DEVELOPMENT_TEAM=TEAMID \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  ENABLE_HARDENED_RUNTIME=YES
```

### 2. Sign everything (including embedded binaries)

```bash
APP="build/Build/Products/Release/FaststartTool.app"
IDENTITY="Developer ID Application: Your Name (TEAMID)"

# Bundle ffmpeg/ffprobe (use universal binaries for both architectures)
mkdir -p "$APP/Contents/Resources"
cp FaststartTool/Resources/ffmpeg-universal "$APP/Contents/Resources/ffmpeg"
cp FaststartTool/Resources/ffprobe-universal "$APP/Contents/Resources/ffprobe"
chmod +x "$APP/Contents/Resources/ffmpeg" "$APP/Contents/Resources/ffprobe"

# Sign embedded binaries first, then the app
codesign --force --options runtime --sign "$IDENTITY" "$APP/Contents/Resources/ffmpeg"
codesign --force --options runtime --sign "$IDENTITY" "$APP/Contents/Resources/ffprobe"
codesign --force --options runtime --sign "$IDENTITY" "$APP"

# Verify
codesign --verify --deep --strict "$APP"
```

### 3. Store notarization credentials (one-time setup)

Generate an app-specific password at [appleid.apple.com](https://appleid.apple.com) (Sign-In and Security > App-Specific Passwords), then:

```bash
xcrun notarytool store-credentials "YOUR_PROFILE_NAME" \
  --apple-id "your@email.com" \
  --team-id "TEAMID"
# Paste app-specific password when prompted
```

### 4. Notarize

```bash
# Create zip for submission
ditto -c -k --keepParent "$APP" /tmp/FaststartTool-notarize.zip

# Submit and wait
xcrun notarytool submit /tmp/FaststartTool-notarize.zip \
  --keychain-profile "YOUR_PROFILE_NAME" \
  --wait

# Staple the ticket to the app
xcrun stapler staple "$APP"
```

### 5. Zip for distribution

```bash
zip -r -y FaststartTool.zip FaststartTool.app
```

Recipients can now double-click to open with zero Gatekeeper warnings.

---

## Windows

### 1. Clone

```powershell
git clone https://github.com/Prodro21/faststart-tool.git
cd faststart-tool\Windows
```

### 2. Download FFmpeg Binaries

```powershell
powershell -ExecutionPolicy Bypass -File setup_ffmpeg.ps1
```

This downloads ffmpeg and ffprobe from [gyan.dev](https://www.gyan.dev/ffmpeg/builds/) and places them next to the script.

### 3. Run directly (no build needed)

```powershell
powershell -ExecutionPolicy Bypass -File FaststartTool.ps1
```

### 4. Build standalone EXE (optional)

```powershell
# Install ps2exe (one-time)
Install-Module -Name ps2exe -Scope CurrentUser

# Compile to EXE
Invoke-PS2EXE -InputFile FaststartTool.ps1 `
  -OutputFile FaststartTool.exe `
  -noConsole `
  -title "Faststart Tool" `
  -version "1.0.0.0"
```

### 5. Bundle for distribution

Create a zip with all three files:

```
FaststartTool/
├── FaststartTool.exe    # Compiled app
├── ffmpeg.exe           # Bundled
└── ffprobe.exe          # Bundled
```

The app looks for `ffmpeg.exe` and `ffprobe.exe` next to itself first, then falls back to system PATH.

---

## Project Structure

```
├── FaststartTool/                   # macOS (SwiftUI)
│   ├── setup_ffmpeg.sh              # Downloads ffmpeg binaries
│   ├── FaststartTool.xcodeproj/     # Xcode project
│   └── FaststartTool/
│       ├── FaststartToolApp.swift    # App entry point
│       ├── ContentView.swift         # UI — drop zone, status, actions
│       ├── FaststartEngine.swift     # Core logic — ffprobe check, ffmpeg fix
│       ├── FaststartTool.entitlements
│       └── Resources/
│           ├── ffmpeg               # (created by setup script)
│           └── ffprobe              # (created by setup script)
└── Windows/                         # Windows (PowerShell + WinForms)
    ├── setup_ffmpeg.ps1             # Downloads ffmpeg binaries
    └── FaststartTool.ps1            # App source
```

## How It Works Under the Hood

### Checking (ffprobe)
```bash
ffprobe -v debug input.mp4 2>&1 | grep seeks
```
- `seeks:0` on the "Before avformat_find_stream_info" line = faststart applied
- `seeks:1` = moov atom is at the end, needs fixing

### Fixing (ffmpeg)
```bash
ffmpeg -i input.mp4 -c copy -movflags +faststart -y output_faststart.mp4
```
- `-c copy` = stream copy, no re-encoding (fast)
- `-movflags +faststart` = move moov atom to front
- Output file gets `_faststart` suffix, placed next to the original

### Verification
After fixing, the app re-runs ffprobe on the output file to confirm `seeks:0`.

## Requirements

**macOS:**
- macOS 13.0 (Ventura) or later
- Xcode (for building from source)
- Apple Developer ID certificate (for signing/notarization — optional for personal use)

**Windows:**
- Windows 10/11
- PowerShell 5.1+ (included with Windows)
- ps2exe module (for compiling to EXE — optional)

## Supported Formats

- `.mp4`
- `.mov`
- `.m4v`

## Troubleshooting

**"ffmpeg not found"** — Run `setup_ffmpeg.sh` or install via `brew install ffmpeg`

**"Operation not permitted"** — The app needs file access. Go to System Settings > Privacy & Security > Files and Folders.

**Quarantine warning (ad-hoc builds only)** — Remove quarantine:
```bash
xattr -dr com.apple.quarantine FaststartTool.app
```

## License

The app code is provided as-is. FFmpeg binaries are licensed under LGPL/GPL — see [ffmpeg.org/legal.html](https://ffmpeg.org/legal.html).
