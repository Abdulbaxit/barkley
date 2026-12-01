import AppKit

/// Barkley, the little robot who lives on the Touch Bar. His screen face shows how things are
/// going: blue when calm, orange while Claude works, red when you're needed, green when done.
/// Drawn as shapes, so he's sharp at every size from the Touch Bar to the Dock.
enum Mascot {
    enum Mood {
        case calm, busy, alert, happy, sleepy, lookLeft, lookRight
        /// Heart eyes, when you pet him.
        case love
        /// Sparkly eyes, when something finishes well.
        case starry
        /// Faces for when you tap him.
        case wink, dizzy, surprised
        /// When one of Claude's commands fails.
        case worried
        /// Late at night: heavy eyelids, and now and then a yawn.
        case drowsy, yawn
    }

    /// What he's wearing, by the calendar (see `Outfits`).
    enum Outfit: String {
        case none, santaHat, partyHat, sunglasses
    }

    private enum Eyes {
        case pills, arcs, circles, lines, hearts, stars, crosses
        /// Left eye open, right eye closed.
        case wink
        /// Half closed, under heavy lids.
        case half
    }

    private enum Mouth {
        case smile, grin, oh, flat, wavy, yawn
    }

    private struct Face {
        let screen: NSColor
        let eyes: Eyes
        let mouth: Mouth
        /// Sideways shift of the eyes, as a share of the face's width.
        var gaze: CGFloat = 0
        /// Worried eyebrows.
        var brows = false
    }

    private static func face(_ mood: Mood) -> Face {
        switch mood {
        case .calm: return Face(screen: rgb(0xA9DCF5), eyes: .pills, mouth: .smile)
        case .busy: return Face(screen: rgb(0xFFD29E), eyes: .pills, mouth: .flat, gaze: 0.035)
        case .alert: return Face(screen: rgb(0xFF9A8F), eyes: .circles, mouth: .oh)
        case .happy: return Face(screen: rgb(0xA8E6A1), eyes: .arcs, mouth: .grin)
        case .sleepy: return Face(screen: rgb(0x8FA3B3), eyes: .lines, mouth: .flat)
        case .lookLeft: return Face(screen: rgb(0xA9DCF5), eyes: .pills, mouth: .smile, gaze: -0.045)
        case .lookRight: return Face(screen: rgb(0xA9DCF5), eyes: .pills, mouth: .smile, gaze: 0.045)
        case .love: return Face(screen: rgb(0xFFC9DA), eyes: .hearts, mouth: .grin)
        case .starry: return Face(screen: rgb(0xA8E6A1), eyes: .stars, mouth: .grin)
        case .wink: return Face(screen: rgb(0xA9DCF5), eyes: .wink, mouth: .grin)
        case .dizzy: return Face(screen: rgb(0xD9C8FF), eyes: .crosses, mouth: .oh)
        case .surprised: return Face(screen: rgb(0xA9DCF5), eyes: .circles, mouth: .oh)
        case .worried: return Face(screen: rgb(0xF7E39B), eyes: .pills, mouth: .wavy, brows: true)
        case .drowsy: return Face(screen: rgb(0x9DB8CC), eyes: .half, mouth: .flat)
        case .yawn: return Face(screen: rgb(0x9DB8CC), eyes: .lines, mouth: .yawn)
        }
    }

    private static let ink = rgb(0x3B4250)
    private static let eyeYellow = rgb(0xFFD23F)

    /// How wide his head is for its height. The face keeps its size; only the head and screen
    /// stretch. Original is the shape he was first drawn with.
    enum Shape: String, CaseIterable {
        case original, wide, wider

        var ratio: CGFloat {
            switch self {
            case .original: return 1.22
            case .wide: return 1.42
            case .wider: return 1.7
            }
        }

        var title: String {
            switch self {
            case .original: return "Original"
            case .wide: return "Wide"
            case .wider: return "Wider"
            }
        }
    }

    /// Chosen in Settings.
    static var shape: Shape = .wider

    /// His face is designed on the original frame, 1.22 times as wide as it is tall.
    private static let faceWidth = Shape.original.ratio

    /// How his whole body is posed: moved, tilted and squashed. Distances are shares of his
    /// height, so a pose looks the same at every size.
    struct Pose: Equatable {
        /// Sideways; right is positive.
        var dx: CGFloat = 0
        /// Up is positive.
        var lift: CGFloat = 0
        /// Degrees; positive leans him to the right.
        var tilt: CGFloat = 0
        /// Positive is flatter and wider, negative taller and thinner.
        var squash: CGFloat = 0

