import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    var previewVolume: (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("timer presets (min):")
                .padding(.bottom, 10)
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    PresetField(value: Binding(
                        get: { settings.presets[i] },
                        set: { settings.presets[i] = min(max($0, 1), TimerModel.maxMinutes) }
                    ))
                }
            }

            SectionDivider()

            Text("alarm volume:")
                .padding(.bottom, 10)
            HStack(spacing: 10) {
                Image(systemName: "speaker.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                RedSlider(value: $settings.volume, onEnded: { previewVolume(settings.volume) })
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 12)
            Toggle("automatically mute after 5 seconds", isOn: $settings.autoMute)
                .toggleStyle(RedCheckboxStyle())

            SectionDivider()

            HStack(spacing: 12) {
                Text("menu bar icon:")
                RadioButton(label: "compact", selected: settings.menuBarStyle == .compact) {
                    settings.menuBarStyle = .compact
                }
                RadioButton(label: "expanded", selected: settings.menuBarStyle == .expanded) {
                    settings.menuBarStyle = .expanded
                }
            }

            if settings.menuBarStyle == .expanded {
                HStack(spacing: 12) {
                    Text("clock style:")
                    RadioButton(label: "filled", selected: settings.clockStyle == .filled) {
                        settings.clockStyle = .filled
                    }
                    RadioButton(label: "outline", selected: settings.clockStyle == .outline) {
                        settings.clockStyle = .outline
                    }
                }
                .padding(.top, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            SectionDivider()

            HStack {
                Toggle("launch at login", isOn: $settings.launchAtLogin)
                    .toggleStyle(RedCheckboxStyle())
                Spacer()
                QuitButton()
            }
        }
        .font(.system(size: 13.5))
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 20)
        .frame(width: 310)
        .preferredColorScheme(.dark)
    }
}

private struct QuitButton: View {
    @State private var hover = false

    var body: some View {
        Button { NSApp.terminate(nil) } label: {
            Text("quit")
                .foregroundStyle(hover ? Color.accentRed : .white.opacity(0.45))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
        .help("quit pomodoro")
    }
}

private struct SectionDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.1))
            .frame(height: 1)
            .padding(.vertical, 16)
    }
}

private struct PresetField: View {
    @Binding var value: Int

    var body: some View {
        HStack(spacing: 0) {
            TextField("", value: $value, format: .number)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size: 14).monospacedDigit())
            VStack(spacing: 1) {
                StepArrow(systemName: "chevron.up") { value = min(value + 1, TimerModel.maxMinutes) }
                StepArrow(systemName: "chevron.down") { value = max(value - 1, 1) }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 5)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(0.07)))
    }
}

private struct StepArrow: View {
    let systemName: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.white.opacity(hover ? 0.95 : 0.6))
                .frame(width: 14, height: 11)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .buttonRepeatBehavior(.enabled)
        .onHover { hover = $0 }
    }
}

private struct RedSlider: View {
    @Binding var value: Double
    var onEnded: () -> Void
    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let knobW: CGFloat = 24, knobH: CGFloat = 18
            let travel = geo.size.width - knobW
            let x = CGFloat(value) * travel
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14)).frame(height: 5)
                Capsule().fill(Color.accentRed).frame(width: x + knobW / 2, height: 5)
                Capsule()
                    .fill(Color.white)
                    .frame(width: knobW, height: knobH)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .scaleEffect(dragging ? 1.08 : 1)
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if !dragging { withAnimation(.spring(response: 0.25)) { dragging = true } }
                        value = min(max(Double((g.location.x - knobW / 2) / travel), 0), 1)
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.3)) { dragging = false }
                        onEnded()
                    }
            )
        }
        .frame(height: 22)
    }
}

struct RedCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { configuration.isOn.toggle() }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(configuration.isOn ? Color.accentRed : Color.white.opacity(0.12))
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .scaleEffect(configuration.isOn ? 1 : 0.3)
                        .opacity(configuration.isOn ? 1 : 0)
                }
                .frame(width: 19, height: 19)
                configuration.label
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct RadioButton: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { action() }
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(selected ? Color.accentRed : Color.white.opacity(0.12))
                    Circle().fill(Color.white)
                        .frame(width: 6, height: 6)
                        .scaleEffect(selected ? 1 : 0.1)
                        .opacity(selected ? 1 : 0)
                }
                .frame(width: 19, height: 19)
                Text(label)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
