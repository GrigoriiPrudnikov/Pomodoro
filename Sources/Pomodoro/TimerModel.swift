import Foundation
import Combine

enum TimerPhase: Equatable {
    case idle, running, paused, ringing
}

func formatTime(_ t: TimeInterval) -> String {
    let s = max(0, Int(ceil(t - 0.0001)))
    return String(format: "%02d:%02d", s / 60, s % 60)
}

@MainActor
final class TimerModel: ObservableObject {
    static let maxMinutes = 120

    @Published private(set) var phase: TimerPhase = .idle
    /// The selected length of a session, in seconds.
    @Published private(set) var duration: TimeInterval
    /// Time left, in seconds. Updated ~10x per second while running.
    @Published private(set) var remaining: TimeInterval

    /// True while the popover is on screen. Then the timer ticks 10x/s so the ruler
    /// marker glides; otherwise it wakes only once per second, when the shown time changes.
    @Published var isLive = false {
        didSet { if isLive != oldValue, phase == .running { startTicker() } }
    }

    private var endDate: Date?
    private var ticker: Timer?

    init(minutes: Int) {
        let m = min(max(minutes, 1), Self.maxMinutes)
        duration = TimeInterval(m * 60)
        remaining = TimeInterval(m * 60)
    }

    var isActive: Bool { phase == .running || phase == .paused }
    var displayText: String { formatTime(remaining) }
    var selectedMinutes: Int { Int(duration / 60) }

    /// Remaining fraction of the session (1 = full, 0 = done).
    var progress: Double { duration > 0 ? remaining / duration : 0 }

    // MARK: - Actions

    /// Sets the time from a preset or the ruler. While running it keeps running with the new time.
    func setMinutes(_ minutes: Int) {
        let m = min(max(minutes, 1), Self.maxMinutes)
        duration = TimeInterval(m * 60)
        remaining = duration
        switch phase {
        case .running:
            endDate = Date().addingTimeInterval(remaining)
        case .ringing:
            phase = .idle
        case .idle, .paused:
            break
        }
    }

    func start() {
        if phase == .ringing || phase == .idle { remaining = duration }
        guard remaining > 0 else { return }
        endDate = Date().addingTimeInterval(remaining)
        phase = .running
        startTicker()
    }

    func stop() {
        stopTicker()
        endDate = nil
        remaining = duration
        phase = .idle
    }

    /// Main button: idle → start, running → pause ("stop"), paused → resume, ringing → reset.
    func startOrStop() {
        switch phase {
        case .idle, .paused: start()
        case .running: pause()
        case .ringing: stop()
        }
    }

    func pause() {
        guard phase == .running else { return }
        if let end = endDate { remaining = max(0, end.timeIntervalSinceNow) }
        stopTicker()
        endDate = nil
        phase = .paused
    }

    func togglePause() {
        switch phase {
        case .running:
            pause()
        case .paused, .idle:
            start()
        case .ringing:
            stop()
        }
    }

    func dismissAlarm() {
        if phase == .ringing { stop() }
    }

    // MARK: - Ticking

    private func startTicker() {
        stopTicker()
        if isLive {
            let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            t.tolerance = 0.02
            RunLoop.main.add(t, forMode: .common)
            ticker = t
        } else {
            scheduleNextSecond()
        }
    }

    /// One-shot timer that fires right after the displayed second changes.
    private func scheduleNextSecond() {
        guard let end = endDate else { return }
        let left = end.timeIntervalSinceNow
        var delay = left - floor(left)
        if delay < 0.005 { delay += 1 }
        let t = Timer(timeInterval: delay + 0.01, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        guard phase == .running, let end = endDate else { return }
        let left = end.timeIntervalSinceNow
        if left <= 0 {
            remaining = 0
            stopTicker()
            endDate = nil
            phase = .ringing
        } else {
            remaining = left
            if !isLive { scheduleNextSecond() }
        }
    }
}
