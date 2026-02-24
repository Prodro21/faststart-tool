import Foundation
import Combine
import AppKit

/// Represents the faststart status of a video file
enum FaststartStatus: Equatable {
    case unknown
    case checking
    case applied          // seeks: 0 — ready to go
    case notApplied       // seeks: 1 — needs fixing
    case fixing
    case fixed(URL)       // Successfully fixed, with output URL
    case error(String)
    
    static func == (lhs: FaststartStatus, rhs: FaststartStatus) -> Bool {
        switch (lhs, rhs) {
        case (.unknown, .unknown),
             (.checking, .checking),
             (.applied, .applied),
             (.notApplied, .notApplied),
             (.fixing, .fixing):
            return true
        case (.fixed(let a), .fixed(let b)):
            return a == b
        case (.error(let a), .error(let b)):
            return a == b
        default:
            return false
        }
    }
}

/// Handles all ffmpeg/ffprobe interactions
class FaststartEngine: ObservableObject {
    @Published var status: FaststartStatus = .unknown
    @Published var inputURL: URL?
    @Published var outputURL: URL?
    @Published var rawOutput: String = ""
    @Published var progress: String = ""
    private var originalSeeks: Int?
    
    /// Path to bundled ffmpeg binary
    private var ffmpegPath: String {
        Bundle.main.path(forResource: "ffmpeg", ofType: nil) ?? "/usr/local/bin/ffmpeg"
    }
    
    /// Path to bundled ffprobe binary
    private var ffprobePath: String {
        Bundle.main.path(forResource: "ffprobe", ofType: nil) ?? "/usr/local/bin/ffprobe"
    }
    
