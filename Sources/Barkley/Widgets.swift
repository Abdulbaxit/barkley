import AppKit

/// A Touch Bar button that fills from left to right, for the focus timer.
final class ProgressButton: NSButton {
    var progress: Double = 0 {
        didSet { needsDisplay = true }
    }
    var fillColor: NSColor = .systemOrange {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6)
        NSColor(white: 1, alpha: 0.16).setFill()
        shape.fill()
        if progress > 0 {
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            fillColor.withAlphaComponent(0.8).setFill()
            NSRect(x: 0, y: 0, width: bounds.width * min(1, progress), height: bounds.height).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        super.draw(dirtyRect)
    }
}

/// A second bar Barkley shows in place of its own, e.g. the list of Docker containers, with a
/// back button first.
final class DetailBar: NSObject, NSTouchBarDelegate {
    private static let itemID = NSTouchBarItem.Identifier("io.github.abdulbaxit.barkley.detail")
    let touchBar = NSTouchBar()
    private let views: [NSView]

    init(views: [NSView]) {
        self.views = views
        super.init()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [Self.itemID]
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: identifier)
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        item.view = stack
        return item
    }
}
