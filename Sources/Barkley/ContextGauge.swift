import AppKit

/// A small ring showing how full Claude's context window is, with the percentage inside. Green,
/// then yellow past half, then red past 80%, when it's time for a fresh session or /compact.
final class ContextGauge: NSView {
    var used: Double = 0 {
        didSet { if used != oldValue { needsDisplay = true } }
    }

    override var intrinsicContentSize: NSSize { NSSize(width: 26, height: 26) }

    override func draw(_ dirtyRect: NSRect) {
        let size: CGFloat = 24
        let ring = NSRect(x: (bounds.width - size) / 2, y: (bounds.height - size) / 2, width: size, height: size).insetBy(dx: 1.5, dy: 1.5)
        let track = NSBezierPath(ovalIn: ring)
        track.lineWidth = 2.5
        NSColor(white: 1, alpha: 0.18).setStroke()
        track.stroke()

        let color: NSColor = used >= 0.8 ? .systemRed : used >= 0.5 ? .systemYellow : .systemGreen
        let arc = NSBezierPath()
        let centre = NSPoint(x: ring.midX, y: ring.midY)
        arc.appendArc(withCenter: centre, radius: ring.width / 2, startAngle: 90, endAngle: 90 - 360 * CGFloat(min(1, max(0, used))), clockwise: true)
        arc.lineWidth = 2.5
        arc.lineCapStyle = .round
        color.setStroke()
        arc.stroke()

        let text = "\(Int((used * 100).rounded()))" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold),
            .foregroundColor: NSColor.labelColor,
        ]
        let textSize = text.size(withAttributes: attributes)
        text.draw(at: NSPoint(x: centre.x - textSize.width / 2, y: centre.y - textSize.height / 2), withAttributes: attributes)
    }
}
