import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var engine = FaststartEngine()
    @State private var isDragTargeted = false
    
    var body: some View {
        ZStack {
            // Background
            Color(nsColor: NSColor(red: 0.047, green: 0.047, blue: 0.059, alpha: 1))
                .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 0) {
                    // Custom title bar area
                    titleBar
                    
                    // Main content
                    VStack(spacing: 24) {
                        if engine.inputURL == nil {
                            dropZone
                        } else {
                            fileCard
                            statusFlow
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 28)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
    
    // MARK: - Title Bar
    
    private var titleBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(accentGreen)
                Text("faststart tool")
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, accentGreen],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
            
            Text("Check & fix MP4 faststart for MT import")
                .font(.system(size: 12))
                .foregroundColor(textDim)
            
            if !engine.hasBundledBinaries {
                HStack(spacing: 4) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 10))
                    Text("Using system ffmpeg (bundle your own for standalone use)")
                        .font(.system(size: 10))
                }
                .foregroundColor(.orange.opacity(0.8))
                .padding(.top, 4)
            }
        }
        .padding(.top, 20)
        .padding(.bottom, 24)
    }
    
    // MARK: - Drop Zone
    
    private var dropZone: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(isDragTargeted ? accentGreen.opacity(0.05) : surfaceColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(
                                isDragTargeted ? accentGreen : borderColor,
                                style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                            )
                    )
                
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isDragTargeted ? accentGreen.opacity(0.1) : surface2Color)
                            .frame(width: 52, height: 52)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(isDragTargeted ? accentGreen : borderColor, lineWidth: 1)
                            )
                        
                        Image(systemName: "arrow.up.doc.fill")
                            .font(.system(size: 22))
                            .foregroundColor(isDragTargeted ? accentGreen : textDim)
                    }
                    
                    VStack(spacing: 4) {
                        Text("Drop your video file here")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                        Text("or click to browse — .mp4, .mov, .m4v")
                            .font(.system(size: 12))
                            .foregroundColor(textMuted)
                    }
                }
                .padding(.vertical, 48)
            }
            .onTapGesture {
                openFilePicker()
            }
            .onDrop(of: [.fileURL], isTargeted: $isDragTargeted) { providers in
                handleDrop(providers: providers)
            }
            
            // How it works
            howItWorks
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
    
    // MARK: - File Card
    
    private var fileCard: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(surface2Color)
                    .frame(width: 40, height: 40)
                
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 18))
                    .foregroundColor(textDim)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.inputURL?.lastPathComponent ?? "")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)
                
                if let url = engine.inputURL,
                   let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
                   let size = attrs[.size] as? UInt64 {
                    Text(formatFileSize(size))
                        .font(.system(size: 11))
                        .foregroundColor(textMuted)
                }
            }
            
            Spacer()
            
            Button(action: {
                withAnimation(.easeInOut(duration: 0.3)) {
                    engine.reset()
                }
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(textMuted)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.clear)
                    )
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(surfaceColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
    
    // MARK: - Status Flow
    
    private var statusFlow: some View {
        VStack(spacing: 16) {
            // Status indicator
            statusBadge
            
            // Progress text (only during active operations)
            if case .checking = engine.status {
                if !engine.progress.isEmpty {
                    Text(engine.progress)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(textDim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
            } else if case .fixing = engine.status {
                if !engine.progress.isEmpty {
                    Text(engine.progress)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(textDim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
            }
            
            // Raw output terminal
            if !engine.rawOutput.isEmpty {
                terminalBlock(engine.rawOutput)
            }
            
            // Action buttons
            actionButtons
        }
    }
    
    // MARK: - Status Badge
    
    @ViewBuilder
    private var statusBadge: some View {
        switch engine.status {
        case .checking:
            statusPill(
                icon: "magnifyingglass",
                text: "Checking...",
                color: .blue,
                spinning: true
            )
        case .applied:
            statusPill(
                icon: "checkmark.circle.fill",
                text: "Faststart Applied — Ready for MT",
                color: successGreen
            )
        case .notApplied:
            statusPill(
                icon: "exclamationmark.triangle.fill",
                text: "Faststart Not Detected",
                color: .orange
            )
        case .fixing:
            statusPill(
                icon: "gearshape.2.fill",
                text: "Applying faststart...",
                color: .blue,
                spinning: true
            )
        case .fixed:
            statusPill(
                icon: "checkmark.seal.fill",
                text: "Faststart Applied",
                color: successGreen
            )
        case .error(let msg):
            statusPill(
                icon: "xmark.circle.fill",
                text: msg,
                color: .red
            )
        case .unknown:
            EmptyView()
        }
    }
    
    private func statusPill(icon: String, text: String, color: Color, spinning: Bool = false) -> some View {
        HStack(spacing: 8) {
            if spinning {
                ProgressView()
                    .controlSize(.small)
                    .tint(color)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 13))
            }
            Text(text)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
        }
        .foregroundColor(color)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(color.opacity(0.2), lineWidth: 1)
                )
        )
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Terminal Block
    
    private func terminalBlock(_ text: String) -> some View {
        VStack(spacing: 0) {
            // Terminal header
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(borderColor).frame(width: 10, height: 10)
                    Circle().fill(borderColor).frame(width: 10, height: 10)
                    Circle().fill(borderColor).frame(width: 10, height: 10)
                }

                Spacer()

                Text("FFProbe Results")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(textDim)

                Spacer()
                
                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }) {
                    Text("Copy")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(textDim)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(borderColor, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(surface2Color)
            
            // Terminal body
            Text(text)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundColor(textDim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .textSelection(.enabled)
        }
        .background(Color(nsColor: NSColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 1)))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }
    
    // MARK: - Action Buttons
    
    @ViewBuilder
    private var actionButtons: some View {
        switch engine.status {
        case .notApplied:
            Button(action: {
                withAnimation { engine.applyFaststart() }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 13))
                    Text("Apply Faststart")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(accentGreen)
                )
            }
            .buttonStyle(.plain)
            
        case .fixed:
            HStack(spacing: 12) {
                Button(action: { engine.revealInFinder() }) {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 12))
                        Text("Show in Finder")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(surface2Color)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(borderColor, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
                
                Button(action: {
                    withAnimation { engine.reset() }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12))
                        Text("New File")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundColor(accentGreen)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(accentGreen.opacity(0.1))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(accentGreen.opacity(0.3), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }
            
        case .applied:
            Button(action: {
                withAnimation { engine.reset() }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12))
                    Text("Check Another File")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(textDim)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(surfaceColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(borderColor, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            
        case .error:
            Button(action: {
                withAnimation { engine.reset() }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12))
                    Text("Try Again")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(surfaceColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(borderColor, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            
        default:
            EmptyView()
        }
    }
    
    // MARK: - How It Works
    
    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("HOW IT WORKS")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(textDim)
                .tracking(0.5)
            
            howStep(num: "1", text: "Drop a video file — the app checks if faststart is applied.")
            howStep(num: "2", text: "If faststart is already applied (seeks: 0), you're ready for MT.")
            howStep(num: "3", text: "If not, one click to fix it — the app handles everything automatically.")
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(surfaceColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
        )
    }
    
    private func howStep(num: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(num)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(accentGreen)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(accentGreen.opacity(0.1))
                )
            
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(textDim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    
    // MARK: - File Handling
    
    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [
            UTType(filenameExtension: "mp4")!,
            UTType(filenameExtension: "mov")!,
            UTType(filenameExtension: "m4v")!,
        ]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Select a video file to check for faststart"
        
        if panel.runModal() == .OK, let url = panel.url {
            withAnimation(.easeInOut(duration: 0.3)) {
                engine.checkFaststart(for: url)
            }
        }
    }
    
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        
        provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { data, _ in
            guard let data = data as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            
            let ext = url.pathExtension.lowercased()
            guard ["mp4", "mov", "m4v"].contains(ext) else { return }
            
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.3)) {
                    engine.checkFaststart(for: url)
                }
            }
        }
        return true
    }
    
    // MARK: - Helpers
    
    private func formatFileSize(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
    
    // MARK: - Colors
    
    private let accentGreen = Color(red: 1.0, green: 0.333, blue: 0.0) // #FF5500
    private let surfaceColor = Color(nsColor: NSColor(red: 0.08, green: 0.08, blue: 0.1, alpha: 1))
    private let surface2Color = Color(nsColor: NSColor(red: 0.11, green: 0.11, blue: 0.14, alpha: 1))
    private let borderColor = Color(nsColor: NSColor(red: 0.165, green: 0.165, blue: 0.21, alpha: 1))
    private let textDim = Color(nsColor: NSColor(red: 0.53, green: 0.53, blue: 0.63, alpha: 1))
    private let textMuted = Color(nsColor: NSColor(red: 0.33, green: 0.33, blue: 0.42, alpha: 1))
    private let successGreen = Color(red: 0.2, green: 0.78, blue: 0.35)
}

#Preview {
    ContentView()
        .frame(width: 620, height: 600)
}
