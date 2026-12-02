import AppKit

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
