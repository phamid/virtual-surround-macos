import SwiftUI
import AppKit
import UniformTypeIdentifiers

final class AudioModel: ObservableObject {
    @Published var status = "No file loaded"
    @Published var isPlaying = false
    @Published var channelCount = 0
    @Published var immersion = 0.6

    private let engine = SurroundEngine()

    func load(_ url: URL) {
        do {
            engine.immersion = Float(immersion)
            channelCount = try engine.load(url: url)
            isPlaying = false
            status = "Loaded \(url.lastPathComponent) — \(channelCount) ch @ \(Int(engine.sampleRate)) Hz"
        } catch {
            // The native decoder could not read this source (e.g. a DTS /
            // Dolby Atmos / TrueHD container). Fall back to ffmpeg, which
            // decodes the first audio stream to PCM WAV, then load that.
            do {
                status = "Decoding via ffmpeg…"
                let wav = try Decoder.transcodeToWAV(url)
                engine.immersion = Float(immersion)
                channelCount = try engine.load(url: wav)
                isPlaying = false
                status = "Loaded \(url.lastPathComponent) — \(channelCount) ch @ \(Int(engine.sampleRate)) Hz (ffmpeg)"
                try? FileManager.default.removeItem(at: wav)
            } catch {
                channelCount = 0
                isPlaying = false
                status = "Load failed: \(error.localizedDescription)"
            }
        }
    }

    func play() {
        guard channelCount > 0 else { return }
        engine.immersion = Float(immersion)
        engine.play()
        isPlaying = engine.isPlaying
        status = isPlaying ? "Playing — virtual surround" : "Nothing to play"
    }

    func stop() {
        engine.stop()
        isPlaying = false
        status = "Stopped"
    }

    func setImmersion(_ value: Double) {
        immersion = value
        engine.setImmersion(Float(value))
    }
}

struct ContentView: View {
    @StateObject private var model = AudioModel()

    var body: some View {
        VStack(spacing: 18) {
            Text("Virtual Surround Upmix")
                .font(.title2.bold())
            Text(model.status)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button("Open Audio…") { openFile() }
                    .keyboardShortcut("o", modifiers: .command)
                Button(model.isPlaying ? "Stop" : "Play") {
                    if model.isPlaying { model.stop() } else { model.play() }
                }
                .keyboardShortcut("p", modifiers: .command)
                .disabled(model.channelCount == 0 && !model.isPlaying)
            }
            .buttonStyle(.borderedProminent)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Immersion")
                    Spacer()
                    Text("\(Int(model.immersion * 100))%")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Slider(
                    value: Binding(get: { model.immersion }, set: { model.setImmersion($0) }),
                    in: 0...1
                )
                Text("Spread of the virtual speaker ring around the listener. Repositions live; reload a file to re-derive positions from a new layout.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 360)
    }

    private func openFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio, .movie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            model.load(url)
        }
    }
}