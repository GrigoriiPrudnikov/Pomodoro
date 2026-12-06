import AppKit

/// Lets the user type minutes on the keyboard while the popover is open.
/// Typing "4" "5" sets 45:00. A pause of 1.5 s starts a new number.
@MainActor
final class MinuteEntry: ObservableObject {
    /// Digits typed so far; non-empty while the user is typing.
    @Published private(set) var buffer = ""

    private let timer: TimerModel
    private var resetWork: DispatchWorkItem?

    init(timer: TimerModel) {
        self.timer = timer
    }

    var isTyping: Bool { !buffer.isEmpty }

    /// Returns true when the key was handled.
    func handle(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection([.command, .control, .option])
        guard mods.isEmpty else { return false }

        switch event.keyCode {
        case 51, 117: // delete, forward delete
            guard isTyping else { return false }
            buffer.removeLast()
            if let m = Int(buffer) { apply(m) }
            scheduleReset()
            return true
        case 36, 76: // return, keypad enter
            clear()
            if timer.phase != .running {
                timer.start()
            }
            return true
        default:
            break
        }

        guard let ch = event.charactersIgnoringModifiers, ch.count == 1,
              let digit = ch.first, digit.isASCII, digit.isNumber else { return false }

        var candidate = buffer + String(digit)
        if candidate.count > 3 || (Int(candidate) ?? 0) > TimerModel.maxMinutes {
            candidate = String(digit) // start a new number
        }
        if candidate == "0" {
            buffer = ""
            return true // a lone 0 is not a valid length
        }
        buffer = candidate
        apply(Int(candidate) ?? 1)
        scheduleReset()
        return true
    }

    func clear() {
        resetWork?.cancel()
        resetWork = nil
        if isTyping { buffer = "" }
    }

    private func apply(_ minutes: Int) {
        timer.setMinutes(minutes)
    }

    private func scheduleReset() {
        resetWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.clear() }
        }
        resetWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }
}
