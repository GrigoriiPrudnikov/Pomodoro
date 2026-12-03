import AppKit

/// Draws the menu bar images.
enum StatusIcon {
    /// Rounded pill with the time knocked out (image 4).
    static func pill(text: String, alpha: CGFloat) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let pillHeight: CGFloat = 20
        let radius: CGFloat = 7.5
        let size = NSSize(width: ceil(textSize.width) + 16, height: 22)

        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let pillRect = NSRect(x: 0, y: (rect.height - pillHeight) / 2, width: rect.width, height: pillHeight)
            NSColor.black.withAlphaComponent(alpha).setFill()
            NSBezierPath(roundedRect: pillRect, xRadius: radius, yRadius: radius).fill()
            let textPoint = NSPoint(
                x: (rect.width - textSize.width) / 2,
                y: pillRect.midY - textSize.height / 2 + 0.5
            )
            ctx.setBlendMode(.destinationOut)
            (text as NSString).draw(at: textPoint, withAttributes: attrs)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Border-only pill with the time, both fully white.
    static func outlinePill(text: String, alpha: CGFloat) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        let color = NSColor.white.withAlphaComponent(alpha)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let pillHeight: CGFloat = 20
        let radius: CGFloat = 7.5
        let line: CGFloat = 1.25
        let size = NSSize(width: ceil(textSize.width) + 16, height: 22)

        let image = NSImage(size: size, flipped: false) { rect in
            let pillRect = NSRect(x: 0, y: (rect.height - pillHeight) / 2, width: rect.width, height: pillHeight)
                .insetBy(dx: line / 2, dy: line / 2)
            let path = NSBezierPath(roundedRect: pillRect, xRadius: radius, yRadius: radius)
            path.lineWidth = line
            color.setStroke()
            path.stroke()
            let textPoint = NSPoint(
                x: (rect.width - textSize.width) / 2,
                y: pillRect.midY - textSize.height / 2 + 0.5
            )
            (text as NSString).draw(at: textPoint, withAttributes: attrs)
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Compact icon: a ring with a pie showing the time left.
    static func ring(progress: Double, idle: Bool, alpha: CGFloat) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius: CGFloat = 7
            let color = NSColor.black.withAlphaComponent(alpha)
            color.setStroke()
            color.setFill()

            let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            ring.lineWidth = 1.5
            ring.stroke()

            if idle {
                let r: CGFloat = 2
                NSBezierPath(ovalIn: NSRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)).fill()
            } else if progress > 0.001 {
                let inner = radius - 2.25
                let pie = NSBezierPath()
                pie.move(to: center)
                pie.appendArc(withCenter: center, radius: inner, startAngle: 90, endAngle: 90 - 360 * CGFloat(min(progress, 1)), clockwise: true)
                pie.close()
                pie.fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
