import AVFoundation

/// Digital-watch style alarm: bursts of four short, high piezo-like beeps.
/// The sound is generated in code; the audio engine only runs while it plays.
@MainActor
final class AlarmPlayer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private lazy var cycle: AVAudioPCMBuffer = Self.makeCycle(format: format)
    private var muteTimer: Timer?
    private var previewing = false

    /// True while the looping alarm is audible.
    private(set) var isPlaying = false

    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func start(volume: Double, autoMute: Bool) {
        stop()
        guard startEngine() else { return }
        player.volume = Float(volume)
        player.scheduleBuffer(cycle, at: nil, options: .loops)
        player.play()
        isPlaying = true

        if autoMute {
            let m = Timer(timeInterval: 5, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
            }
            RunLoop.main.add(m, forMode: .common)
            muteTimer = m
        }
    }

    /// Plays one burst at the given volume (used by the settings slider).
    func preview(volume: Double) {
        guard !isPlaying else { return }
        player.stop()
        guard startEngine() else { return }
        previewing = true
        player.volume = Float(volume)
        player.scheduleBuffer(cycle, at: nil, options: [],
                              completionCallbackType: .dataPlayedBack) { [weak self] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, self.previewing, !self.isPlaying else { return }
                    self.previewing = false
                    self.player.stop()
                    self.engine.stop()
                }
            }
        }
        player.play()
    }

    func stop() {
        muteTimer?.invalidate()
        muteTimer = nil
        previewing = false
        isPlaying = false
        player.stop()
        engine.stop()
    }

    private func startEngine() -> Bool {
        if engine.isRunning { return true }
        do {
            try engine.start()
            return true
        } catch {
            NSLog("Alarm audio failed to start: \(error)")
            return false
        }
    }

    /// One second of sound: 4 beeps (70 ms on, 50 ms off), then silence.
    private static func makeCycle(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let rate = format.sampleRate
        let frames = AVAudioFrameCount(rate * 1.0)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let out = buffer.floatChannelData![0]

        let frequency = 4_096.0    // classic piezo buzzer pitch
        let beepLength = 0.070
        let gap = 0.050
        let beeps = 4
        let fade = 0.002           // short ramps avoid clicks
        let amplitude: Float = 0.3

        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let slot = beepLength + gap
            let index = Int(t / slot)
            let local = t - Double(index) * slot
            guard index < beeps, local < beepLength else {
                out[i] = 0
                continue
            }
            // Square-ish tone (fundamental + odd harmonics) for that buzzy piezo edge.
            let phase = 2 * Double.pi * frequency * t
            let wave = sin(phase) + sin(3 * phase) / 3 + sin(5 * phase) / 5
            let envelope = min(1, local / fade, (beepLength - local) / fade)
            out[i] = Float(wave * 0.8 * envelope) * amplitude
        }
        return buffer
    }
}