    /// Check if the bundled binaries exist; fall back to system PATH
    var hasBundledBinaries: Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: Bundle.main.path(forResource: "ffmpeg", ofType: nil) ?? "") &&
               fm.fileExists(atPath: Bundle.main.path(forResource: "ffprobe", ofType: nil) ?? "")
    }
    
    /// Resolve ffmpeg path: bundled first, then system
    private func resolveFFmpeg() -> String {
        if let bundled = Bundle.main.path(forResource: "ffmpeg", ofType: nil),
           FileManager.default.fileExists(atPath: bundled) {
            return bundled
        }
        // Try common system locations
        for path in ["/usr/local/bin/ffmpeg", "/opt/homebrew/bin/ffmpeg"] {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        return "ffmpeg" // Hope it's in PATH
    }
    
    /// Resolve ffprobe path: bundled first, then system
    private func resolveFFprobe() -> String {
        if let bundled = Bundle.main.path(forResource: "ffprobe", ofType: nil),
           FileManager.default.fileExists(atPath: bundled) {
            return bundled
        }
        for path in ["/usr/local/bin/ffprobe", "/opt/homebrew/bin/ffprobe"] {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        return "ffprobe"
    }
    
    // MARK: - Helpers

    /// Extract the seeks value from a line containing "seeks:N" or "seeks: N"
    private func extractSeeks(from line: String) -> Int? {
        if let range = line.range(of: #"seeks:\s*(\d+)"#, options: .regularExpression) {
            let match = line[range]
            let digits = match.drop(while: { !$0.isNumber }).prefix(while: { $0.isNumber })
            return Int(digits)
        }
        return nil
    }

    /// Get the seeks value from the "Before" line (the authoritative one)
    private func getBeforeSeeks(from seeksLines: [String]) -> Int? {
        if let beforeLine = seeksLines.first(where: { $0.contains("Before avformat_find_stream_info") }) {
            return extractSeeks(from: beforeLine)
        }
        // Fallback: use first line with seeks
        if let firstLine = seeksLines.first {
            return extractSeeks(from: firstLine)
        }
        return nil
    }

    // MARK: - Check Faststart
    
    func checkFaststart(for url: URL) {
        inputURL = url
        status = .checking
        rawOutput = ""
        progress = "Checking faststart status..."
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            
            let ffprobe = self.resolveFFprobe()
            let process = Process()
            process.executableURL = URL(fileURLWithPath: ffprobe)
            process.arguments = ["-v", "debug", url.path]
            
            let pipe = Pipe()
            let errorPipe = Pipe()
            process.standardOutput = pipe
            process.standardError = errorPipe  // ffprobe outputs to stderr
            
            do {
                try process.run()
                process.waitUntilExit()
                
                // ffprobe debug output goes to stderr
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: errorData, encoding: .utf8) ?? ""
                
                // Filter for 'seeks' lines
                let seeksLines = output.components(separatedBy: "\n")
                    .filter { $0.contains("seeks:") }
                
                let filteredOutput = seeksLines.joined(separator: "\n")
                
                DispatchQueue.main.async {
                    let seeks = self.getBeforeSeeks(from: seeksLines)

                    if let seeks = seeks {
                        self.originalSeeks = seeks
                        let meaning = seeks == 0 ? "faststart applied" : "faststart needed"
                        self.rawOutput = "seeks: \(seeks) — \(meaning)"

                        if seeks == 0 {
                            self.status = .applied
                            self.progress = "Faststart already applied — ready for MT!"
                        } else {
                            self.status = .notApplied
                            self.progress = "Faststart not applied — needs fixing"
                        }
                    } else if seeksLines.isEmpty {
                        self.status = .error("Could not determine faststart status from output")
                        self.progress = "Unable to determine status"
                    } else {
                        self.status = .error("Could not parse seeks value from output")
                        self.progress = "Unable to determine status"
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.status = .error("Failed to run ffprobe: \(error.localizedDescription)")
                    self.progress = "Error running ffprobe"
                    self.rawOutput = error.localizedDescription
                }
            }
        }
    }
    
    // MARK: - Apply Faststart
    
    func applyFaststart() {
        guard let inputURL = inputURL else { return }
        
        status = .fixing
        progress = "Applying faststart..."
        rawOutput = ""
        
        // Generate output filename
        let dir = inputURL.deletingLastPathComponent()
        let name = inputURL.deletingPathExtension().lastPathComponent
        let ext = inputURL.pathExtension
        let outputURL = dir.appendingPathComponent("\(name)_faststart.\(ext)")
        self.outputURL = outputURL
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            
            let ffmpeg = self.resolveFFmpeg()
            let process = Process()
            process.executableURL = URL(fileURLWithPath: ffmpeg)
            process.arguments = [
                "-i", inputURL.path,
                "-c", "copy",
                "-movflags", "+faststart",
                "-y",  // Overwrite if exists
                outputURL.path
            ]
            
            let pipe = Pipe()
            let errorPipe = Pipe()
            process.standardOutput = pipe
            process.standardError = errorPipe
            
            // Read progress from stderr in real time
            errorPipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                if let str = String(data: data, encoding: .utf8), !str.isEmpty {
                    // Parse ffmpeg progress output
                    let lines = str.components(separatedBy: "\r")
                    if let last = lines.last(where: { $0.contains("time=") || $0.contains("size=") }) {
                        DispatchQueue.main.async {
                            self.progress = last.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }
                }
            }
            
            do {
                try process.run()
                process.waitUntilExit()
                
                errorPipe.fileHandleForReading.readabilityHandler = nil
                
                if process.terminationStatus == 0 {
                    // Verify the output file
                    DispatchQueue.main.async {
                        self.progress = "Verifying output..."
                    }
                    
                    // Quick verify by checking the new file
                    let verifyProcess = Process()
                    verifyProcess.executableURL = URL(fileURLWithPath: self.resolveFFprobe())
                    verifyProcess.arguments = ["-v", "debug", outputURL.path]
                    
                    let verifyPipe = Pipe()
                    verifyProcess.standardOutput = Pipe()
                    verifyProcess.standardError = verifyPipe
                    
                    try verifyProcess.run()
                    verifyProcess.waitUntilExit()
                    
                    let verifyData = verifyPipe.fileHandleForReading.readDataToEndOfFile()
                    let verifyOutput = String(data: verifyData, encoding: .utf8) ?? ""
                    let verifyLines = verifyOutput.components(separatedBy: "\n")
                        .filter { $0.contains("seeks:") }
                    
                    DispatchQueue.main.async {
                        let fixedSeeks = self.getBeforeSeeks(from: verifyLines)
                        let verified = fixedSeeks == 0

                        if verified {
                            self.rawOutput = "Seeks: 0 — Faststart Detected"
                        } else if let fixed = fixedSeeks {
                            self.rawOutput = "Seeks: \(fixed) — Faststart Not Detected"
                        }

                        if verified {
                            self.status = .fixed(outputURL)
                            self.progress = "Faststart applied and verified!"
                        } else {
                            self.status = .fixed(outputURL)
                            self.progress = "File created (verify manually if needed)"
                        }
                    }
                } else {
                    let errData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                    let errStr = String(data: errData, encoding: .utf8) ?? "Unknown error"
                    DispatchQueue.main.async {
                        self.status = .error("ffmpeg exited with code \(process.terminationStatus)")
                        self.rawOutput = errStr
                        self.progress = "Failed to apply faststart"
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.status = .error("Failed to run ffmpeg: \(error.localizedDescription)")
                    self.progress = "Error"
                    self.rawOutput = error.localizedDescription
                }
            }
        }
    }
    
    // MARK: - Reveal in Finder
    
    func revealInFinder() {
        guard let url = outputURL else { return }
        NSWorkspace.shared.selectFile(url.path, inFileViewerRootedAtPath: url.deletingLastPathComponent().path)
    }
    
    // MARK: - Reset
    
    func reset() {
        status = .unknown
        inputURL = nil
        outputURL = nil
        rawOutput = ""
        progress = ""
        originalSeeks = nil
    }
}
