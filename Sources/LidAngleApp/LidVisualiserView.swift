import AppKit

final class LidVisualiserView: NSView {
    var angle: CGFloat = 105 {
        didSet { needsDisplay = true }
    }
    var strokeScale: CGFloat = 1 {
        didSet { needsDisplay = true }
    }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let bounds = bounds.insetBy(dx: 12 * strokeScale, dy: 12 * strokeScale)
        let lineWidth = max(9, 12 * strokeScale)
        let baseHeight = max(12, 16 * strokeScale)
        let hingeRadius = max(6, 7 * strokeScale)
        let screenLength = max(90 * strokeScale, min(bounds.height * 0.82, bounds.width * 0.46))
        let hingeInset = min(
            max(screenLength * 0.9 + lineWidth, bounds.width * 0.28),
            bounds.width - screenLength - lineWidth
        )
        let hinge = CGPoint(
            x: bounds.minX + hingeInset,
            y: bounds.maxY - max(24, 28 * strokeScale)
        )
        let radians = angle * .pi / 180
        let xDirection = cos(radians)
        let yDirection = sin(radians)
        let end = CGPoint(
            x: hinge.x + xDirection * screenLength,
            y: hinge.y - yDirection * screenLength
        )

        let baseTail = max(6, 8 * strokeScale)
        let baseWidth = min(screenLength + baseTail, bounds.maxX - hinge.x - lineWidth * 0.35)
        let baseRect = NSRect(
            x: hinge.x,
            y: hinge.y,
            width: baseWidth,
            height: baseHeight
        )

        NSColor.separatorColor.setFill()
        NSBezierPath(roundedRect: baseRect, xRadius: 4 * strokeScale, yRadius: 4 * strokeScale).fill()

        NSColor.controlAccentColor.setFill()
        NSBezierPath(
            ovalIn: NSRect(
                x: hinge.x - hingeRadius,
                y: hinge.y - hingeRadius,
                width: hingeRadius * 2,
                height: hingeRadius * 2
            )
        ).fill()

        let lidPath = NSBezierPath()
        lidPath.lineWidth = lineWidth
        lidPath.lineCapStyle = .round
        NSColor.labelColor.withAlphaComponent(0.88).setStroke()
        lidPath.move(to: hinge)
        lidPath.line(to: end)
        lidPath.stroke()

        let highlightPath = NSBezierPath()
        highlightPath.lineWidth = max(2, 3.5 * strokeScale)
        highlightPath.lineCapStyle = .round
        NSColor.white.withAlphaComponent(0.28).setStroke()
        let inset = min(screenLength * 0.14, 18 * strokeScale)
        let innerStart = CGPoint(
            x: hinge.x + xDirection * inset,
            y: hinge.y - yDirection * inset
        )
        let innerEnd = CGPoint(
            x: hinge.x + xDirection * (screenLength - inset),
            y: hinge.y - yDirection * (screenLength - inset)
        )
        highlightPath.move(to: innerStart)
        highlightPath.line(to: innerEnd)
        highlightPath.stroke()
    }
}
