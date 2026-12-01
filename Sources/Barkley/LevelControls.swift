import AppKit

/// Brightness and volume, the way Apple's Control Strip does them: touch the icon and slide to
/// change it there and then, or tap it for a full-width slider that closes itself after a few
/// seconds. Volume also has a mute button.
final class LevelControls: NSObject {
    let view = NSStackView()
    /// Shows the slider bar; the bar controller adds a back button.
    var present: (([NSView]) -> Void)?
    var close: (() -> Void)?

    private let brightness = LevelButton(kind: .brightness)
    private let volume = LevelButton(kind: .volume)
    private let mute = NSButton()
    private weak var slider: NSSlider?
    private weak var sliderMute: NSButton?
    private var closeSoon: DispatchWorkItem?
    private static let stayOpen: TimeInterval = 4

    override init() {
        super.init()
        view.orientation = .horizontal
        view.spacing = 6
        for button in [brightness, volume] {
            button.onTap = { [weak self, weak button] in
                guard let self, let button else { return }
                self.openSlider(for: button.kind)
            }
        }
        mute.target = self
        mute.action = #selector(muteTapped)
        mute.imagePosition = .imageOnly
        mute.translatesAutoresizingMaskIntoConstraints = false
        mute.widthAnchor.constraint(equalToConstant: 50).isActive = true
        [brightness, volume, mute].forEach(view.addArrangedSubview)
        refresh()
    }

    /// Picks up changes made elsewhere, like the keyboard's volume keys.
    func refresh() {
        brightness.refresh()
        volume.refresh()
        let muted = SystemVolume.isMuted
        mute.image = NSImage(systemSymbolName: muted ? "speaker.slash.fill" : "speaker.slash", accessibilityDescription: "Mute")
        mute.bezelColor = muted ? NSColor.systemRed.withAlphaComponent(0.5) : nil
        sliderMute?.image = mute.image
        sliderMute?.bezelColor = mute.bezelColor
    }

    @objc private func muteTapped() {
        Haptics.shared.tap()
        SystemVolume.isMuted.toggle()
        refresh()
        keepOpen()
    }

    // MARK: The slider bar

    private func openSlider(for kind: LevelButton.Kind) {
        Haptics.shared.tap()
        let low = NSImageView(image: NSImage(systemSymbolName: kind == .brightness ? "sun.min" : "speaker.fill", accessibilityDescription: nil) ?? NSImage())
        let high = NSImageView(image: NSImage(systemSymbolName: kind == .brightness ? "sun.max.fill" : "speaker.wave.3.fill", accessibilityDescription: nil) ?? NSImage())
        let slider = NSSlider(value: Double(kind.level ?? 0.5), minValue: 0, maxValue: 1, target: self, action: #selector(slid(_:)))
        slider.isContinuous = true
        slider.tag = kind == .brightness ? 0 : 1
        slider.translatesAutoresizingMaskIntoConstraints = false
        slider.widthAnchor.constraint(equalToConstant: 480).isActive = true
        self.slider = slider

        var views: [NSView] = [low, slider, high]
        if kind == .volume {
            let mute = NSButton(title: "", target: self, action: #selector(muteTapped))
            mute.imagePosition = .imageOnly
            sliderMute = mute
            views.append(mute)
        }
        present?(views)
        refresh()
        keepOpen()
    }

    @objc private func slid(_ sender: NSSlider) {
        let kind: LevelButton.Kind = sender.tag == 0 ? .brightness : .volume
        kind.set(Float(sender.doubleValue))
        (kind == .brightness ? brightness : volume).refresh()
        refresh()
        keepOpen()
    }

    /// Closes the slider a few seconds after you stop using it, like Apple's.
    private func keepOpen() {
        closeSoon?.cancel()
        guard slider != nil else { return }
        let close = DispatchWorkItem { [weak self] in
            guard let self, self.slider != nil else { return }
            self.close?()
        }
        closeSoon = close
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.stayOpen, execute: close)
    }
}

/// A brightness or volume icon you can slide a finger on.
final class LevelButton: NSView {
    enum Kind {
        case brightness, volume

        var level: Float? {
            switch self {
            case .brightness: return DisplayBrightness.level
            case .volume: return SystemVolume.level
            }
        }

        func set(_ value: Float) {
            switch self {
            case .brightness:
                if !DisplayBrightness.set(value) { Keyboard.perform(.media(value > 0.5 ? Keyboard.brightnessUp : Keyboard.brightnessDown)) }
            case .volume:
                if !SystemVolume.set(value) { Keyboard.perform(.media(value > 0.5 ? Keyboard.soundUp : Keyboard.soundDown)) }
            }
        }
    }

    let kind: Kind
    var onTap: (() -> Void)?

    private var level: Float = 0.5
    private var startX: CGFloat?
    private var startLevel: Float = 0
    private var sliding = false
    /// How far a finger slides for the whole range, in points.
    private static let fullSlide: CGFloat = 220
    /// Light ticks on the trackpad as the level passes each sixteenth, like the volume keys' steps.
    private var lastStep = -1

    init(kind: Kind) {
        self.kind = kind
        super.init(frame: NSRect(x: 0, y: 0, width: 56, height: 30))
        allowedTouchTypes = [.direct]
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 56).isActive = true
        heightAnchor.constraint(equalToConstant: 30).isActive = true
        toolTip = kind == .brightness ? "Brightness: tap for a slider, or slide" : "Volume: tap for a slider, or slide"
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func refresh() {
        if let value = kind.level, value != level {
            level = value
            needsDisplay = true
        }
    }

    private var symbol: String {
        switch kind {
        case .brightness:
            return level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .volume:
            if SystemVolume.isMuted || level == 0 { return "speaker.slash.fill" }
            return level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6)
        NSColor(white: 1, alpha: 0.2).setFill()
        shape.fill()
        if sliding {
            // While sliding, the button fills to the level.
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            NSColor(white: 1, alpha: 0.35).setFill()
            NSRect(x: 0, y: 0, width: bounds.width * CGFloat(level), height: bounds.height).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(configuration) else { return }
        let tinted = NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            NSColor.white.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        let origin = NSPoint(x: (bounds.width - image.size.width) / 2, y: (bounds.height - image.size.height) / 2)
        tinted.draw(in: NSRect(origin: origin, size: image.size))
    }

    override func touchesBegan(with event: NSEvent) {
        guard let touch = event.touches(matching: .began, in: self).first else { return }
        startX = touch.location(in: self).x
        startLevel = kind.level ?? level
        sliding = false
    }

    override func touchesMoved(with event: NSEvent) {
        guard let startX, let touch = event.touches(matching: .moved, in: self).first else { return }
        let moved = touch.location(in: self).x - startX
        if !sliding, abs(moved) > 6 {
            sliding = true
            lastStep = Int(startLevel * 16)
        }
        guard sliding else { return }
        level = max(0, min(1, startLevel + Float(moved / Self.fullSlide)))
        kind.set(level)
        let step = Int(level * 16)
        if step != lastStep {
            lastStep = step
            Haptics.shared.play(.light)
        }
        needsDisplay = true
    }

    override func touchesEnded(with event: NSEvent) {
        if !sliding, startX != nil { onTap?() }
        finish()
    }

    override func touchesCancelled(with event: NSEvent) {
        finish()
    }

    private func finish() {
        startX = nil
        sliding = false
        refresh()
        needsDisplay = true
    }
}
