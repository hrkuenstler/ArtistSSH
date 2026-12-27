// Draws the background of the DMG window (660×400 pt, @1x and @2x).
// Usage: swift scripts/make-dmg-background.swift <output-dir>
// Writes background.png and background@2x.png; make-dmg.sh combines them into one TIFF.
import AppKit

let width: CGFloat = 660, height: CGFloat = 400
// Icon centres in Finder coordinates (origin top left), must match make-dmg.sh
let appX: CGFloat = 165, appsX: CGFloat = 495, iconY: CGFloat = 185

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

func render(scale: CGFloat) -> Data {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: Int(width * scale), height: Int(height * scale),
                        bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: scale, y: scale)

    // Light, slightly blue gradient
    let bg = CGGradient(colorsSpace: cs, colors: [color(0xFFFFFF), color(0xE4ECF3)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: height), end: CGPoint(x: 0, y: 0), options: [])

    // Arrow between the two icons
    let y = height - iconY
    let start = appX + 90, end = appsX - 90
    ctx.setStrokeColor(color(0x5F8098))
    ctx.setFillColor(color(0x5F8098))
    ctx.setLineWidth(6)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: start, y: y))
    ctx.addLine(to: CGPoint(x: end - 18, y: y))
    ctx.strokePath()
    ctx.move(to: CGPoint(x: end, y: y))
    ctx.addLine(to: CGPoint(x: end - 26, y: y + 17))
    ctx.addLine(to: CGPoint(x: end - 26, y: y - 17))
    ctx.closePath()
    ctx.fillPath()

    // Hint below the icons
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let text = "Drag ArtistSSH to Applications to install" as NSString
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 15, weight: .medium),
        .foregroundColor: NSColor(cgColor: color(0x3A4A5A))!,
        .paragraphStyle: para,
    ]
    text.draw(in: CGRect(x: 0, y: 62, width: width, height: 24), withAttributes: attrs)
    NSGraphicsContext.current = nil

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    rep.size = NSSize(width: width, height: height) // 72 dpi at @1x, 144 dpi at @2x
    return rep.representation(using: .png, properties: [:])!
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
try render(scale: 1).write(to: dir.appendingPathComponent("background.png"))
try render(scale: 2).write(to: dir.appendingPathComponent("background@2x.png"))
