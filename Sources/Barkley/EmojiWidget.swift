import AppKit

/// A scrolling row of emoji; tap one to type it. The ones you use most come first.
final class EmojiWidget: NSObject, NSScrubberDataSource, NSScrubberDelegate, NSScrubberFlowLayoutDelegate {
    let button = NSButton()
    var present: (([NSView]) -> Void)?

    private static let itemID = NSUserInterfaceItemIdentifier("emoji")
    private static let recentKey = "recentEmoji"
    private static let everyday: [String] = [
        "👍", "😂", "❤️", "🙏", "🎉", "🔥", "😊", "😅", "🤔", "👀", "✅", "🚀", "💯", "😍", "🙌", "👏",
        "😭", "😎", "🤝", "💪", "✨", "😉", "🥲", "😬", "🙂", "😴", "🤯", "🫡", "👋", "💡", "⚡️", "🐛",
        "📌", "☕️", "🍕", "🎂", "🤖", "🐶", "⭐️", "❌",
    ]
    private var emoji: [String] = []

    override init() {
        super.init()
        button.image = NSImage(systemSymbolName: "face.smiling", accessibilityDescription: "Emoji")
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(tapped)
        button.toolTip = "Emoji"
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 50).isActive = true
    }

    @objc private func tapped() {
        Haptics.shared.tap()
        let recent = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
        emoji = recent + Self.everyday.filter { !recent.contains($0) }

        let scrubber = NSScrubber()
        scrubber.dataSource = self
        scrubber.delegate = self
        scrubber.register(NSScrubberTextItemView.self, forItemIdentifier: Self.itemID)
        scrubber.scrubberLayout = NSScrubberFlowLayout()
        scrubber.mode = .free
        scrubber.selectionBackgroundStyle = .roundedBackground
        scrubber.translatesAutoresizingMaskIntoConstraints = false
        scrubber.widthAnchor.constraint(equalToConstant: 660).isActive = true
        scrubber.heightAnchor.constraint(equalToConstant: 30).isActive = true
        present?([scrubber])
    }

    func numberOfItems(for scrubber: NSScrubber) -> Int { emoji.count }

    func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        let view = scrubber.makeItem(withIdentifier: Self.itemID, owner: nil) as? NSScrubberTextItemView ?? NSScrubberTextItemView()
        view.textField.stringValue = emoji[index]
        view.textField.font = .systemFont(ofSize: 20)
        view.textField.alignment = .center
        return view
    }

    func scrubber(_ scrubber: NSScrubber, layout: NSScrubberFlowLayout, sizeForItemAt itemIndex: Int) -> NSSize {
        NSSize(width: 40, height: 30)
    }

    func scrubber(_ scrubber: NSScrubber, didSelectItemAt selectedIndex: Int) {
        guard emoji.indices.contains(selectedIndex) else { return }
        let picked = emoji[selectedIndex]
        if Keyboard.type(picked) {
            Haptics.shared.tap()
            var recent = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
            recent.removeAll { $0 == picked }
            recent.insert(picked, at: 0)
            UserDefaults.standard.set(Array(recent.prefix(8)), forKey: Self.recentKey)
        }
        scrubber.selectedIndex = -1
    }
}
