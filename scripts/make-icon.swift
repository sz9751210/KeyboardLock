// Icon generator for KeyboardLock.
// Draws Resources/AppIcon.icns: a white keycap with a padlock. Run it only when the design changes.
// Usage: swift scripts/make-icon.swift

import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

/// Draws on a 1024-point canvas with the standard macOS icon margins.
func draw() {
    NSGradient(starting: color(0x2F6BFF), ending: color(0x5AA9FF))!.draw(in: rounded(100, 100, 824, 824, 185), angle: 90)

    // Keycap: a darker base showing below the top face.
    color(0xB9C9E6).setFill()
    rounded(252, 232, 520, 540, 104).fill()
    NSGradient(starting: color(0xEEF3FC), ending: .white)!.draw(in: rounded(252, 280, 520, 512, 104), angle: 90)

    // Padlock: shackle, body, keyhole.
    let ink = color(0x1F3A78)
    let shackle = NSBezierPath()
    shackle.move(to: NSPoint(x: 434, y: 530))
    shackle.line(to: NSPoint(x: 434, y: 610))
    shackle.appendArc(withCenter: NSPoint(x: 512, y: 610), radius: 78, startAngle: 180, endAngle: 0, clockwise: true)
    shackle.line(to: NSPoint(x: 590, y: 530))
    shackle.lineWidth = 44
    ink.setStroke()
    shackle.stroke()
    ink.setFill()
    rounded(382, 356, 260, 204, 44).fill()
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: 486, y: 454, width: 52, height: 52)).fill()
    rounded(500, 406, 24, 70, 12).fill()
}

func png(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(pixels) / 1024)
    scale.concat()
    draw()
    NSGraphicsContext.current?.flushGraphics()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let iconset = root.appendingPathComponent("build/AppIcon.iconset")
let output = root.appendingPathComponent("Resources/AppIcon.icns")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
// No 16 or 32: recent macOS adds a gray frame to those small images, but scales the 128 one down cleanly.
for size in [128, 256, 512] {
    try png(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"),
                               arguments: ["-c", "icns", iconset.path, "-o", output.path])
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { exit(1) }
print("✓ Wrote \(output.path)")
