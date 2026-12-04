import AppKit

/// Plays a repeating chime until stopped, optionally muting itself after 5 seconds.
@MainActor
final class AlarmPlayer {
    private let sound = NSSound(contentsOfFile: "/System/Library/Sounds/Glass.aiff", byReference: true)
    private var repeatTimer: Timer?
    private var muteTimer: Timer?

    func start(volume: Double, autoMute: Bool) {
        stop()
        playOnce(volume: volume)
        let r = Timer(timeInterval: 1.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.playOnce(volume: volume) }
        }
        RunLoop.main.add(r, forMode: .common)
        repeatTimer = r

        if autoMute {
            let m = Timer(timeInterval: 5, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
            }
            RunLoop.main.add(m, forMode: .common)
            muteTimer = m
        }
    }

    var isPlaying: Bool { repeatTimer != nil }

    func preview(volume: Double) {
        guard repeatTimer == nil else { return }
        playOnce(volume: volume)
    }

    func stop() {
        repeatTimer?.invalidate(); repeatTimer = nil
        muteTimer?.invalidate(); muteTimer = nil
        sound?.stop()
    }

    private func playOnce(volume: Double) {
        guard let sound else { NSSound.beep(); return }
        sound.stop()
        sound.volume = Float(volume)
        sound.play()
    }
}