        static let still = Pose()

        func blended(to other: Pose, by f: CGFloat) -> Pose {
            Pose(dx: dx + (other.dx - dx) * f, lift: lift + (other.lift - lift) * f,
                 tilt: tilt + (other.tilt - tilt) * f, squash: squash + (other.squash - squash) * f)
        }

        /// Moves, tilts and squashes the drawing around the bottom of his head, so he stays
        /// standing on it.
        func transform(in body: NSRect) -> NSAffineTransform {
            let h = body.height
            // The drawing is flipped: y grows downwards, and a positive angle turns clockwise.
            let base = NSPoint(x: body.midX, y: body.minY + 0.95 * h)
            let t = NSAffineTransform()
            t.translateX(by: base.x + dx * h, yBy: base.y - lift * h)
            t.rotate(byDegrees: tilt)
            t.scaleX(by: 1 + squash * 0.7, yBy: 1 - squash)
            t.translateX(by: -base.x, yBy: -base.y)
            return t
        }
    }

    /// Room on each side of the Touch Bar image, as a share of his height, so tilts and wiggles
    /// aren't cut off.
    static let moveRoom: CGFloat = 0.12

    /// The default height fills the Touch Bar, which is 30 points tall.
    /// `gaze` moves his eyes sideways, from -1 (all the way left) to 1, on top of the mood's own.
    static func image(_ mood: Mood = .calm, blinking: Bool = false, gaze: CGFloat = 0, outfit: Outfit = .none,
                      pose: Pose = .still, height: CGFloat = 30, shape: Shape = Mascot.shape, room: CGFloat = 0) -> NSImage {
        let bodyWidth = (height * shape.ratio).rounded()
        let side = (height * room).rounded()
        let size = NSSize(width: bodyWidth + 2 * side, height: height)
        return NSImage(size: size, flipped: true) { _ in
            let body = NSRect(x: side, y: 0, width: bodyWidth, height: height)
            NSGraphicsContext.saveGraphicsState()
            pose.transform(in: body).concat()
            draw(mood, blinking: blinking, gaze: gaze, outfit: outfit, in: body)
            NSGraphicsContext.restoreGraphicsState()
            return true
        }
    }

