# ⚡ Faststart Tool

A standalone macOS app that checks and fixes MP4 faststart (moov atom positioning) with drag-and-drop simplicity. Built for preparing video files for MT import.

## What It Does

MP4 files store metadata (the "moov atom") that can be at either the beginning or end of the file. When it's at the end, players and tools like MT have to download/read the entire file before they can start playing. **Faststart** moves the moov atom to the front, enabling instant playback.

This app automates the manual Terminal workflow:
1. **Drop** a video file onto the app
2. It automatically **checks** if faststart is applied (`ffprobe`)
3. If not, **one click** to fix it (`ffmpeg -c copy -movflags +faststart`)
4. Auto-**verifies** the output
5. **Reveal in Finder** to import into MT

No re-encoding — just remuxes the container, so it's fast even on large files.

## Quick Start

### 1. Clone / Download

Download or unzip this project folder.

### 2. Get FFmpeg Binaries

Run the setup script to download static ffmpeg/ffprobe binaries for your Mac:

```bash
cd FaststartTool
chmod +x setup_ffmpeg.sh
./setup_ffmpeg.sh
```

This automatically detects your architecture (Apple Silicon or Intel) and downloads the appropriate binaries into `FaststartTool/Resources/`.

> **Alternative:** If you already have ffmpeg installed via Homebrew, you can skip this — the app will fall back to system ffmpeg. But bundling the binaries makes it truly standalone.

### 3. Open in Xcode

```bash
open FaststartTool.xcodeproj
```

### 4. Add Resources to Xcode

In Xcode's project navigator:
1. Right-click the **FaststartTool** group → **Add Files to "FaststartTool"**
2. Select the `Resources` folder (containing ffmpeg and ffprobe)
3. Ensure **"Copy items if needed"** is **unchecked**
4. Ensure **"Create folder references"** is selected
5. Click **Add**

Then verify the binaries are in **Build Phases → Copy Bundle Resources**:
- Click your target → Build Phases → Copy Bundle Resources
- If `ffmpeg` and `ffprobe` aren't listed, click **+** and add them

### 5. Build & Run

Press **⌘R** in Xcode. That's it!

### 6. (Optional) Export as Standalone .app

To share with others who don't have Xcode:
1. **Product → Archive** in Xcode
2. **Distribute App → Direct Distribution**
3. The exported `.app` bundle will include ffmpeg/ffprobe inside it

## Project Structure

```
FaststartTool/
├── setup_ffmpeg.sh              # Downloads ffmpeg binaries
├── FaststartTool.xcodeproj/     # Xcode project
└── FaststartTool/
    ├── FaststartToolApp.swift    # App entry point
    ├── ContentView.swift         # UI — drop zone, status, actions
    ├── FaststartEngine.swift     # Core logic — ffprobe check, ffmpeg fix
    └── Resources/
        ├── ffmpeg               # (created by setup script)
        └── ffprobe              # (created by setup script)
```

## How It Works Under the Hood

### Checking (ffprobe)
```bash
ffprobe -v debug input.mp4 2>&1 | grep seeks
```
- `seeks: 0` on the "Before" line → faststart is applied
- `seeks: 1` → moov atom is at the end, needs fixing

### Fixing (ffmpeg)
```bash
ffmpeg -i input.mp4 -c copy -movflags +faststart -y output_faststart.mp4
```
- `-c copy` = stream copy, no re-encoding (fast!)
- `-movflags +faststart` = move moov atom to front
- Output file gets `_faststart` suffix

### Verification
After fixing, the app automatically re-runs the ffprobe check on the output file to confirm `seeks: 0`.

## Requirements

- macOS 13.0 (Ventura) or later
- Xcode 15+ (for building)
- No ffmpeg installation needed if you run the setup script

## Supported Formats

- `.mp4`
- `.mov`
- `.m4v`

## Troubleshooting

**"ffmpeg not found"** — Run `setup_ffmpeg.sh` or install via `brew install ffmpeg`

**"Operation not permitted"** — The app may need access to the folder containing your video. Go to System Preferences → Privacy & Security → Files and Folders.

**Quarantine warning** — If macOS blocks the bundled ffmpeg binary:
```bash
xattr -dr com.apple.quarantine FaststartTool.app/Contents/Resources/ffmpeg
xattr -dr com.apple.quarantine FaststartTool.app/Contents/Resources/ffprobe
```

## License

The app code is provided as-is. FFmpeg binaries are licensed under LGPL/GPL — see [ffmpeg.org/legal.html](https://ffmpeg.org/legal.html).
