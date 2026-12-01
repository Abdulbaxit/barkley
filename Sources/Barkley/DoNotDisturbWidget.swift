import AppKit

/// Turns Do Not Disturb on and off. macOS has no public way for apps to do that, so it runs a
/// Shortcut you make once: "Barkley Do Not Disturb", with a single "Set Focus" action set to
/// turn Do Not Disturb on or off ("Toggle").
final class DoNotDisturbWidget: NSObject {
    static let shortcutName = "Barkley Do Not Disturb"

    let button = NSButton()
    /// Called when the Shortcut doesn't exist yet, to explain how to make it.
    var onMissingShortcut: (() -> Void)?
    /// macOS doesn't let apps read whether a Focus is on, so this follows Barkley's own taps.
    private var isOn = false

    override init() {
        super.init()
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(tapped)
        button.toolTip = "Do Not Disturb"
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 50).isActive = true
        showState()
    }

    @objc private func tapped() {
        Haptics.shared.tap()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Shell.run("/usr/bin/shortcuts", ["run", Self.shortcutName], timeout: 15)
            DispatchQueue.main.async {
                if result?.status == 0 {
                    self.isOn.toggle()
                    self.showState()
                } else {
                    Haptics.shared.alert()
                    self.onMissingShortcut?()
                }
            }
        }
    }

    private func showState() {
        button.image = NSImage(systemSymbolName: isOn ? "moon.fill" : "moon", accessibilityDescription: "Do Not Disturb")
        button.bezelColor = isOn ? NSColor.systemIndigo.withAlphaComponent(0.6) : nil
    }
}
