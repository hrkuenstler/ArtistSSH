// Draws the background of the DMG window (660×500 pt, @1x and @2x).
// Usage: swift scripts/make-dmg-background.swift <output-dir>
// Writes background.png and background@2x.png; make-dmg.sh combines them into one TIFF.
import AppKit

let width: CGFloat = 660, height: CGFloat = 500
// Icon centres in Finder coordinates (origin top left), must match make-dmg.sh
let appX: CGFloat = 165, appsX: CGFloat = 495, iconY: CGFloat = 140
let linkX: CGFloat = 150, linkY: CGFloat = 385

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

    // Divider between step 1 and step 2
    ctx.setStrokeColor(color(0xC5D2DE))
    ctx.setLineWidth(1)
    ctx.move(to: CGPoint(x: 40, y: height - 285))
    ctx.addLine(to: CGPoint(x: width - 40, y: height - 285))
    ctx.strokePath()

    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let textColor = NSColor(cgColor: color(0x3A4A5A))!
    let centered = NSMutableParagraphStyle()
    centered.alignment = .center
    let left = NSMutableParagraphStyle()
    left.lineSpacing = 3

    // Step 1 below the app and Applications icons
    ("1   Drag ArtistSSH to Applications" as NSString).draw(
        in: CGRect(x: 0, y: height - 262, width: width, height: 24),
        withAttributes: [.font: NSFont.systemFont(ofSize: 15, weight: .semibold),
                         .foregroundColor: textColor, .paragraphStyle: centered])

    // Step 2 next to the Privacy & Security link
    let step2 = NSMutableAttributedString(
        string: "2   On first launch, macOS blocks ArtistSSH\n",
        attributes: [.font: NSFont.systemFont(ofSize: 15, weight: .semibold),
                     .foregroundColor: textColor, .paragraphStyle: left])
    step2.append(NSAttributedString(
        string: "Double-click Privacy & Security, scroll down\nand click “Open Anyway”.",
        attributes: [.font: NSFont.systemFont(ofSize: 14),
                     .foregroundColor: textColor, .paragraphStyle: left]))
    step2.draw(in: CGRect(x: linkX + 100, y: height - linkY - 40, width: width - linkX - 130, height: 76))
    NSGraphicsContext.current = nil

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    rep.size = NSSize(width: width, height: height) // 72 dpi at @1x, 144 dpi at @2x
    return rep.representation(using: .png, properties: [:])!
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
try render(scale: 1).write(to: dir.appendingPathComponent("background.png"))
try render(scale: 2).write(to: dir.appendingPathComponent("background@2x.png"))
