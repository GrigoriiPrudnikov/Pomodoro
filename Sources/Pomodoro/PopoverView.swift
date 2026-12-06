import SwiftUI
import AppKit

struct PopoverView: View {
    @ObservedObject var timer: TimerModel
    @ObservedObject var settings: AppSettings
    @ObservedObject var entry: MinuteEntry
    var openSettings: () -> Void
    var quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RulerView(timer: timer)
                .frame(height: 22)

            HStack(spacing: 20) {
                ForEach(Array(settings.presets.enumerated()), id: \.offset) { _, minutes in
                    PresetButton(minutes: minutes, selected: timer.selectedMinutes == minutes) {
                        withAnimation(.smooth(duration: 0.35)) { timer.setMinutes(minutes) }
                    }
                }
                Spacer()
                IconButton(systemName: "ellipsis", help: "settings", action: openSettings)
                IconButton(systemName: "power", help: "quit pomodoro", action: quit)
            }
            .padding(.top, 16)

            Spacer(minLength: 0)

            HStack(alignment: .lastTextBaseline) {
                ZStack(alignment: .leading) {
                    if timer.phase == .paused {
                        HStack(spacing: 2) {
                            TextButton(title: "resume") {
                                withAnimation(.smooth(duration: 0.35)) { timer.start() }
                            }
                            TextButton(title: "reset", secondary: true) {
                                withAnimation(.smooth(duration: 0.35)) { timer.stop() }
                            }
                        }
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .offset(x: -8)),
                            removal: .opacity))
                    } else {
                        TextButton(title: timer.phase == .idle ? "start" : "stop") {
                            withAnimation(.smooth(duration: 0.35)) { timer.startOrStop() }
                        }
                        .transition(.opacity)
                    }
                }
                .animation(.smooth(duration: 0.35), value: timer.phase)
                Spacer()
                TimeDisplay(timer: timer, typing: entry.isTyping)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .frame(width: PopoverPanel.size.width, height: PopoverPanel.size.height)
        .overlay(
            RoundedRectangle(cornerRadius: PopoverPanel.cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .background(
            // Space toggles start / stop.
            Button("") { withAnimation(.smooth(duration: 0.35)) { timer.startOrStop() } }
                .keyboardShortcut(.space, modifiers: [])
                .opacity(0)
        )
        .background(
            Button("", action: quit)
                .keyboardShortcut("q", modifiers: .command)
                .opacity(0)
        )
        .preferredColorScheme(.dark)
    }
}

// MARK: - Ruler

struct RulerView: View {
    @ObservedObject var timer: TimerModel
    @State private var dragging = false
    @State private var lastMinute: Int?

    private static let ticks = TimerModel.maxMinutes
    /// Corner radius of the bar, echoing the popover's rounded corners.
    static let cornerRadius: CGFloat = 8

    /// Height that fits inside the rounded bar at a given x, so the marker
    /// follows the curve at the ends instead of poking out.
    static func heightInside(x: CGFloat, width: CGFloat, height: CGFloat) -> CGFloat {
        let r = min(cornerRadius, height / 2, width / 2)
        let d = min(x, width - x)          // distance to the nearest end
        guard d < r else { return height }
        let dx = r - max(d, 0)
        let cut = r - (r * r - dx * dx).squareRoot()
        return max(height - cut * 2, 4)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxSeconds = Double(TimerModel.maxMinutes * 60)
            let fraction = min(max(timer.remaining / maxSeconds, 0), 1)
            let markerX = min(max(CGFloat(fraction) * w, 1), w - 1)
            let restingHeight = Self.heightInside(x: markerX, width: w, height: h)

            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                        .path(in: CGRect(origin: .zero, size: size))
                    ctx.clip(to: shape)
                    ctx.fill(shape, with: .color(.white.opacity(0.06)))
                    let step = size.width / CGFloat(Self.ticks)
                    var path = Path()
                    for i in 0..<Self.ticks {
                        let x = (CGFloat(i) + 0.5) * step
                        path.addRect(CGRect(x: x - 0.5, y: 0, width: 1, height: size.height))
                    }
                    ctx.fill(path, with: .color(.white.opacity(0.2)))
                }
                .opacity(dragging ? 0.4 : 1)

                Capsule(style: .continuous)
                    .fill(Color.white)
                    .frame(width: dragging ? 5 : 2, height: dragging ? h + 14 : restingHeight)
                    .shadow(color: .black.opacity(dragging ? 0.45 : 0), radius: 4)
                    .position(x: markerX, y: h / 2)
                    .animation(dragging ? .interactiveSpring(response: 0.22, dampingFraction: 0.86)
                                        : .linear(duration: 0.1),
                               value: markerX)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !dragging {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) { dragging = true }
                        }
                        let raw = value.location.x / max(w, 1) * CGFloat(TimerModel.maxMinutes)
                        let minute = min(max(Int(raw.rounded()), 1), TimerModel.maxMinutes)
                        if minute != lastMinute {
                            lastMinute = minute
                            withAnimation(.smooth(duration: 0.25)) { timer.setMinutes(minute) }
                            // Light feedback: only a soft tick on 5-minute marks.
                            if minute % 5 == 0 {
                                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                            }
                        }
                    }
                    .onEnded { _ in
                        lastMinute = nil
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { dragging = false }
                    }
            )
        }
    }
}

// MARK: - Controls

struct PresetButton: View {
    let minutes: Int
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text("\(minutes)m")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .opacity(selected || hover ? 1 : 0.78)
                .scaleEffect(hover ? 1.06 : 1)
        }
        .buttonStyle(PressableStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
    }
}

struct IconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .opacity(hover ? 0.85 : 0.4)
                .frame(width: 20, height: 18)
                .contentShape(Rectangle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .help(help)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
    }
}

struct TextButton: View {
    let title: String
    var secondary = false
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .contentTransition(.interpolate)
                .padding(.vertical, 6)
                .padding(.trailing, 14)
                .opacity(hover ? 1 : (secondary ? 0.6 : 0.88))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.2)) { hover = h } }
        .animation(.smooth(duration: 0.4), value: title)
    }
}

struct TimeDisplay: View {
    @ObservedObject var timer: TimerModel
    var typing = false
    @State private var hover = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !(blinking && timer.isLive))) { context in
            Text(timer.displayText)
                .font(.system(size: 46, weight: .light, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: true))
                .animation(.smooth(duration: 0.3), value: timer.displayText)
                .opacity(blinking && !typing ? blinkOpacity(context.date) : 1)
        }
        .overlay(alignment: .bottom) {
            // Underline while typing minutes on the keyboard.
            Capsule()
                .fill(Color.white.opacity(0.7))
                .frame(height: 2)
                .scaleEffect(x: typing ? 1 : 0.2, anchor: .center)
                .opacity(typing ? 1 : 0)
                .offset(y: 2)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: typing)
        }
        .scaleEffect(hover ? 1.015 : 1, anchor: .trailing)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.smooth(duration: 0.3)) { timer.togglePause() } }
        .onHover { h in withAnimation(.easeOut(duration: 0.2)) { hover = h } }
        .help(timer.phase == .running ? "pause" : "resume")
    }

    private var blinking: Bool { timer.phase == .paused || timer.phase == .ringing }

    private func blinkOpacity(_ date: Date) -> Double {
        let t = date.timeIntervalSinceReferenceDate
        return 0.62 + 0.38 * cos(t * .pi * 1.2)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
