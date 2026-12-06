<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Pomodoro icon">
</p>

<h1 align="center">Pomodoro</h1>

<p align="center">A small, native pomodoro timer that lives in the macOS menu bar.</p>

---

## Features

- **Menu bar clock.** Shows the time left in a rounded pill. Choose between a _filled_ pill, a white _outline_ pill, or a _compact_ ring icon that empties as time passes.
- **Ruler to set the time.** Drag (or click) anywhere on the ruler to set anywhere from 1 to 120 minutes, with light trackpad feedback on every 5-minute mark.
- **Presets.** Three one-click presets (5, 10 and 25 minutes by default), editable in settings.
- **Pause and resume.** `stop` pauses the timer and shows `resume` / `reset`. You can also click the big time to pause or resume.
- **Alarm and notification.** A digital-watch style alarm (bursts of four quick beeps) plays when time is up, with adjustable volume and an option to mute it automatically after 5 seconds, plus a macOS notification.
- **Launch at login.**
- Smooth animations throughout, and no Dock icon.

### Shortcuts (while the popover is open)

| Key     | Action                |
| ------- | --------------------- |
| `0`–`9` | type minutes, e.g. `4` `5` sets 45:00 |
| `Delete` | remove the last typed digit |
| `Return` | start / resume |
| `Space` | start / stop / resume |
| `Esc`   | close the popover     |
| `⌘Q`    | quit                  |

Right-click the menu bar item for a quick menu (start/stop, settings, quit).

## Requirements

- macOS 14 Sonoma or later
- Xcode command line tools with Swift 5.9 or later (`xcode-select --install`)

## Build and install

```sh
git clone https://github.com/GrigoriiPrudnikov/pomodoro.git
cd pomodoro
./build.sh                                   # builds build/Pomodoro.app
cp -R build/Pomodoro.app /Applications/
open /Applications/Pomodoro.app
```

The app is signed ad hoc, so it runs on the Mac that built it. If you download a build made on another Mac, Gatekeeper may block it. In that case, right-click the app and choose **Open**, or remove the quarantine flag with `xattr -dr com.apple.quarantine /Applications/Pomodoro.app`.

> **Launch at login** only works when the app is in `/Applications`.

## Project layout

```
Sources/Pomodoro/
  main.swift            app entry point (menu bar only app)
  AppDelegate.swift     status item, menu, alarm and notifications, settings window
  TimerModel.swift      timer state machine (idle / running / paused / ringing)
  AppSettings.swift     preferences stored in UserDefaults, launch at login
  PopoverPanel.swift    borderless popover panel under the menu bar item
  PopoverView.swift     popover UI: ruler, presets, start/stop, big clock
  SettingsView.swift    settings window UI
  StatusIcon.swift      draws the menu bar images
  AlarmPlayer.swift     digital-watch style beeping alarm, generated in code
Resources/
  Info.plist            bundle metadata
  AppIcon.icns/.png     app icon
  make_icon.swift       script that generates the icon
build.sh                builds the .app bundle
```

### Regenerating the icon

The icon is drawn in code. After editing `Resources/make_icon.swift`, run:

```sh
swift Resources/make_icon.swift Resources
./build.sh
```

## License

[MIT](LICENSE)
