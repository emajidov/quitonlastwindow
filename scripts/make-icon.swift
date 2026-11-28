// Renders the QuitOnLastWindow app icon and writes Resources/AppIcon.icns, docs/icon.png and docs/og-image.png.
// Usage: swift scripts/make-icon.swift
import AppKit

func bitmap(_ width: Int, _ height: Int, size: NSSize, _ draw: () -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let red = NSColor(red: 1.0, green: 0.37, blue: 0.34, alpha: 1)

/// Draws the icon artwork into a 1024×1024 coordinate space.
func drawIcon() {
    // macOS app icon grid: 824pt rounded square centred on a 1024pt canvas.
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(white: 0, alpha: 0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowBlurRadius = 24
    shadow.set()
    NSColor.black.setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: NSColor(red: 0.42, green: 0.36, blue: 0.98, alpha: 1),
               ending: NSColor(red: 0.16, green: 0.10, blue: 0.48, alpha: 1))!.draw(in: bodyPath, angle: -90)

    // A window with a title bar.
    let window = NSRect(x: 196, y: 250, width: 632, height: 500)
    let windowPath = NSBezierPath(roundedRect: window, xRadius: 56, yRadius: 56)
    NSGraphicsContext.saveGraphicsState()
    let windowShadow = NSShadow()
    windowShadow.shadowColor = NSColor(white: 0, alpha: 0.30)
    windowShadow.shadowOffset = NSSize(width: 0, height: -10)
    windowShadow.shadowBlurRadius = 30
    windowShadow.set()
    NSColor.white.setFill()
    windowPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    windowPath.addClip()
    NSColor(red: 0.90, green: 0.91, blue: 0.95, alpha: 1).setFill()
    NSRect(x: window.minX, y: window.maxY - 104, width: window.width, height: 104).fill()
    NSGraphicsContext.restoreGraphicsState()

    // Traffic lights: yellow and green are dimmed, the close button is large and marked with ✕.
    let lightY = window.maxY - 52
    for (i, color) in [NSColor(red: 1.0, green: 0.74, blue: 0.18, alpha: 0.45),
                       NSColor(red: 0.16, green: 0.79, blue: 0.25, alpha: 0.45)].enumerated() {
        let x = window.minX + 172 + CGFloat(i) * 64
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 22, y: lightY - 22, width: 44, height: 44)).fill()
    }
    let close = NSRect(x: window.minX + 32, y: lightY - 40, width: 80, height: 80)
    red.setFill()
    NSBezierPath(ovalIn: close).fill()
    let cross = NSBezierPath()
    let inset: CGFloat = 24
    cross.move(to: NSPoint(x: close.minX + inset, y: close.minY + inset))
    cross.line(to: NSPoint(x: close.maxX - inset, y: close.maxY - inset))
    cross.move(to: NSPoint(x: close.minX + inset, y: close.maxY - inset))
    cross.line(to: NSPoint(x: close.maxX - inset, y: close.minY + inset))
    cross.lineWidth = 12
    cross.lineCapStyle = .round
    NSColor(red: 0.45, green: 0.05, blue: 0.05, alpha: 1).setStroke()
    cross.stroke()

    // Quit (power) symbol in the window content.
    let center = NSPoint(x: window.midX, y: window.minY + (window.height - 104) / 2)
    let radius: CGFloat = 128
    let ring = NSBezierPath()
    ring.appendArc(withCenter: center, radius: radius, startAngle: 60, endAngle: 120, clockwise: true)
    ring.move(to: NSPoint(x: center.x, y: center.y + radius + 22))
    ring.line(to: NSPoint(x: center.x, y: center.y + 18))
    ring.lineWidth = 50
    ring.lineCapStyle = .round
    red.setStroke()
    ring.stroke()
}

func drawSocialImage() {
    let canvas = NSRect(x: 0, y: 0, width: 1200, height: 630)
    NSGradient(starting: NSColor(red: 0.07, green: 0.05, blue: 0.16, alpha: 1),
               ending: NSColor(red: 0.27, green: 0.20, blue: 0.70, alpha: 1))!.draw(in: canvas, angle: 20)
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: 470, yBy: 330)
    transform.scale(by: 260.0 / 1024.0)
    transform.concat()
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()

    func text(_ string: String, _ size: CGFloat, _ weight: NSFont.Weight, _ alpha: CGFloat, y: CGFloat) {
        let p = NSMutableParagraphStyle(); p.alignment = .center
        let attributed = NSAttributedString(string: string, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: NSColor(white: 1, alpha: alpha), .paragraphStyle: p])
        attributed.draw(in: NSRect(x: 0, y: y, width: canvas.width, height: attributed.size().height))
    }
    text("QuitOnLastWindow", 80, .bold, 1, y: 225)
    text("Close an app's last window and it quits, like on Windows", 34, .semibold, 0.92, y: 165)
    text("Free & open source · macOS 13+", 28, .medium, 0.7, y: 90)
}

func png(_ rep: NSBitmapImageRep) -> Data { rep.representation(using: .png, properties: [:])! }
let iconSize = NSSize(width: 1024, height: 1024)

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(pt)x\(pt).png" : "icon_\(pt)x\(pt)@2x.png"
        try! png(bitmap(pt * scale, pt * scale, size: iconSize, drawIcon)).write(to: iconset.appendingPathComponent(name))
    }
}
try! png(bitmap(512, 512, size: iconSize, drawIcon)).write(to: root.appendingPathComponent("docs/icon.png"))
try! png(bitmap(1200, 630, size: NSSize(width: 1200, height: 630), drawSocialImage))
    .write(to: root.appendingPathComponent("docs/og-image.png"))
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
precondition(p.terminationStatus == 0, "iconutil failed")
try? FileManager.default.removeItem(at: iconset)
print("Wrote Resources/AppIcon.icns, docs/icon.png and docs/og-image.png")
