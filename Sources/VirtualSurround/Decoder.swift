import Foundation

enum DecoderError: LocalizedError {
    case ffmpegNotFound
    case decodeFailed(String)

    var errorDescription: String? {
        switch self {
        case .ffmpegNotFound:
            return "ffmpeg not found. Install it with: brew install ffmpeg"
        case .decodeFailed(let msg):
            return "Decode failed: \(msg)"
        }
    }
}

/// Locates ffmpeg and decodes the first audio stream of any container
/// (DTS, DTS:X, E-AC-3/Atmos, TrueHD/Atmos, MKV, …) to a PCM WAV that
/// AVAudioFile can read. This is the decode front-end for the surround upmix.
struct Decoder {
    static func findFFmpeg() -> String? {
        let fm = FileManager.default
        for candidate in ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg", "/usr/bin/ffmpeg"]
        where fm.fileExists(atPath: candidate) {
            return candidate
        }
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
        for dir in path.split(separator: ":") {
            let candidate = "\(dir)/ffmpeg"
            if fm.fileExists(atPath: candidate) { return candidate }
        }
        return nil
    }

    static func transcodeToWAV(_ url: URL) throws -> URL {
        guard let ffmpeg = findFFmpeg() else { throw DecoderError.ffmpegNotFound }

        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("vs-\(UUID().uuidString).wav")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: ffmpeg)
        proc.arguments = [
            "-hide_banner", "-loglevel", "error", "-y",
            "-i", url.path,
            "-map", "0:a:0", "-vn",
            "-c:a", "pcm_s16le",
            out.path,
        ]
        let errPipe = Pipe()
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            throw DecoderError.decodeFailed("could not launch ffmpeg")
        }
        proc.waitUntilExit()

        if proc.terminationStatus != 0 {
            let data = errPipe.fileHandleForReading.readDataToEndOfFile()
            let msg = String(data: data, encoding: .utf8) ?? "unknown error"
            throw DecoderError.decodeFailed(msg.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        guard fm().fileExists(atPath: out.path) else {
            throw DecoderError.decodeFailed("ffmpeg produced no output")
        }
        return out
    }

    private static func fm() -> FileManager { FileManager.default }
}