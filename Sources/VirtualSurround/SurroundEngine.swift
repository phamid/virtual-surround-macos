import AVFoundation
import Foundation

/// A virtual-surround upmix engine built on AVAudioEngine + AVAudioEnvironmentNode.
///
/// AVAudioEnvironmentNode only spatialises MONO sources, so a stereo (or
/// multichannel) file is de-interleaved into one positioned mono "virtual
/// speaker" per channel and rendered with HRTF. The listener sits at the
/// origin facing -Z; +X is right, +Y is up.
final class SurroundEngine {
    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private var sources: [AVAudioPlayerNode] = []
    private var buffers: [AVAudioPCMBuffer] = []
    private(set) var isPlaying = false
    private(set) var channelCount: Int = 0
    private(set) var sampleRate: Double = 0

    /// 0...1 — how far the virtual speakers are spread from the listener.
    var immersion: Float = 0.6

    private func attachEnvironment() {
        engine.attach(environment)
        // Highest-quality HRTF renderer available on this system.
        environment.renderingAlgorithm = .HRTFHQ
        environment.listenerPosition = AVAudio3DPoint(x: 0, y: 0, z: 0)
        engine.connect(environment, to: engine.mainMixerNode,
                       format: environment.outputFormat(forBus: 0))
    }

    /// Load a file and prepare positioned mono sources. Returns channel count.
    func load(url: URL) throws -> Int {
        stop()
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        channelCount = Int(format.channelCount)
        sampleRate = format.sampleRate

        let frameCount = AVAudioFrameCount(file.length)
        guard frameCount > 0 else {
            throw NSError(domain: "SurroundEngine", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Empty audio file"])
        }

        let stereo = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        try file.read(into: stereo)

        // De-interleave into one mono buffer per channel.
        buffers.removeAll()
        sources.removeAll()
        let monoFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        for ch in 0..<channelCount {
            let mono = AVAudioPCMBuffer(pcmFormat: monoFormat, frameCapacity: frameCount)!
            if let src = stereo.floatChannelData, let dst = mono.floatChannelData {
                for i in 0..<Int(frameCount) { dst[0][i] = src[ch][i] }
            }
            buffers.append(mono)

            let node = AVAudioPlayerNode()
            node.position = positionForChannel(ch: ch, total: channelCount)
            node.renderingAlgorithm = .HRTFHQ
            engine.attach(node)
            engine.connect(node, to: environment, format: monoFormat)
            sources.append(node)
        }

        try engine.start()
        return channelCount
    }

    /// Map a channel index to a 3D position for a standard speaker layout.
    private func positionForChannel(ch: Int, total: Int) -> AVAudio3DPoint {
        let d: Float = 1.0 + immersion * 1.5   // metres
        let h: Float = immersion * 1.0         // height offset
        switch total {
        case 1:
            return AVAudio3DPoint(x: 0, y: 0, z: -d)
        case 2: // stereo -> front left / front right
            return ch == 0 ? AVAudio3DPoint(x: -d, y: 0, z: -d)
                          : AVAudio3DPoint(x:  d, y: 0, z: -d)
        case 6: // 5.1: L R C LFE LS RS
            let table: [(Float, Float, Float)] = [
                (-d, 0, -d), (d, 0, -d), (0, 0, -d), (0, -h, -d * 0.2), (-d, 0, d), (d, 0, d)
            ]
            let t = table[min(ch, 5)]
            return AVAudio3DPoint(x: t.0, y: t.1, z: t.2)
        case 8: // 7.1: L R C LFE LS RS LB RB
            let table: [(Float, Float, Float)] = [
                (-d, 0, -d), (d, 0, -d), (0, 0, -d), (0, -h, -d * 0.2), (-d, 0, d), (d, 0, d), (-d, h, d), (d, h, d)
            ]
            let t = table[min(ch, 7)]
            return AVAudio3DPoint(x: t.0, y: t.1, z: t.2)
        default:
            // Generic: spread channels around a ring, alternating front/back.
            let angle = Float(ch) / Float(total) * 2 * .pi
            return AVAudio3DPoint(x: sin(angle) * d,
                                 y: (ch % 2 == 0 ? h : -h) * 0.5,
                                 z: -cos(angle) * d)
        }
    }

    /// Re-position all loaded sources for a new immersion value (live update).
    func setImmersion(_ value: Float) {
        immersion = value
        guard channelCount > 0, !sources.isEmpty else { return }
        for (i, node) in sources.enumerated() {
            node.position = positionForChannel(ch: i, total: channelCount)
        }
    }

    func play() {
        guard !buffers.isEmpty else { return }
        for (node, buffer) in zip(sources, buffers) {
            node.scheduleBuffer(buffer, at: nil, completionHandler: nil)
            node.play()
        }
        isPlaying = true
    }

    func stop() {
        for node in sources { node.stop() }
        sources.removeAll()
        buffers.removeAll()
        isPlaying = false
        engine.reset()
        attachEnvironment()
    }

    init() {
        attachEnvironment()
    }
}