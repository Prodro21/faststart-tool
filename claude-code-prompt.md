# Claude Code Prompt — Build Faststart Tool macOS App

Copy and paste this entire prompt into Claude Code:

---

I have an Xcode project for a macOS SwiftUI app called "Faststart Tool" that checks and fixes MP4 faststart for video files. The project is in a zip file. I need you to:

## 1. Set up the project

- Unzip `FaststartTool.zip` (it should be in my current directory or Downloads — find it)
- `cd` into the `FaststartTool` directory

## 2. Download ffmpeg/ffprobe static binaries

- Run `chmod +x setup_ffmpeg.sh && ./setup_ffmpeg.sh`
- This downloads static ffmpeg + ffprobe binaries for my Mac architecture and puts them in `FaststartTool/Resources/`
- If the download script fails, fall back to: download ffmpeg and ffprobe from https://ffmpeg.martin-riedl.de/redirect/latest/macos/arm64/release/ffmpeg.zip and ffprobe.zip (use arm64 for Apple Silicon, amd64 for Intel — check with `uname -m`)
- Unzip them and place the binaries in `FaststartTool/Resources/`
- Make them executable: `chmod +x FaststartTool/Resources/ffmpeg FaststartTool/Resources/ffprobe`
- Remove quarantine: `xattr -dr com.apple.quarantine FaststartTool/Resources/ffmpeg FaststartTool/Resources/ffprobe`

## 3. Build the app with xcodebuild

Since the .xcodeproj was generated outside Xcode and may have issues with references, the most reliable approach is to build from scratch using a fresh Xcode project. Do this:

```bash
# Create a fresh Xcode project using the Swift source files
mkdir -p build_workspace
cd build_workspace

# Create the project structure for xcodebuild
cat > Package.swift << 'SWIFT_PACKAGE'
// This is just for reference — we'll use xcodebuild directly
SWIFT_PACKAGE
```

Actually, the simplest reliable approach: **use `swift build` with a Package.swift**, or **create a new Xcode project via `xcodebuild`**. Here's the preferred method:

### Option A: Build via xcodebuild (preferred)

```bash
cd FaststartTool
xcodebuild -project FaststartTool.xcodeproj -scheme FaststartTool -configuration Release -derivedDataPath ./build MACOSX_DEPLOYMENT_TARGET=13.0 CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
```

If the scheme doesn't exist, create it or list available schemes with:
```bash
xcodebuild -project FaststartTool.xcodeproj -list
```

If xcodebuild fails due to the project file, use Option B.

### Option B: Build from scratch with swiftc

If the .xcodeproj has issues, compile directly:

```bash
cd FaststartTool

# Compile all Swift files into a macOS app
mkdir -p "FaststartTool.app/Contents/MacOS"
mkdir -p "FaststartTool.app/Contents/Resources"

# Compile
swiftc \
  FaststartTool/FaststartToolApp.swift \
  FaststartTool/ContentView.swift \
  FaststartTool/FaststartEngine.swift \
  -o "FaststartTool.app/Contents/MacOS/FaststartTool" \
  -framework SwiftUI \
  -framework AppKit \
  -framework UniformTypeIdentifiers \
  -target arm64-apple-macosx13.0 \
  -sdk $(xcrun --sdk macosx --show-sdk-path)

# Create Info.plist
cat > "FaststartTool.app/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>FaststartTool</string>
    <key>CFBundleIdentifier</key>
    <string>com.faststarttool.app</string>
    <key>CFBundleName</key>
    <string>Faststart Tool</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.video</string>
    <key>NSHumanReadableCopyright</key>
    <string>Faststart Tool</string>
</dict>
</plist>
PLIST

# Copy ffmpeg binaries into the app bundle
cp FaststartTool/Resources/ffmpeg "FaststartTool.app/Contents/Resources/ffmpeg"
cp FaststartTool/Resources/ffprobe "FaststartTool.app/Contents/Resources/ffprobe"
chmod +x "FaststartTool.app/Contents/Resources/ffmpeg"
chmod +x "FaststartTool.app/Contents/Resources/ffprobe"

# Remove quarantine from the whole app
xattr -dr com.apple.quarantine "FaststartTool.app" 2>/dev/null || true

# Ad-hoc sign it
codesign -s - --force --deep "FaststartTool.app"
```

## 4. Place the finished app

- Move `FaststartTool.app` to `/Applications/` or `~/Desktop/` so I can find it
- Open it to verify it launches: `open FaststartTool.app`

## 5. Verify it works

- The app should open with a dark window showing "faststart tool" with an orange (#FF5500) accent color
- There should be a drag-and-drop zone for video files
- Drop any .mp4 file on it — it should check faststart and show the result
- If faststart is not applied, there should be an "Apply Faststart" button that fixes it automatically

## Important notes

- The accent color should be #FF5500 (orange), NOT green or aqua
- The app description should say "Check & fix MP4 faststart for MT import" — no mention of "moov atom"
- The app must be FULLY AUTOMATIC — drop a file, it checks, one click to fix. No terminal commands.
- ffmpeg and ffprobe must be BUNDLED inside the .app so it's standalone
- If you encounter any Swift compilation errors, fix them. The code targets macOS 13+ with SwiftUI.
- The app does NOT use App Sandbox (it needs to run ffmpeg binaries and access user files)

---
