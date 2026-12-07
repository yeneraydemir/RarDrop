#!/usr/bin/env swift
// Draws Unpackly's app icon and writes an .icns file.
// Usage: swift scripts/make-icon.swift Resources/AppIcon.icns

import AppKit

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.icns"

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let s = size / 1024

    // Background squircle (Big Sur grid: 824pt tile centred in 1024).
    let tile = CGRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185 * s, cornerHeight: 185 * s, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10 * s), blur: 28 * s,
                  color: NSColor.black.withAlphaComponent(0.30).cgColor)
    ctx.addPath(tilePath)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()
    let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(red: 0.30, green: 0.33, blue: 0.98, alpha: 1).cgColor,
        NSColor(red: 0.55, green: 0.29, blue: 0.98, alpha: 1).cgColor,
        NSColor(red: 0.78, green: 0.30, blue: 0.93, alpha: 1).cgColor,
    ] as CFArray, locations: [0, 0.6, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: tile.minX, y: tile.maxY),
                           end: CGPoint(x: tile.maxX, y: tile.minY), options: [])
    // Soft top glow.
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor.white.withAlphaComponent(0.28).cgColor, NSColor.white.withAlphaComponent(0).cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 380 * s, y: 860 * s), startRadius: 0,
                           endCenter: CGPoint(x: 380 * s, y: 860 * s), endRadius: 560 * s, options: [])
    ctx.restoreGState()

    // Box body.
    let body = CGRect(x: 262 * s, y: 250 * s, width: 500 * s, height: 360 * s)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 56 * s, cornerHeight: 56 * s, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14 * s), blur: 30 * s,
                  color: NSColor(red: 0.15, green: 0.05, blue: 0.45, alpha: 0.45).cgColor)
    ctx.addPath(bodyPath)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    let bodyShade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(white: 1, alpha: 1).cgColor, NSColor(red: 0.90, green: 0.90, blue: 0.99, alpha: 1).cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bodyShade, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    ctx.restoreGState()

    // Lid.
    let lid = CGRect(x: 226 * s, y: 590 * s, width: 572 * s, height: 130 * s)
    let lidPath = CGPath(roundedRect: lid, cornerWidth: 44 * s, cornerHeight: 44 * s, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8 * s), blur: 18 * s,
                  color: NSColor(red: 0.15, green: 0.05, blue: 0.45, alpha: 0.35).cgColor)
    ctx.addPath(lidPath)
    ctx.setFillColor(NSColor(red: 0.97, green: 0.97, blue: 1, alpha: 1).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Down arrow on the box, in the brand gradient.
    let arrow = CGMutablePath()
    let cx = 512 * s
    arrow.move(to: CGPoint(x: cx - 42 * s, y: 545 * s))
    arrow.addLine(to: CGPoint(x: cx + 42 * s, y: 545 * s))
    arrow.addLine(to: CGPoint(x: cx + 42 * s, y: 430 * s))
    arrow.addLine(to: CGPoint(x: cx + 112 * s, y: 430 * s))
    arrow.addLine(to: CGPoint(x: cx, y: 300 * s))
    arrow.addLine(to: CGPoint(x: cx - 112 * s, y: 430 * s))
    arrow.addLine(to: CGPoint(x: cx - 42 * s, y: 430 * s))
    arrow.closeSubpath()
    let rounded = arrow.copy(strokingWithWidth: 26 * s, lineCap: .round, lineJoin: .round, miterLimit: 1)
    ctx.saveGState()
    ctx.addPath(arrow)
    ctx.addPath(rounded)
    ctx.clip(using: .winding)
    ctx.drawLinearGradient(bg, start: CGPoint(x: cx - 120 * s, y: 560 * s),
                           end: CGPoint(x: cx + 120 * s, y: 290 * s), options: [])
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Unpackly-\(UUID().uuidString).iconset")
try! fm.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = CGFloat(base * scale)
        let png = drawIcon(size: px).representation(using: .png, properties: [:])!
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! png.write(to: iconset.appendingPathComponent(name))
    }
}
// Also keep a 1024 PNG for the README.
let preview = drawIcon(size: 1024).representation(using: .png, properties: [:])!
try! preview.write(to: URL(fileURLWithPath: output).deletingPathExtension().appendingPathExtension("png"))

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", output]
try! task.run()
task.waitUntilExit()
try? fm.removeItem(at: iconset)
print(task.terminationStatus == 0 ? "Wrote \(output)" : "iconutil failed")
