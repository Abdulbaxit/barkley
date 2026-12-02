import AppKit

/// Draws what Barkley wears. The Touch Bar has no room above him, so hats either hug the top
/// of his head or sit on a corner leaning out; everything else goes on his face, sides or front.
extension Mascot {
    struct BodyPalette {
        let fill: NSColor
        let edge: NSColor
        let ear: NSColor
        let vent: NSColor
    }

    static func palette(_ colour: Look.BodyColour) -> BodyPalette {
        switch colour {
        case .silver: return BodyPalette(fill: rgb(0xEEF2F7), edge: rgb(0xB8C1CD), ear: rgb(0x8A93A3), vent: rgb(0xA3ACB9))
        case .black: return BodyPalette(fill: rgb(0x2E3440), edge: rgb(0x1A1F27), ear: rgb(0x4C5566), vent: rgb(0x6B7485))
        case .cobalt: return BodyPalette(fill: rgb(0x4A78D9), edge: rgb(0x2E55A8), ear: rgb(0x2B4C9B), vent: rgb(0xA9C1F2))
        case .pink: return BodyPalette(fill: rgb(0xF8CFE0), edge: rgb(0xD995B3), ear: rgb(0xC77D9E), vent: rgb(0xE3A9C2))
        case .gold: return BodyPalette(fill: rgb(0xF3D88B), edge: rgb(0xC9A23F), ear: rgb(0xB08B33), vent: rgb(0xD8BC67))
        }
    }

    static func eyeColour(_ colour: Look.EyeColour) -> NSColor {
        switch colour {
        case .yellow: return rgb(0xFFD23F)
        case .green: return rgb(0x57D98C)
        case .blue: return rgb(0x6CC4FF)
        case .pink: return rgb(0xFF8FB8)
        case .white: return rgb(0xF4F7FB)
        }
    }

