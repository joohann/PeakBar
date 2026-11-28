import AppKit

/// Draws what is shown in the menu bar, after the icon plan in Figma: a green (off-peak) or red (peak)
/// dot; from 75% weekly usage an arc around it that fills with the week (orange, red from 90%); a red
/// circle with a white cross once the week is used up; and during a Claude disruption a yellow caution
/// triangle before it all. One image, because a menu bar label shows a single image.
enum MenuBarIcon {
    private static let side: CGFloat = 16
    private static let gap: CGFloat = 3

    private static let offPeak = NSColor(srgbRed: 0x1B / 255, green: 0x96 / 255, blue: 0x6A / 255, alpha: 1)
    private static let red = NSColor(srgbRed: 0xD2 / 255, green: 0x3E / 255, blue: 0x49 / 255, alpha: 1)
    private static let orange = NSColor(srgbRed: 0xCE / 255, green: 0x83 / 255, blue: 0x0B / 255, alpha: 1)
    private static let track = NSColor(srgbRed: 0xE5 / 255, green: 0xE9 / 255, blue: 0xEA / 255, alpha: 1)
    private static let line: CGFloat = 4 / 3

    /// - Parameters:
    ///   - week: weekly usage (0…1) to draw as an arc, or nil for no arc.
    ///   - full: the weekly limit is used up; the cross replaces the dot.
    static func image(for indicator: StatusModel.Indicator, week: Double? = nil,
                      caution: Bool = false, full: Bool = false) -> NSImage {
        let triangle = caution ? cautionSymbol() : nil
        let width = side + (triangle.map { $0.size.width + gap } ?? 0)
        let image = NSImage(size: NSSize(width: width, height: side), flipped: false) { _ in
            var x: CGFloat = 0
            if let triangle {
                let s = triangle.size
                triangle.draw(in: NSRect(x: 0, y: (side - s.height) / 2, width: s.width, height: s.height))
                x = s.width + gap
            }
            let rect = NSRect(x: x, y: 0, width: side, height: side)
            if full {
                drawCross(in: rect)
            } else {
                if let week { drawArc(week, in: rect) }
                (indicator == .peak ? red : offPeak).setFill()
                NSBezierPath(ovalIn: rect.insetBy(dx: 4, dy: 4)).fill()
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// A light track with the used part of the week on top, clockwise from twelve o'clock.
    private static func drawArc(_ used: Double, in rect: NSRect) {
        let center = NSPoint(x: rect.midX, y: rect.midY)
        let radius = side / 2 - line  // 6.67 on a 16 pt icon, as in Figma
        let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius,
                                               width: 2 * radius, height: 2 * radius))
        ring.lineWidth = line
        track.setStroke()
        ring.stroke()
        let arc = NSBezierPath()
        arc.appendArc(withCenter: center, radius: radius, startAngle: 90,
                      endAngle: 90 - 360 * CGFloat(used), clockwise: true)
        arc.lineWidth = line
        (used >= 0.9 ? red : orange).setStroke()
        arc.stroke()
    }

    /// A red circle with a white cross: nothing left this week.
    private static func drawCross(in rect: NSRect) {
        red.setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 2 / 3, dy: 2 / 3)).fill()
        let arm = rect.insetBy(dx: 17 / 3, dy: 17 / 3)
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: arm.minX, y: arm.minY))
        cross.line(to: NSPoint(x: arm.maxX, y: arm.maxY))
        cross.move(to: NSPoint(x: arm.minX, y: arm.maxY))
        cross.line(to: NSPoint(x: arm.maxX, y: arm.minY))
        cross.lineWidth = line
        cross.lineCapStyle = .round
        NSColor.white.setStroke()
        cross.stroke()
    }

    /// The system caution sign: a yellow triangle with a dark exclamation mark, readable on light and dark bars.
    private static func cautionSymbol() -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            .applying(.init(paletteColors: [.black, .systemYellow]))
        return NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
    }
}
