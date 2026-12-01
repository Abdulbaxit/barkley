import AppKit

/// Barkley on the Touch Bar. Reads touches directly rather than acting like a button, so he can
/// tell a tap from a long press, and follow a finger that slides along the bar.
final class MascotView: NSView {
    var image: NSImage? {
        didSet {
            if image?.size != oldValue?.size { invalidateIntrinsicContentSize() }
            needsDisplay = true
        }
    }

    var onTap: (() -> Void)?
    /// Where the finger is, in points from his middle; negative is to his left.
    var onFollow: ((CGFloat) -> Void)?
    var onFollowEnd: (() -> Void)?
    var onLongPress: (() -> Void)?

    private var start: CGFloat?
    private var following = false
    private var pressedLong = false
    private var longPress: DispatchWorkItem?
    private static let slop: CGFloat = 6

    override init(frame: NSRect) {
        super.init(frame: frame)
        allowedTouchTypes = [.direct]
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        allowedTouchTypes = [.direct]
    }

    override var intrinsicContentSize: NSSize {
        image?.size ?? NSSize(width: 60, height: 30)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let image else { return }
        let origin = NSPoint(x: (bounds.width - image.size.width) / 2, y: (bounds.height - image.size.height) / 2)
        image.draw(in: NSRect(origin: origin, size: image.size))
    }

    override func touchesBegan(with event: NSEvent) {
        guard let touch = event.touches(matching: .began, in: self).first else { return }
        start = touch.location(in: self).x
        following = false
        pressedLong = false
        longPress?.cancel()
        let press = DispatchWorkItem { [weak self] in
            guard let self, !self.following else { return }
            self.pressedLong = true
            self.onLongPress?()
        }
        longPress = press
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: press)
    }

    override func touchesMoved(with event: NSEvent) {
        guard let start, let touch = event.touches(matching: .moved, in: self).first else { return }
        let x = touch.location(in: self).x
        if !following, abs(x - start) > Self.slop, !pressedLong {
            following = true
            longPress?.cancel()
        }
        if following { onFollow?(x - bounds.midX) }
    }

    override func touchesEnded(with event: NSEvent) {
        finish(tapped: true)
    }

    override func touchesCancelled(with event: NSEvent) {
        finish(tapped: false)
    }

    private func finish(tapped: Bool) {
        longPress?.cancel()
        if following {
            onFollowEnd?()
        } else if tapped, !pressedLong, start != nil {
            onTap?()
        }
        start = nil
        following = false
        pressedLong = false
    }
}
