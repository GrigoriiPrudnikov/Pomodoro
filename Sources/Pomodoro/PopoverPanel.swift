import AppKit
import SwiftUI

/// Hosting view that reacts to the first click even when its window isn't key.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

func roundedMask(radius: CGFloat) -> NSImage {
    let edge = radius * 2 + 1
    let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
        NSColor.black.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
        return true
    }
    image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
    image.resizingMode = .stretch
    return image
}

final class PopoverPanel: NSPanel {
    static let size = NSSize(width: 300, height: 150)
    static let cornerRadius: CGFloat = 18

    init(rootView: AnyView) {
        super.init(contentRect: NSRect(origin: .zero, size: Self.size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        appearance = NSAppearance(named: .darkAqua)
        isReleasedWhenClosed = false

        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.size))
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.maskImage = roundedMask(radius: Self.cornerRadius)

        let hosting = FirstMouseHostingView(rootView: rootView)
        hosting.frame = effect.bounds
        hosting.autoresizingMask = [.width, .height]
        effect.addSubview(hosting)
        contentView = effect
    }

    override var canBecomeKey: Bool { true }
}

/// Shows the panel under the menu bar item, with fade/slide and click-outside-to-close.
@MainActor
final class PopoverController {
    let panel: PopoverPanel
    private var monitors: [Any] = []
    private var resignObserver: NSObjectProtocol?
    private var generation = 0
    private weak var anchorWindow: NSWindow?

    /// Called with true when the panel appears and false when it starts to close.
    var onVisibilityChange: ((Bool) -> Void)?
    /// Gets key presses in the panel first; return true to consume one.
    var onKeyDown: ((NSEvent) -> Bool)?

    init(rootView: AnyView) {
        panel = PopoverPanel(rootView: rootView)
    }

    var isShown: Bool { panel.isVisible && panel.alphaValue > 0.01 && !closing }
    private var closing = false

    func toggle(from button: NSStatusBarButton) {
        isShown ? close() : show(from: button)
    }

    func show(from button: NSStatusBarButton) {
        guard let buttonWindow = button.window else { return }
        generation += 1
        closing = false
        anchorWindow = buttonWindow

        let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = buttonWindow.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        let size = PopoverPanel.size
        var x = buttonFrame.midX - size.width / 2
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        let final = NSRect(x: x, y: buttonFrame.minY - size.height - 6, width: size.width, height: size.height)

        panel.setFrame(final.offsetBy(dx: 0, dy: 8), display: false)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        onVisibilityChange?(true)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            panel.animator().setFrame(final, display: true)
            panel.animator().alphaValue = 1
        }
        installMonitors()
    }

    func close() {
        guard panel.isVisible, !closing else { return }
        closing = true
        removeMonitors()
        onVisibilityChange?(false)
        let gen = generation
        let target = panel.frame.offsetBy(dx: 0, dy: 4)
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
            panel.animator().setFrame(target, display: true)
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == gen else { return }
                self.panel.orderOut(nil)
                self.closing = false
            }
        })
    }

    private func installMonitors() {
        removeMonitors()
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }) { monitors.append(m) }

        if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown], handler: { [weak self] event in
            guard let self else { return event }
            return MainActor.assumeIsolated {
                if event.type == .keyDown {
                    if event.keyCode == 53 { self.close(); return nil } // esc
                    if event.window === self.panel, self.onKeyDown?(event) == true { return nil }
                    return event
                }
                if event.window !== self.panel && event.window !== self.anchorWindow {
                    self.close()
                }
                return event
            }
        }) { monitors.append(m) }

        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private func removeMonitors() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        if let o = resignObserver { NotificationCenter.default.removeObserver(o) }
        resignObserver = nil
    }
}
