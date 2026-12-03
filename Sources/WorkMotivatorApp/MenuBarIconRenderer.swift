import AppKit
import CoreText

struct MenuBarBadgeSpec: Equatable {
    let text: String?
    let progress: Double
    let isCompactCircle: Bool
    let progressBucket: Int

    init(text: String?, progress: Double, isCompactCircle: Bool) {
        let clamped = min(1.0, max(0.0, progress))
        self.text = text
        self.progress = clamped
        self.isCompactCircle = isCompactCircle
        self.progressBucket = Int((clamped * 200.0).rounded())
    }

    static func == (lhs: MenuBarBadgeSpec, rhs: MenuBarBadgeSpec) -> Bool {
        lhs.text == rhs.text &&
        lhs.isCompactCircle == rhs.isCompactCircle &&
        lhs.progressBucket == rhs.progressBucket
    }
}

enum MenuBarIconRenderer {
    private static let badgeHeight: CGFloat = 20.0

    static func render(_ spec: MenuBarBadgeSpec) -> NSImage {
        let font = resolvedFont(for: spec)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black.withAlphaComponent(0.95)
        ]

        let width: CGFloat
        if spec.isCompactCircle {
            width = badgeHeight
        } else if let text = spec.text, !text.isEmpty {
            let textSize = (text as NSString).size(withAttributes: attrs)
            width = max(badgeHeight, ceil(textSize.width + 14.0))
        } else {
            width = badgeHeight
        }

        let size = NSSize(width: width, height: badgeHeight)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            drawBadge(in: cg, size: size, spec: spec, attrs: attrs, font: font)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func resolvedFont(for spec: MenuBarBadgeSpec) -> NSFont {
        guard let text = spec.text, !text.isEmpty else {
            return NSFont.monospacedDigitSystemFont(ofSize: 9.0, weight: .semibold)
        }
        if spec.isCompactCircle {
            if text == "✓" {
                return NSFont.systemFont(ofSize: 10.0, weight: .bold)
            }
            if text.unicodeScalars.contains(where: { $0.value > 0x2E80 }) {
                return NSFont.systemFont(ofSize: 9.5, weight: .medium)
            }
            if text.count >= 3 {
                return NSFont.monospacedDigitSystemFont(ofSize: 7.2, weight: .semibold)
            }
            return NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)
        }
        return NSFont.monospacedDigitSystemFont(ofSize: 10.0, weight: .semibold)
    }

    private static func drawBadge(
        in cg: CGContext,
        size: NSSize,
        spec: MenuBarBadgeSpec,
        attrs: [NSAttributedString.Key: Any],
        font: NSFont
    ) {
        let rect = CGRect(x: 1.1, y: 1.1, width: size.width - 2.2, height: size.height - 2.2)
        let radius = rect.height / 2.0
        let halfStraight = max(0, (rect.width - rect.height) / 2.0)

        // Background track
        let trackPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.saveGState()
        cg.addPath(trackPath)
        cg.setStrokeColor(NSColor.black.withAlphaComponent(0.24).cgColor)
        cg.setLineWidth(1.5)
        cg.strokePath()
        cg.restoreGState()

        // Clockwise progress arc starting from 12 o'clock (rect.midX, rect.maxY)
        let fraction = min(1.0, max(0.0, spec.progress))
        if fraction > 0.001 {
            let arcPath = buildClockwiseStadiumPath(rect: rect, radius: radius, halfStraight: halfStraight, fraction: fraction)
            cg.saveGState()
            cg.addPath(arcPath)
            cg.setStrokeColor(NSColor.black.withAlphaComponent(0.95).cgColor)
            cg.setLineWidth(1.75)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.strokePath()
            cg.restoreGState()
        }

        // Centered label using visual optical bounds
        if let text = spec.text, !text.isEmpty {
            let attrStr = NSAttributedString(string: text, attributes: attrs)
            let line = CTLineCreateWithAttributedString(attrStr)
            let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            let x = rect.midX - bounds.midX
            let y: CGFloat
            if text.unicodeScalars.contains(where: { $0.value > 0x2E80 }) {
                y = rect.midY - bounds.midY
            } else {
                // Center cap-height visually for digits/symbols
                let capMid = font.capHeight / 2.0
                y = rect.midY - capMid
            }
            cg.saveGState()
            cg.textPosition = CGPoint(x: x, y: y)
            CTLineDraw(line, cg)
            cg.restoreGState()
        }
    }

    /// Traces the perimeter of a stadium (or circle when halfStraight == 0) clockwise from 12 o'clock.
    private static func buildClockwiseStadiumPath(
        rect: CGRect,
        radius r: CGFloat,
        halfStraight s: CGFloat,
        fraction: Double
    ) -> CGPath {
        let path = CGMutablePath()
        let semiLen = CGFloat.pi * r
        let totalLen = 4.0 * s + 2.0 * semiLen
        var rem = CGFloat(fraction) * totalLen

        let topCenter = CGPoint(x: rect.midX, y: rect.maxY)
        path.move(to: topCenter)

        if fraction >= 0.9999 {
            return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        }

        // 1. Top-right straight: (midX, maxY) -> (midX + s, maxY)
        if s > 0 && rem > 0 {
            let seg = min(rem, s)
            path.addLine(to: CGPoint(x: rect.midX + seg, y: rect.maxY))
            rem -= seg
        }

        // 2. Right semicircle: center (maxX - r, midY), from +pi/2 clockwise to -pi/2
        if rem > 0 {
            let seg = min(rem, semiLen)
            let angleSweep = seg / r
            let center = CGPoint(x: rect.maxX - r, y: rect.midY)
            path.addArc(
                center: center,
                radius: r,
                startAngle: .pi / 2.0,
                endAngle: .pi / 2.0 - angleSweep,
                clockwise: true
            )
            rem -= seg
        }

        // 3. Bottom straight: (midX + s, minY) -> (midX - s, minY)
        if s > 0 && rem > 0 {
            let seg = min(rem, 2.0 * s)
            path.addLine(to: CGPoint(x: rect.midX + s - seg, y: rect.minY))
            rem -= seg
        }

        // 4. Left semicircle: center (minX + r, midY), from -pi/2 clockwise to -3*pi/2
        if rem > 0 {
            let seg = min(rem, semiLen)
            let angleSweep = seg / r
            let center = CGPoint(x: rect.minX + r, y: rect.midY)
            path.addArc(
                center: center,
                radius: r,
                startAngle: -.pi / 2.0,
                endAngle: -.pi / 2.0 - angleSweep,
                clockwise: true
            )
            rem -= seg
        }

        // 5. Top-left straight: (midX - s, maxY) -> (midX, maxY)
        if s > 0 && rem > 0 {
            let seg = min(rem, s)
            path.addLine(to: CGPoint(x: rect.midX - s + seg, y: rect.maxY))
        }

        return path
    }
}
