import Foundation
import ServiceManagement
import SwiftUI

enum MenuBarStyle: String {
    case compact, expanded
}

/// Look of the expanded menu bar clock.
enum ClockStyle: String {
    case filled   // solid pill with the time knocked out
    case outline  // white border + white time
}

extension Color {
    static let accentRed = Color(red: 0.93, green: 0.37, blue: 0.37)
}

@MainActor
final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var presets: [Int] {
        didSet { defaults.set(presets, forKey: "presets") }
    }
    @Published var volume: Double {
        didSet { defaults.set(volume, forKey: "volume") }
    }
    @Published var autoMute: Bool {
        didSet { defaults.set(autoMute, forKey: "autoMute") }
    }
    @Published var menuBarStyle: MenuBarStyle {
        didSet { defaults.set(menuBarStyle.rawValue, forKey: "menuBarStyle") }
    }
    @Published var clockStyle: ClockStyle {
        didSet { defaults.set(clockStyle.rawValue, forKey: "clockStyle") }
    }
    @Published var lastMinutes: Int {
        didSet { defaults.set(lastMinutes, forKey: "lastMinutes") }
    }
    @Published var launchAtLogin: Bool {
        didSet { applyLaunchAtLogin() }
    }
    private var revertingLogin = false

    init() {
        defaults.register(defaults: [
            "presets": [5, 10, 25],
            "volume": 0.5,
            "autoMute": true,
            "menuBarStyle": MenuBarStyle.expanded.rawValue,
            "clockStyle": ClockStyle.filled.rawValue,
            "lastMinutes": 25,
        ])
        let stored = (defaults.array(forKey: "presets") as? [Int]) ?? [5, 10, 25]
        presets = stored.count == 3 ? stored : [5, 10, 25]
        volume = defaults.double(forKey: "volume")
        autoMute = defaults.bool(forKey: "autoMute")
        menuBarStyle = MenuBarStyle(rawValue: defaults.string(forKey: "menuBarStyle") ?? "") ?? .expanded
        clockStyle = ClockStyle(rawValue: defaults.string(forKey: "clockStyle") ?? "") ?? .filled
        lastMinutes = defaults.integer(forKey: "lastMinutes")
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func applyLaunchAtLogin() {
        guard !revertingLogin else { return }
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Launch at login failed: \(error)")
            revertingLogin = true
            launchAtLogin = SMAppService.mainApp.status == .enabled
            revertingLogin = false
        }
    }
}
