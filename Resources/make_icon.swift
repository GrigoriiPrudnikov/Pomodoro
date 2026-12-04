// Generates Resources/AppIcon.icns.  Run:  swift Resources/make_icon.swift
import AppKit

let size: CGFloat = 1024

func drawIcon() -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    // macOS icon grid: 824pt squircle centred on a 1024 canvas.
    let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

    // Drop shadow under the tile.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill()
    shape.fill()
    ctx.restoreGState()

    // Dark background gradient.
    ctx.saveGState()
    shape.addClip()
    NSGradient(colors: [NSColor(white: 0.24, alpha: 1), NSColor(white: 0.11, alpha: 1)])!
        .draw(in: tile, angle: -90)

    // Soft glass sheen, top-left.
    let sheenCenter = CGPoint(x: tile.minX + 180, y: tile.maxY - 120)
    let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: [NSColor(white: 1, alpha: 0.16).cgColor,
                                    NSColor(white: 1, alpha: 0).cgColor] as CFArray,
                           locations: [0, 1])!
    ctx.drawRadialGradient(sheen, startCenter: sheenCenter, startRadius: 0,
                           endCenter: sheenCenter, endRadius: 620, options: [])

    // Ruler: a row of ticks.
    let rulerRect = NSRect(x: tile.minX + 110, y: tile.maxY - 330, width: tile.width - 220, height: 170)
    NSColor(white: 1, alpha: 0.07).setFill()
    NSBezierPath(roundedRect: rulerRect, xRadius: 10, yRadius: 10).fill()
    let ticks = 15
    let step = rulerRect.width / CGFloat(ticks)
    NSColor(white: 1, alpha: 0.28).setFill()
    for i in 0..<ticks {
        let x = rulerRect.minX + (CGFloat(i) + 0.5) * step
        NSBezierPath(roundedRect: NSRect(x: x - 5, y: rulerRect.minY + 20, width: 10, height: rulerRect.height - 40),
                     xRadius: 5, yRadius: 5).fill()
    }

    // White marker, taller than the ruler (like while dragging).
    let markerX = rulerRect.minX + rulerRect.width * 0.42
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 24, color: NSColor.black.withAlphaComponent(0.5).cgColor)
    NSColor.white.setFill()
    NSBezierPath(roundedRect: NSRect(x: markerX - 15, y: rulerRect.minY - 40, width: 30, height: rulerRect.height + 80),
                 xRadius: 15, yRadius: 15).fill()
    ctx.restoreGState()

    // Big thin time, like the popover clock.
    let font = NSFont.systemFont(ofSize: 250, weight: .light)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white,
        .kern: -4,
    ]
    let time = "25:00" as NSString
    let tSize = time.size(withAttributes: attrs)
    time.draw(at: NSPoint(x: tile.midX - tSize.width / 2, y: tile.minY + 95), withAttributes: attrs)

    ctx.restoreGState()

    // Subtle inner border.
    NSColor(white: 1, alpha: 0.12).setStroke()
    let border = NSBezierPath(roundedRect: tile.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
    border.lineWidth = 4
    border.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources")
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let master = drawIcon()
try master.representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent("AppIcon.png"))

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current!.imageInterpolation = .high
        master.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("AppIcon.icns").path]
try p.run()
p.waitUntilExit()
print(p.terminationStatus == 0 ? "Wrote AppIcon.icns" : "iconutil failed")