    static func draw(_ mood: Mood, blinking: Bool = false, gaze: CGFloat = 0, outfit: Outfit = .none, in rect: NSRect) {
        let w = rect.width, h = rect.height
        let u = h * faceWidth
        var face = face(mood)
        face.gaze += max(-1, min(1, gaze)) * 0.05
        let line = max(1, h * 0.045)

        // Features are placed in face units (fractions of `u`) around the centre; the frame is
        // anchored to the edges, so it takes up the extra width.
        func cx(_ f: CGFloat) -> CGFloat { rect.midX + (f - 0.5) * u }
        func edge(_ f: CGFloat) -> CGFloat { f * u }
        func y(_ f: CGFloat) -> CGFloat { rect.minY + f * h }
        func p(_ x: CGFloat, _ yf: CGFloat) -> NSPoint { NSPoint(x: cx(x), y: y(yf)) }
        func box(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> NSRect {
            NSRect(x: cx(x1), y: y(y1), width: (x2 - x1) * u, height: (y2 - y1) * h)
        }
        func frame(inset: CGFloat, _ y1: CGFloat, _ y2: CGFloat) -> NSRect {
            NSRect(x: rect.minX + edge(inset), y: y(y1), width: w - 2 * edge(inset), height: (y2 - y1) * h)
        }
        func stroke(_ path: NSBezierPath, _ color: NSColor, _ width: CGFloat) {
            color.setStroke()
            path.lineWidth = width
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
        }

        // Ear pieces
        rgb(0x8A93A3).setFill()
        let earWidth = edge(0.14)
        for x in [rect.minX + edge(0.02), rect.maxX - edge(0.02) - earWidth] {
            let ear = NSRect(x: x, y: y(0.30), width: earWidth, height: 0.40 * h)
            NSBezierPath(roundedRect: ear, xRadius: h * 0.06, yRadius: h * 0.06).fill()
        }

        // Head
        let head = NSBezierPath(roundedRect: frame(inset: 0.11, 0.05, 0.95), xRadius: h * 0.24, yRadius: h * 0.24)
        rgb(0xEEF2F7).setFill()
        head.fill()
        stroke(head, rgb(0xB8C1CD), line * 0.7)

        // Screen
        let screen = NSBezierPath(roundedRect: frame(inset: 0.22, 0.16, 0.66), xRadius: h * 0.13, yRadius: h * 0.13)
        face.screen.setFill()
        screen.fill()
        stroke(screen, ink.withAlphaComponent(0.5), line * 0.6)

        // Eyes
        let eyeY: CGFloat = 0.39
        for (index, x) in [0.40 + face.gaze, 0.60 + face.gaze].enumerated() {
            let style = face.eyes == .wink ? (index == 0 ? Eyes.pills : .arcs) : face.eyes
            switch blinking ? .lines : style {
            case .wink:
                break
            case .half:
                // The lower half of a pill, under a lid.
                let eye = NSBezierPath(roundedRect: box(x - 0.035, eyeY - 0.01, x + 0.035, eyeY + 0.10), xRadius: u * 0.03, yRadius: u * 0.03)
                eyeYellow.setFill()
                eye.fill()
                stroke(eye, ink, line * 0.6)
                let lid = NSBezierPath()
                lid.move(to: p(x - 0.05, eyeY - 0.01))
                lid.line(to: p(x + 0.05, eyeY - 0.01))
                stroke(lid, ink, line)
            case .crosses:
                for (from, to) in [(p(x - 0.04, eyeY - 0.07), p(x + 0.04, eyeY + 0.07)),
                                   (p(x - 0.04, eyeY + 0.07), p(x + 0.04, eyeY - 0.07))] {
                    let cross = NSBezierPath()
                    cross.move(to: from)
                    cross.line(to: to)
                    stroke(cross, ink, line)
                }
            case .pills:
                let eye = NSBezierPath(roundedRect: box(x - 0.035, eyeY - 0.10, x + 0.035, eyeY + 0.10), xRadius: u * 0.035, yRadius: u * 0.035)
                eyeYellow.setFill()
                eye.fill()
                stroke(eye, ink, line * 0.6)
            case .circles:
                let eye = NSBezierPath(ovalIn: box(x - 0.055, eyeY - 0.075, x + 0.055, eyeY + 0.10))
                eyeYellow.setFill()
                eye.fill()
                stroke(eye, ink, line * 0.6)
            case .arcs:
                let eye = NSBezierPath()
                eye.move(to: p(x - 0.05, eyeY + 0.05))
                eye.curve(to: p(x + 0.05, eyeY + 0.05), controlPoint1: p(x - 0.04, eyeY - 0.09), controlPoint2: p(x + 0.04, eyeY - 0.09))
                stroke(eye, ink, line)
            case .lines:
                let eye = NSBezierPath()
                eye.move(to: p(x - 0.045, eyeY + 0.01))
                eye.line(to: p(x + 0.045, eyeY + 0.01))
                stroke(eye, ink, line)
            case .hearts:
                // Two round lobes and a point, filled as one heart.
                let r = u * 0.032
                let centre = p(x, eyeY)
                rgb(0xFF4F7B).setFill()
                for dx in [-r, r] {
                    NSBezierPath(ovalIn: NSRect(x: centre.x + dx - r * 1.05, y: centre.y - r * 1.55, width: r * 2.1, height: r * 2.1)).fill()
                }
                let point = NSBezierPath()
                point.move(to: NSPoint(x: centre.x - r * 2.0, y: centre.y - r * 0.2))
                point.line(to: NSPoint(x: centre.x + r * 2.0, y: centre.y - r * 0.2))
                point.line(to: NSPoint(x: centre.x, y: centre.y + r * 2.0))
                point.close()
                point.fill()
            case .stars:
                // A four-pointed sparkle, like ✦: long points with a fat middle.
                let r = u * 0.07
                let centre = p(x, eyeY)
                let star = NSBezierPath()
                for i in 0..<8 {
                    let angle = -CGFloat.pi / 2 + CGFloat(i) * .pi / 4
                    let reach = i.isMultiple(of: 2) ? r : r * 0.38
                    let point = NSPoint(x: centre.x + cos(angle) * reach, y: centre.y + sin(angle) * reach)
                    i == 0 ? star.move(to: point) : star.line(to: point)
                }
                star.close()
                eyeYellow.setFill()
                star.fill()
                stroke(star, ink, line * 0.6)
            }
        }

        if face.brows && !blinking {
            // Raised at the inner ends.
            for (outer, inner) in [(0.35 + face.gaze, 0.43 + face.gaze), (0.65 + face.gaze, 0.57 + face.gaze)] {
                let brow = NSBezierPath()
                brow.move(to: p(outer, eyeY - 0.15))
                brow.line(to: p(inner, eyeY - 0.21))
                stroke(brow, ink, line * 0.9)
            }
        }

        // Mouth
        let mouthY: CGFloat = 0.53
        let mouth: NSBezierPath
        switch face.mouth {
        case .wavy:
            mouth = NSBezierPath()
            mouth.move(to: p(0.44, mouthY + 0.03))
            mouth.curve(to: p(0.50, mouthY + 0.03), controlPoint1: p(0.46, mouthY - 0.03), controlPoint2: p(0.48, mouthY - 0.03))
            mouth.curve(to: p(0.56, mouthY + 0.03), controlPoint1: p(0.52, mouthY + 0.09), controlPoint2: p(0.54, mouthY + 0.09))
        case .yawn:
            mouth = NSBezierPath(ovalIn: box(0.465, mouthY - 0.06, 0.535, mouthY + 0.08))
            ink.withAlphaComponent(0.85).setFill()
            mouth.fill()
        case .smile:
            mouth = NSBezierPath()
            mouth.move(to: p(0.44, mouthY))
            mouth.curve(to: p(0.56, mouthY), controlPoint1: p(0.46, mouthY + 0.07), controlPoint2: p(0.54, mouthY + 0.07))
        case .grin:
            mouth = NSBezierPath()
            mouth.move(to: p(0.41, mouthY - 0.01))
            mouth.curve(to: p(0.59, mouthY - 0.01), controlPoint1: p(0.44, mouthY + 0.10), controlPoint2: p(0.56, mouthY + 0.10))
        case .oh:
            mouth = NSBezierPath(ovalIn: box(0.475, mouthY - 0.035, 0.525, mouthY + 0.05))
        case .flat:
            mouth = NSBezierPath()
            mouth.move(to: p(0.46, mouthY + 0.02))
            mouth.line(to: p(0.54, mouthY + 0.02))
        }
        stroke(mouth, ink, line)

        // Vents under the screen
        for x in [0.33, 0.38, 0.62, 0.67] {
            let vent = NSBezierPath()
            vent.move(to: p(x, 0.76))
            vent.line(to: p(x, 0.86))
            stroke(vent, rgb(0xA3ACB9), line * 0.7)
        }

        drawOutfit(outfit, face: face, in: rect, head: frame(inset: 0.11, 0.05, 0.95), eyeY: eyeY, place: p, box: box)
    }

    /// Hats sit on the top corners of his head and lean outwards, because the Touch Bar has no
    /// room above him. Sunglasses only cover ordinary eyes, so hearts, stars and winks still show.
    private static func drawOutfit(
        _ outfit: Outfit, face: Face, in rect: NSRect, head: NSRect, eyeY: CGFloat,
        place p: (CGFloat, CGFloat) -> NSPoint, box: (CGFloat, CGFloat, CGFloat, CGFloat) -> NSRect
    ) {
        let h = rect.height
        let thin = max(0.6, h * 0.025)
        func y(_ f: CGFloat) -> CGFloat { rect.minY + f * h }

        switch outfit {
        case .none:
            return

        case .santaHat:
            // A red cap over the left of his head, its tip flopping down past his ear.
            let left = head.minX + head.width * 0.03
            let right = head.minX + head.width * 0.58
            let tip = NSPoint(x: head.minX - 0.05 * h, y: y(0.56))
            let cap = NSBezierPath()
            cap.move(to: NSPoint(x: right - 0.03 * h, y: y(0.16)))
            cap.curve(to: NSPoint(x: left + (right - left) * 0.35, y: y(0.0)),
                      controlPoint1: NSPoint(x: right - 0.06 * h, y: y(0.0)),
                      controlPoint2: NSPoint(x: left + (right - left) * 0.6, y: y(-0.02)))
            cap.curve(to: tip,
                      controlPoint1: NSPoint(x: left - 0.02 * h, y: y(0.01)),
                      controlPoint2: NSPoint(x: tip.x - 0.06 * h, y: tip.y - 0.22 * h))
            cap.curve(to: NSPoint(x: left + 0.10 * h, y: y(0.2)),
                      controlPoint1: NSPoint(x: tip.x + 0.10 * h, y: tip.y - 0.18 * h),
                      controlPoint2: NSPoint(x: left + 0.02 * h, y: y(0.26)))
            cap.close()
            rgb(0xE53935).setFill()
            cap.fill()
            rgb(0xA61B1B).setStroke()
            cap.lineWidth = thin
            cap.stroke()

            let band = NSBezierPath(roundedRect: NSRect(x: left, y: y(0.10), width: right - left, height: 0.12 * h),
                                    xRadius: 0.06 * h, yRadius: 0.06 * h)
            let pompom = NSBezierPath(ovalIn: NSRect(x: tip.x - 0.08 * h, y: tip.y - 0.08 * h, width: 0.16 * h, height: 0.16 * h))
            for fur in [band, pompom] {
                NSColor.white.setFill()
                fur.fill()
                rgb(0xC9D1DC).setStroke()
                fur.lineWidth = thin
                fur.stroke()
            }

        case .partyHat:
            // A striped cone on his right corner, leaning out to the right.
            let base = NSPoint(x: head.maxX - 0.26 * h, y: y(0.25))
            let lean = CGFloat(55) * .pi / 180
            let up = NSPoint(x: sin(lean), y: -cos(lean))
            let across = NSPoint(x: cos(lean), y: sin(lean))
            let height = 0.42 * h, halfWidth = 0.17 * h
            let apex = NSPoint(x: base.x + up.x * height, y: base.y + up.y * height)
            let cone = NSBezierPath()
            cone.move(to: NSPoint(x: base.x - across.x * halfWidth, y: base.y - across.y * halfWidth))
            cone.line(to: apex)
            cone.line(to: NSPoint(x: base.x + across.x * halfWidth, y: base.y + across.y * halfWidth))
            cone.close()
            rgb(0x8E6CFF).setFill()
            cone.fill()

            NSGraphicsContext.saveGraphicsState()
            cone.addClip()
            for share in [0.3, 0.62] as [CGFloat] {
                let centre = NSPoint(x: base.x + up.x * height * share, y: base.y + up.y * height * share)
                let stripe = NSBezierPath()
                stripe.move(to: NSPoint(x: centre.x - across.x * h, y: centre.y - across.y * h))
                stripe.line(to: NSPoint(x: centre.x + across.x * h, y: centre.y + across.y * h))
                rgb(0xFFD23F).setStroke()
                stripe.lineWidth = 0.07 * h
                stripe.stroke()
            }
            NSGraphicsContext.restoreGraphicsState()

            rgb(0x5B3FD1).setStroke()
            cone.lineWidth = thin
            cone.stroke()
            let pompom = NSBezierPath(ovalIn: NSRect(x: apex.x - 0.06 * h, y: apex.y - 0.06 * h, width: 0.12 * h, height: 0.12 * h))
            rgb(0xFF5C8A).setFill()
            pompom.fill()

        case .sunglasses:
            guard [.pills, .circles, .arcs, .half, .lines].contains(face.eyes) else { return }
            for x in [0.40, 0.60] as [CGFloat] {
                let lens = NSBezierPath(roundedRect: box(x - 0.075, eyeY - 0.10, x + 0.075, eyeY + 0.09),
                                        xRadius: h * 0.06, yRadius: h * 0.06)
                rgb(0x1E2430).setFill()
                lens.fill()
                let glint = NSBezierPath()
                glint.move(to: p(x - 0.045, eyeY - 0.04))
                glint.line(to: p(x - 0.015, eyeY - 0.07))
                NSColor.white.withAlphaComponent(0.7).setStroke()
                glint.lineWidth = thin
                glint.lineCapStyle = .round
                glint.stroke()
            }
            let bridge = NSBezierPath()
            bridge.move(to: p(0.475, eyeY - 0.05))
            bridge.line(to: p(0.525, eyeY - 0.05))
            rgb(0x1E2430).setStroke()
            bridge.lineWidth = thin * 1.6
            bridge.stroke()
        }
    }

    private static func rgb(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