    /// Everything worn, drawn over the robot in his body's space (y grows downwards).
    static func drawWardrobe(
        _ look: Look, face: Face, in rect: NSRect, head: NSRect, eyeY: CGFloat, line: CGFloat,
        place p: (CGFloat, CGFloat) -> NSPoint, box: (CGFloat, CGFloat, CGFloat, CGFloat) -> NSRect
    ) {
        let h = rect.height
        let thin = max(0.6, h * 0.025)
        func y(_ f: CGFloat) -> CGFloat { rect.minY + f * h }
        func fill(_ path: NSBezierPath, _ colour: NSColor, edge: NSColor? = nil, width: CGFloat = thin) {
            colour.setFill()
            path.fill()
            if let edge {
                edge.setStroke()
                path.lineWidth = width
                path.lineJoinStyle = .round
                path.stroke()
            }
        }
        func line(from a: NSPoint, to b: NSPoint, _ colour: NSColor, _ width: CGFloat) {
            let path = NSBezierPath()
            path.move(to: a)
            path.line(to: b)
            path.lineWidth = width
            path.lineCapStyle = .round
            colour.setStroke()
            path.stroke()
        }
        func circle(_ centre: NSPoint, _ radius: CGFloat) -> NSBezierPath {
            NSBezierPath(ovalIn: NSRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
        }
        /// Draws in a turned frame: (0, 0) is `base`, and up is towards negative y.
        func tilted(at base: NSPoint, degrees: CGFloat, _ draw: () -> Void) {
            NSGraphicsContext.saveGraphicsState()
            let turn = NSAffineTransform()
            turn.translateX(by: base.x, yBy: base.y)
            turn.rotate(byDegrees: degrees)
            turn.concat()
            draw()
            NSGraphicsContext.restoreGraphicsState()
        }
        /// A cap that hugs the top of his head down to `bottom`, following its rounded corners.
        func headBand(down bottom: CGFloat, _ colour: NSColor, edge: NSColor) {
            let outline = NSBezierPath(roundedRect: head.insetBy(dx: -0.025 * h, dy: -0.025 * h), xRadius: h * 0.26, yRadius: h * 0.26)
            NSGraphicsContext.saveGraphicsState()
            outline.addClip()
            let band = NSBezierPath(rect: NSRect(x: head.minX - h, y: y(-0.1), width: head.width + 2 * h, height: (bottom + 0.1) * h))
            colour.setFill()
            band.fill()
            line(from: NSPoint(x: head.minX - h, y: y(bottom)), to: NSPoint(x: head.maxX + h, y: y(bottom)), edge, thin * 1.4)
            NSGraphicsContext.restoreGraphicsState()
        }

        // Sides go first, so a hat's band can sit over the headphones' band.
        switch look.sides {
        case .none:
            break
        case .headphones:
            let band = NSBezierPath()
            band.move(to: NSPoint(x: head.minX + 0.05 * h, y: y(0.34)))
            band.curve(to: NSPoint(x: head.maxX - 0.05 * h, y: y(0.34)),
                       controlPoint1: NSPoint(x: head.minX, y: y(-0.06)), controlPoint2: NSPoint(x: head.maxX, y: y(-0.06)))
            band.lineWidth = 0.07 * h
            band.lineCapStyle = .round
            rgb(0x2B2F3A).setStroke()
            band.stroke()
            for x in [rect.minX + 0.01 * h, rect.maxX - 0.01 * h - 0.24 * h] {
                let cup = NSBezierPath(roundedRect: NSRect(x: x, y: y(0.24), width: 0.24 * h, height: 0.52 * h), xRadius: 0.09 * h, yRadius: 0.09 * h)
                fill(cup, rgb(0x2B2F3A), edge: rgb(0xFF5C8A), width: thin * 1.6)
            }
        case .earrings:
            for x in [rect.minX + 0.11 * h, rect.maxX - 0.11 * h] {
                let ring = circle(NSPoint(x: x, y: y(0.78)), 0.065 * h)
                rgb(0xE0B53A).setStroke()
                ring.lineWidth = thin * 1.5
                ring.stroke()
            }
        case .flower:
            drawFlower(at: NSPoint(x: rect.minX + 0.12 * h, y: y(0.28)), radius: 0.075 * h, petals: rgb(0xFF8FB8))
        }

        // Face extras
        switch look.face {
        case .none:
            break
        case .moustache:
            let moustache = NSBezierPath()
            let mouthY: CGFloat = 0.49
            moustache.move(to: p(0.5, mouthY))
            moustache.curve(to: p(0.42, mouthY + 0.02), controlPoint1: p(0.47, mouthY - 0.05), controlPoint2: p(0.43, mouthY - 0.04))
            moustache.curve(to: p(0.5, mouthY + 0.025), controlPoint1: p(0.45, mouthY + 0.05), controlPoint2: p(0.48, mouthY + 0.04))
            moustache.curve(to: p(0.58, mouthY + 0.02), controlPoint1: p(0.52, mouthY + 0.04), controlPoint2: p(0.55, mouthY + 0.05))
            moustache.curve(to: p(0.5, mouthY), controlPoint1: p(0.57, mouthY - 0.04), controlPoint2: p(0.53, mouthY - 0.05))
            moustache.close()
            fill(moustache, ink)
        case .blush:
            for x in [0.31, 0.69] as [CGFloat] {
                fill(NSBezierPath(ovalIn: box(x - 0.035, 0.47, x + 0.035, 0.55)), rgb(0xFF6F91).withAlphaComponent(0.45))
            }
        }

        // Eyewear goes over ordinary eyes only, so hearts, stars and winks still show.
        if [.pills, .circles, .arcs, .half, .lines].contains(face.eyes) {
            switch look.eyewear {
            case .none:
                break
            case .sunglasses:
                for x in [0.40, 0.60] as [CGFloat] {
                    let lens = NSBezierPath(roundedRect: box(x - 0.075, eyeY - 0.10, x + 0.075, eyeY + 0.09), xRadius: h * 0.06, yRadius: h * 0.06)
                    fill(lens, rgb(0x1E2430))
                    line(from: p(x - 0.045, eyeY - 0.04), to: p(x - 0.015, eyeY - 0.07), NSColor.white.withAlphaComponent(0.7), thin)
                }
                line(from: p(0.475, eyeY - 0.05), to: p(0.525, eyeY - 0.05), rgb(0x1E2430), thin * 1.6)
            case .round:
                for x in [0.40, 0.60] as [CGFloat] {
                    let lens = NSBezierPath(ovalIn: box(x - 0.07, eyeY - 0.115, x + 0.07, eyeY + 0.115))
                    fill(lens, NSColor.white.withAlphaComponent(0.18), edge: ink, width: thin * 1.3)
                }
                line(from: p(0.47, eyeY - 0.02), to: p(0.53, eyeY - 0.02), ink, thin * 1.3)
            case .hearts:
                for x in [0.40, 0.60] as [CGFloat] {
                    drawHeart(at: p(x, eyeY + 0.02), size: 0.085 * h * faceWidth, colour: rgb(0xFF4F7B).withAlphaComponent(0.9))
                }
                line(from: p(0.47, eyeY - 0.03), to: p(0.53, eyeY - 0.03), rgb(0xC2185B), thin * 1.4)
            case .monocle:
                let glass = NSBezierPath(ovalIn: box(0.53, eyeY - 0.12, 0.67, eyeY + 0.12))
                fill(glass, NSColor.white.withAlphaComponent(0.2), edge: rgb(0xC9A23F), width: thin * 1.6)
                line(from: p(0.67, eyeY + 0.05), to: p(0.74, 0.64), rgb(0xC9A23F), thin)
            case .eyePatch:
                line(from: p(0.28, eyeY - 0.13), to: p(0.72, eyeY - 0.06), rgb(0x1E2430), thin * 1.2)
                fill(NSBezierPath(ovalIn: box(0.33, eyeY - 0.10, 0.47, eyeY + 0.11)), rgb(0x1E2430))
            }
        }

        // Neck pieces sit on his front, where the vents are.
        switch look.neck {
        case .none:
            break
        case .bowTie:
            let centre = p(0.5, 0.83)
            let w = 0.16 * h, t = 0.09 * h
            for side in [-1.0, 1.0] as [CGFloat] {
                let wing = NSBezierPath()
                wing.move(to: centre)
                wing.line(to: NSPoint(x: centre.x + side * w, y: centre.y - t))
                wing.line(to: NSPoint(x: centre.x + side * w, y: centre.y + t))
                wing.close()
                fill(wing, rgb(0xE53935), edge: rgb(0xA61B1B))
            }
            fill(circle(centre, 0.04 * h), rgb(0xC62828))
        case .tie:
            let knot = NSBezierPath()
            knot.move(to: p(0.47, 0.70))
            knot.line(to: p(0.53, 0.70))
            knot.line(to: p(0.515, 0.76))
            knot.line(to: p(0.485, 0.76))
            knot.close()
            fill(knot, rgb(0x2C3E73))
            let blade = NSBezierPath()
            blade.move(to: p(0.485, 0.76))
            blade.line(to: p(0.515, 0.76))
            blade.line(to: p(0.535, 0.92))
            blade.line(to: p(0.5, 0.96))
            blade.line(to: p(0.465, 0.92))
            blade.close()
            fill(blade, rgb(0x2C3E73))
            line(from: p(0.48, 0.82), to: p(0.525, 0.87), rgb(0xFFD23F), thin)
        case .scarf, .greenScarf:
            let colour = look.neck == .scarf ? rgb(0xE53935) : rgb(0x01411C)
            let band = NSBezierPath(roundedRect: NSRect(x: head.minX + 0.02 * h, y: y(0.79), width: head.width - 0.04 * h, height: 0.12 * h),
                                    xRadius: 0.06 * h, yRadius: 0.06 * h)
            fill(band, colour)
            let tail = NSBezierPath(roundedRect: NSRect(x: head.maxX - 0.30 * h, y: y(0.82), width: 0.11 * h, height: 0.2 * h),
                                    xRadius: 0.04 * h, yRadius: 0.04 * h)
            fill(tail, colour)
            for x in stride(from: head.minX + 0.12 * h, to: head.maxX - 0.1 * h, by: 0.16 * h) {
                line(from: NSPoint(x: x, y: y(0.80)), to: NSPoint(x: x, y: y(0.90)), NSColor.white.withAlphaComponent(0.85), thin * 1.4)
            }
        case .bandana:
            let cloth = NSBezierPath()
            cloth.move(to: p(0.36, 0.75))
            cloth.line(to: p(0.64, 0.75))
            cloth.line(to: p(0.5, 0.96))
            cloth.close()
            fill(cloth, rgb(0x2F6FDB))
            for (dx, dy) in [(0.45, 0.79), (0.55, 0.79), (0.5, 0.86)] as [(CGFloat, CGFloat)] {
                fill(circle(p(dx, dy), 0.018 * h), .white)
            }
        }

        // Hats
        switch look.hat {
        case .none:
            break
        case .santa, .sleepCap:
            let sleepy = look.hat == .sleepCap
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
            fill(cap, sleepy ? rgb(0x7FA7E8) : rgb(0xE53935), edge: sleepy ? rgb(0x4A73B8) : rgb(0xA61B1B))
            if sleepy {
                for (dx, dy) in [(0.3, 0.06), (0.15, 0.2), (0.05, 0.38)] as [(CGFloat, CGFloat)] {
                    fill(circle(NSPoint(x: left + dx * head.width * 0.5, y: y(dy)), 0.022 * h), rgb(0xFFE38A))
                }
            }
            let band = NSBezierPath(roundedRect: NSRect(x: left, y: y(0.10), width: right - left, height: 0.12 * h), xRadius: 0.06 * h, yRadius: 0.06 * h)
            fill(band, .white, edge: rgb(0xC9D1DC))
            fill(circle(tip, 0.08 * h), .white, edge: rgb(0xC9D1DC))
        case .party, .wizard:
            let wizard = look.hat == .wizard
            tilted(at: NSPoint(x: head.maxX - 0.26 * h, y: y(0.25)), degrees: 55) {
                let height = (wizard ? 0.5 : 0.42) * h, half = 0.17 * h
                let cone = NSBezierPath()
                cone.move(to: NSPoint(x: -half, y: 0))
                cone.line(to: NSPoint(x: 0, y: -height))
                cone.line(to: NSPoint(x: half, y: 0))
                cone.close()
                fill(cone, wizard ? rgb(0x3F2A8C) : rgb(0x8E6CFF))
                NSGraphicsContext.saveGraphicsState()
                cone.addClip()
                if wizard {
                    for (sx, sy) in [(-0.05, -0.12), (0.04, -0.24), (-0.01, -0.34)] as [(CGFloat, CGFloat)] {
                        fill(circle(NSPoint(x: sx * h, y: sy * h), 0.025 * h), rgb(0xFFD23F))
                    }
                } else {
                    for share in [0.3, 0.62] as [CGFloat] {
                        line(from: NSPoint(x: -h, y: -height * share), to: NSPoint(x: h, y: -height * share), rgb(0xFFD23F), 0.07 * h)
                    }
                }
                NSGraphicsContext.restoreGraphicsState()
                let brim = NSBezierPath(roundedRect: NSRect(x: -half * 1.25, y: -0.03 * h, width: half * 2.5, height: 0.06 * h), xRadius: 0.03 * h, yRadius: 0.03 * h)
                if wizard { fill(brim, rgb(0x2C1D66)) }
                fill(circle(NSPoint(x: 0, y: -height), 0.06 * h), wizard ? rgb(0xFFD23F) : rgb(0xFF5C8A))
            }
        case .crown:
            tilted(at: NSPoint(x: head.maxX - 0.25 * h, y: y(0.2)), degrees: 28) {
                let w = 0.36 * h, tall = 0.26 * h
                let crown = NSBezierPath()
                crown.move(to: NSPoint(x: -w / 2, y: 0))
                crown.line(to: NSPoint(x: -w / 2, y: -tall))
                crown.line(to: NSPoint(x: -w / 4, y: -tall * 0.55))
                crown.line(to: NSPoint(x: 0, y: -tall * 1.05))
                crown.line(to: NSPoint(x: w / 4, y: -tall * 0.55))
                crown.line(to: NSPoint(x: w / 2, y: -tall))
                crown.line(to: NSPoint(x: w / 2, y: 0))
                crown.close()
                fill(crown, rgb(0xF5C842), edge: rgb(0xB8902F))
                fill(circle(NSPoint(x: 0, y: -tall * 0.3), 0.035 * h), rgb(0xE53935))
            }
        case .topHat:
            tilted(at: NSPoint(x: head.minX + 0.26 * h, y: y(0.27)), degrees: -52) {
                let brim = NSBezierPath(roundedRect: NSRect(x: -0.24 * h, y: -0.05 * h, width: 0.48 * h, height: 0.06 * h), xRadius: 0.03 * h, yRadius: 0.03 * h)
                let crown = NSBezierPath(roundedRect: NSRect(x: -0.15 * h, y: -0.36 * h, width: 0.30 * h, height: 0.32 * h), xRadius: 0.03 * h, yRadius: 0.03 * h)
                fill(crown, rgb(0x1E2026))
                fill(NSBezierPath(rect: NSRect(x: -0.15 * h, y: -0.12 * h, width: 0.30 * h, height: 0.06 * h)), rgb(0xC0392B))
                fill(brim, rgb(0x1E2026))
            }
        case .chef:
            tilted(at: NSPoint(x: head.maxX - 0.24 * h, y: y(0.27)), degrees: 50) {
                let band = NSBezierPath(roundedRect: NSRect(x: -0.17 * h, y: -0.1 * h, width: 0.34 * h, height: 0.1 * h), xRadius: 0.02 * h, yRadius: 0.02 * h)
                for (cx, cy, r) in [(-0.11, -0.18, 0.1), (0.0, -0.24, 0.12), (0.11, -0.18, 0.1)] as [(CGFloat, CGFloat, CGFloat)] {
                    fill(circle(NSPoint(x: cx * h, y: cy * h), r * h), .white, edge: rgb(0xC9D1DC))
                }
                fill(band, .white, edge: rgb(0xC9D1DC))
            }
        case .beanie:
            headBand(down: 0.21, rgb(0x2BA39A), edge: rgb(0x1F7F78))
            for x in stride(from: head.minX + 0.1 * h, to: head.maxX - 0.05 * h, by: 0.1 * h) {
                line(from: NSPoint(x: x, y: y(0.14)), to: NSPoint(x: x, y: y(0.20)), rgb(0x1F7F78), thin)
            }
            fill(circle(NSPoint(x: head.minX + 0.14 * h, y: y(0.05)), 0.09 * h), rgb(0xF4F7FB), edge: rgb(0xC9D1DC))
        case .cap, .capBackwards:
            headBand(down: 0.19, rgb(0x2C3E73), edge: rgb(0x1B2850))
            let forwards = look.hat == .cap
            let visorX = forwards ? head.maxX - 0.3 * h : head.minX - 0.26 * h
            let visor = NSBezierPath(roundedRect: NSRect(x: visorX, y: y(0.14), width: 0.56 * h, height: 0.1 * h), xRadius: 0.05 * h, yRadius: 0.05 * h)
            fill(visor, rgb(0x4A6BC9), edge: rgb(0x1B2850))
            fill(circle(NSPoint(x: head.midX, y: y(0.04)), 0.035 * h), rgb(0xE53935))
        case .hardHat:
            headBand(down: 0.19, rgb(0xFFC21A), edge: rgb(0xD69A00))
            let brim = NSBezierPath(roundedRect: NSRect(x: head.minX - 0.06 * h, y: y(0.16), width: head.width + 0.12 * h, height: 0.07 * h),
                                    xRadius: 0.03 * h, yRadius: 0.03 * h)
            fill(brim, rgb(0xF0B000))
            line(from: NSPoint(x: head.midX, y: y(0.0)), to: NSPoint(x: head.midX, y: y(0.16)), rgb(0xD69A00), thin * 2)
        case .detective:
            headBand(down: 0.19, rgb(0x8B5E3C), edge: rgb(0x5E3E26))
            for x in stride(from: head.minX, to: head.maxX, by: 0.12 * h) {
                line(from: NSPoint(x: x, y: y(0.0)), to: NSPoint(x: x + 0.06 * h, y: y(0.18)), rgb(0x6E4A2F), thin * 0.8)
            }
            for (x, width) in [(head.minX - 0.12 * h, 0.22 * h), (head.maxX - 0.10 * h, 0.22 * h)] {
                fill(NSBezierPath(roundedRect: NSRect(x: x, y: y(0.15), width: width, height: 0.07 * h), xRadius: 0.03 * h, yRadius: 0.03 * h),
                     rgb(0x6E4A2F))
            }
        case .flowerCrown:
            let colours = [rgb(0xFF8FB8), rgb(0xFFD23F), rgb(0xFFFFFF), rgb(0xB18CFF), rgb(0xFF8FB8)]
            for (index, colour) in colours.enumerated() {
                let share = CGFloat(index) / CGFloat(colours.count - 1)
                let x = head.minX + 0.16 * h + share * (head.width - 0.32 * h)
                drawFlower(at: NSPoint(x: x, y: y(0.07)), radius: 0.06 * h, petals: colour)
            }
        case .kufi:
            headBand(down: 0.19, rgb(0xFAFAF5), edge: rgb(0xC9A23F))
            for x in stride(from: head.minX + 0.08 * h, to: head.maxX - 0.05 * h, by: 0.08 * h) {
                fill(circle(NSPoint(x: x, y: y(0.11)), 0.02 * h), rgb(0xC9A23F))
            }
        }

        // The sticker: any emoji.
        let sticker = look.sticker.trimmingCharacters(in: .whitespacesAndNewlines)
        if !sticker.isEmpty {
            let size = 0.34 * h
            let centre: NSPoint
            switch look.stickerPlace {
            case .ear: centre = NSPoint(x: rect.minX + 0.12 * h, y: y(0.3))
            case .top: centre = NSPoint(x: head.maxX - 0.12 * h, y: y(0.12))
            case .pin: centre = NSPoint(x: head.minX + 0.24 * h, y: y(0.82))
            case .hand: centre = NSPoint(x: rect.maxX - 0.08 * h, y: y(0.78))
            }
            let text = String(sticker.prefix(2)) as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size)]
            let bounds = text.size(withAttributes: attributes)
            text.draw(at: NSPoint(x: centre.x - bounds.width / 2, y: centre.y - bounds.height / 2), withAttributes: attributes)
        }
    }

    private static func drawFlower(at centre: NSPoint, radius r: CGFloat, petals: NSColor) {
        for index in 0..<5 {
            let angle = CGFloat(index) * 2 * .pi / 5
            let petal = NSPoint(x: centre.x + cos(angle) * r * 0.8, y: centre.y + sin(angle) * r * 0.8)
            petals.setFill()
            NSBezierPath(ovalIn: NSRect(x: petal.x - r * 0.55, y: petal.y - r * 0.55, width: r * 1.1, height: r * 1.1)).fill()
        }
        rgb(0xFFC21A).setFill()
        NSBezierPath(ovalIn: NSRect(x: centre.x - r * 0.45, y: centre.y - r * 0.45, width: r * 0.9, height: r * 0.9)).fill()
    }

    private static func drawHeart(at centre: NSPoint, size r: CGFloat, colour: NSColor) {
        let lobe = r * 0.55
        colour.setFill()
        for dx in [-lobe, lobe] {
            NSBezierPath(ovalIn: NSRect(x: centre.x + dx - lobe, y: centre.y - r * 0.9, width: lobe * 2, height: lobe * 2)).fill()
        }
        let point = NSBezierPath()
        point.move(to: NSPoint(x: centre.x - r * 1.05, y: centre.y - r * 0.3))
        point.line(to: NSPoint(x: centre.x + r * 1.05, y: centre.y - r * 0.3))
        point.line(to: NSPoint(x: centre.x, y: centre.y + r * 0.9))
        point.close()
        point.fill()
    }
}
