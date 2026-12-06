import AppKit
import SwiftUI
import Combine
import UserNotifications

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    let settings = AppSettings()
    private(set) lazy var timer = TimerModel(minutes: settings.lastMinutes)
    private let alarm = AlarmPlayer()
    private(set) lazy var entry = MinuteEntry(timer: timer)

    private var statusItem: NSStatusItem!
    private var popover: PopoverController!
    private var settingsWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()
    private var lastIconKey = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
        }

        popover = PopoverController(rootView: AnyView(PopoverView(
            timer: timer,
            settings: settings,
            entry: entry,
            openSettings: { [weak self] in self?.openSettings() },
            quit: { NSApp.terminate(nil) }
        )))
        popover.onVisibilityChange = { [weak self] visible in
            self?.timer.isLive = visible
            if !visible { self?.entry.clear() }
        }
        popover.onKeyDown = { [weak self] event in self?.entry.handle(event) ?? false }

        // Keep the menu bar icon in sync.
        Publishers.Merge3(
            timer.$remaining.map { _ in () },
            timer.$phase.map { _ in () },
            settings.objectWillChange.map { _ in () }
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] in self?.refreshIcon() }
        .store(in: &cancellables)

        timer.$phase
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] phase in self?.phaseChanged(phase) }
            .store(in: &cancellables)

        timer.$duration
            .removeDuplicates()
            .sink { [weak self] d in self?.settings.lastMinutes = Int(d / 60) }
            .store(in: &cancellables)

        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }

        refreshIcon(force: true)
    }

    // MARK: - Status item

    @objc private func statusItemClicked() {
        guard let button = statusItem.button else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            popover.close()
            showMenu()
            return
        }
        if timer.phase == .ringing {
            timer.dismissAlarm()
        }
        popover.toggle(from: button)
    }

    private func showMenu() {
        let menu = NSMenu()
        switch timer.phase {
        case .idle:
            menu.addItem(withTitle: "start", action: #selector(menuStartStop), keyEquivalent: "").target = self
        case .running:
            menu.addItem(withTitle: "stop", action: #selector(menuStartStop), keyEquivalent: "").target = self
        case .paused:
            menu.addItem(withTitle: "resume", action: #selector(menuStartStop), keyEquivalent: "").target = self
            menu.addItem(withTitle: "reset", action: #selector(menuReset), keyEquivalent: "").target = self
        case .ringing:
            menu.addItem(withTitle: "reset", action: #selector(menuReset), keyEquivalent: "").target = self
        }
        menu.addItem(withTitle: "settings…", action: #selector(menuSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "quit pomodoro", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuStartStop() { timer.startOrStop() }
    @objc private func menuReset() { timer.stop() }
    @objc private func menuSettings() { openSettings() }

    private func refreshIcon(force: Bool = false) {
        guard let button = statusItem?.button else { return }
        let phase = timer.phase
        let dim: Bool = {
            switch phase {
            case .idle: return true
            case .running: return false
            case .paused: return true
            case .ringing: return alarm.isPlaying && Int(Date().timeIntervalSinceReferenceDate * 2) % 2 == 0
            }
        }()
        let alpha: CGFloat = dim ? 0.55 : 1

        switch settings.menuBarStyle {
        case .expanded:
            let text = timer.displayText
            let style = settings.clockStyle
            // The outline clock stays fully white; it only blinks when time is up.
            let a: CGFloat = style == .outline ? (phase == .ringing ? alpha : 1) : alpha
            let key = "e|\(text)|\(style)|\(a)"
            guard force || key != lastIconKey else { return }
            lastIconKey = key
            button.image = style == .outline
                ? StatusIcon.outlinePill(text: text, alpha: a)
                : StatusIcon.pill(text: text, alpha: a)
        case .compact:
            // Quantise so the image only redraws when the pie visibly changes.
            let steps = 120.0
            let p = (timer.progress * steps).rounded(.up) / steps
            let key = "c|\(p)|\(phase)|\(alpha)"
            guard force || key != lastIconKey else { return }
            lastIconKey = key
            button.image = StatusIcon.ring(progress: p, idle: phase == .idle, alpha: alpha)
        }
        button.toolTip = "pomodoro — \(timer.displayText)"
    }

    // MARK: - Alarm

    private var blinkTimer: Timer?

    private func phaseChanged(_ phase: TimerPhase) {
        if phase == .ringing {
            alarm.start(volume: settings.volume, autoMute: settings.autoMute)
            postNotification()
            // Blink the icon only while the alarm is audible.
            let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] timer in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if !self.alarm.isPlaying {
                        timer.invalidate()
                        self.blinkTimer = nil
                    }
                    self.refreshIcon()
                }
            }
            RunLoop.main.add(t, forMode: .common)
            blinkTimer = t
        } else {
            alarm.stop()
            blinkTimer?.invalidate()
            blinkTimer = nil
        }
        refreshIcon(force: true)
    }

    private func postNotification() {
        let content = UNMutableNotificationContent()
        content.title = "time's up"
        let m = timer.selectedMinutes
        content.body = "your \(m)-minute timer is done."
        let request = UNNotificationRequest(identifier: "pomodoro.done", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        Task { @MainActor in self.timer.dismissAlarm() }
        completionHandler()
    }

    // MARK: - Settings window

    private func openSettings() {
        popover.close()
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView(
                settings: settings,
                previewVolume: { [weak self] v in self?.alarm.preview(volume: v) }
            ))
            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.title = "pomodoro settings"
            window.appearance = NSAppearance(named: .darkAqua)
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
