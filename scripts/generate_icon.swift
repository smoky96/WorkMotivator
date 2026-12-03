#!/usr/bin/env swift
import AppKit
import CoreGraphics

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int, to url: URL) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixelSize, height: pixelSize)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    let s = CGFloat(pixelSize)

    // macOS icon safe inset & squircle path
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Drop shadow
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.022), blur: s * 0.045, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    cg.addPath(squircle)
    cg.setFillColor(NSColor(red: 0.05, green: 0.14, blue: 0.12, alpha: 1).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Clip to squircle for gradient background
    cg.saveGState()
    cg.addPath(squircle)
    cg.clip()

    let cs = CGColorSpaceCreateDeviceRGB()
    let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor(red: 0.07, green: 0.34, blue: 0.27, alpha: 1).cgColor,
            NSColor(red: 0.04, green: 0.14, blue: 0.13, alpha: 1).cgColor
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )

    // Subtle atmospheric emerald radial glow
    let glowGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor(red: 0.22, green: 0.82, blue: 0.60, alpha: 0.30).cgColor,
            NSColor(red: 0.22, green: 0.82, blue: 0.60, alpha: 0.0).cgColor
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        glowGrad,
        startCenter: CGPoint(x: rect.midX, y: rect.maxY * 0.82),
        startRadius: 0,
        endCenter: CGPoint(x: rect.midX, y: rect.maxY * 0.82),
        endRadius: rect.width * 0.65,
        options: []
    )

    // Inner specular border
    cg.addPath(squircle)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.16).cgColor)
    cg.setLineWidth(max(1.0, s * 0.012))
    cg.strokePath()
    cg.restoreGState()

    // Center emblem: progress arc + warm gold ¥ glyph
    let center = CGPoint(x: s * 0.5, y: s * 0.5)
    let ringRadius = rect.width * 0.295
    let ringWidth = max(2.0, s * 0.052)

    // Background track ring
    cg.saveGState()
    cg.setLineCap(.round)
    cg.setLineWidth(ringWidth)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.12).cgColor)
    cg.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    cg.strokePath()

    // Active warm-gold / emerald-mint arc (~72%)
    cg.setStrokeColor(NSColor(red: 0.96, green: 0.78, blue: 0.38, alpha: 0.96).cgColor)
    cg.addArc(
        center: center,
        radius: ringRadius,
        startAngle: .pi * 0.5,
        endAngle: .pi * 0.5 - .pi * 1.48,
        clockwise: true
    )
    cg.strokePath()
    cg.restoreGState()

    // Crisp ¥ symbol in the middle
    let font = NSFont.systemFont(ofSize: rect.width * 0.34, weight: .semibold)
    let textColor = NSColor(red: 0.98, green: 0.97, blue: 0.93, alpha: 0.98)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor
    ]
    let str = NSAttributedString(string: "¥", attributes: attrs)
    let textSize = str.size()
    let textRect = CGRect(
        x: center.x - textSize.width / 2,
        y: center.y - textSize.height / 2 - s * 0.008,
        width: textSize.width,
        height: textSize.height
    )
    str.draw(in: textRect)

    NSGraphicsContext.restoreGraphicsState()

    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    try pngData.write(to: url)
}

let specs: [(name: String, px: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for spec in specs {
    let out = URL(fileURLWithPath: iconsetPath).appendingPathComponent(spec.name)
    try renderIcon(pixelSize: spec.px, to: out)
}
print("Generated iconset at \(iconsetPath)")
