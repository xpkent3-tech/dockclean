// Draws AppIcon.icns. Run: swift makeicon.swift
// Own shapes on purpose: Apple's licence does not allow SF Symbols in app icons.
import AppKit

func sparkle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
    let p = NSBezierPath()
    let c = NSPoint(x: cx, y: cy)
    let tips = [NSPoint(x: cx, y: cy + r), NSPoint(x: cx + r, y: cy), NSPoint(x: cx, y: cy - r), NSPoint(x: cx - r, y: cy)]
    p.move(to: tips[0])
    for i in 1...4 { p.curve(to: tips[i % 4], controlPoint1: c, controlPoint2: c) }
    NSColor.white.setFill()
    p.fill()
}

func png(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let t = NSAffineTransform()
    t.scale(by: CGFloat(px) / 1024)
    t.concat()
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(srgbRed: 0.16, green: 0.22, blue: 0.55, alpha: 1),
               ending: NSColor(srgbRed: 0.30, green: 0.62, blue: 0.95, alpha: 1))!.draw(in: tile, angle: 90)
    sparkle(450, 590, 230)
    sparkle(700, 730, 100)
    sparkle(690, 460, 70)
    // A tidy shelf with three items left on it.
    NSColor(white: 1, alpha: 0.28).setFill()
    NSBezierPath(roundedRect: NSRect(x: 200, y: 180, width: 624, height: 160), xRadius: 48, yRadius: 48).fill()
    NSColor.white.setFill()
    for x in [255, 457, 659] {
        NSBezierPath(roundedRect: NSRect(x: x, y: 205, width: 110, height: 110), xRadius: 28, yRadius: 28).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = URL(fileURLWithPath: "build/AppIcon.iconset")
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try! png(s).write(to: set.appendingPathComponent("icon_\(s)x\(s).png"))
    try! png(s * 2).write(to: set.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
}
let iconutil = try! Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", "AppIcon.icns"])
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)
