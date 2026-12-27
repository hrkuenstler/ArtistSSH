// Generates Resources/AppIcon.icns.  Usage: swift scripts/make-icon.swift
import AppKit

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

func drawIcon(size px: Int) -> Data {
    let s = CGFloat(px) / 1024
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: s, y: s)

    // macOS grid: 824×824 tile with a 100 px margin
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35))
    ctx.addPath(tilePath); ctx.setFillColor(color(0x10202E)); ctx.fillPath()
    ctx.restoreGState()

    // Background gradient
    ctx.saveGState()
    ctx.addPath(tilePath); ctx.clip()
    let bg = CGGradient(colorsSpace: cs, colors: [color(0x2B5876), color(0x10202E)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 200, y: 924), end: CGPoint(x: 824, y: 100), options: [])
    // subtle highlight at the top
    let gloss = CGGradient(colorsSpace: cs, colors: [color(0xFFFFFF, 0.10), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gloss, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 560), options: [])
    ctx.restoreGState()

    // Terminal window
    let win = CGRect(x: 210, y: 250, width: 604, height: 500)
    let winPath = CGPath(roundedRect: win, cornerWidth: 56, cornerHeight: 56, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0x000000, 0.45))
    ctx.addPath(winPath); ctx.setFillColor(color(0x0B141C)); ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(winPath); ctx.setStrokeColor(color(0xFFFFFF, 0.12)); ctx.setLineWidth(4); ctx.strokePath()

    // Title bar with three dots
    ctx.saveGState()
    ctx.addPath(winPath); ctx.clip()
    ctx.setFillColor(color(0x1F2D3A)); ctx.fill(CGRect(x: win.minX, y: win.maxY - 80, width: win.width, height: 80))
    ctx.restoreGState()
    for (i, c) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() {
        ctx.setFillColor(color(UInt32(c)))
        ctx.fillEllipse(in: CGRect(x: win.minX + 44 + CGFloat(i) * 52, y: win.maxY - 56, width: 32, height: 32))
    }

    // Prompt ">_"
    let green = color(0x4ADE80)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 24, color: color(0x4ADE80, 0.55))
    ctx.setStrokeColor(green); ctx.setLineWidth(46); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: 300, y: 590)); ctx.addLine(to: CGPoint(x: 420, y: 490)); ctx.addLine(to: CGPoint(x: 300, y: 390))
    ctx.strokePath()
    ctx.setFillColor(green)
    ctx.addPath(CGPath(roundedRect: CGRect(x: 470, y: 345, width: 190, height: 44), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    try! drawIcon(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! drawIcon(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try! drawIcon(size: 1024).write(to: root.appendingPathComponent("Resources/AppIcon.png"))

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
print(p.terminationStatus == 0 ? "Resources/AppIcon.icns erstellt" : "iconutil fehlgeschlagen")
