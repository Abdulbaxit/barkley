import AppKit

/// Draws Barkley's app icon. `Barkley --export-iconset <dir>` writes the PNGs `iconutil` needs
/// (see scripts/make-icon.sh).
enum AppIcon {
    static func image(size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            // Apple's icon grid: the rounded square fills about 80% of the canvas.
            let tile = rect.insetBy(dx: size * 0.1, dy: size * 0.1)
            let shape = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)

            NSGradient(
                starting: NSColor(srgbRed: 0.13, green: 0.16, blue: 0.22, alpha: 1),
                ending: NSColor(srgbRed: 0.05, green: 0.06, blue: 0.09, alpha: 1)
            )?.draw(in: shape, angle: -90)

            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            let glowCentre = NSPoint(x: tile.midX, y: tile.midY)
            NSGradient(colors: [NSColor(srgbRed: 0.40, green: 0.72, blue: 1.0, alpha: 0.40), .clear])?
                .draw(fromCenter: glowCentre, radius: 0, toCenter: glowCentre, radius: tile.width * 0.6, options: [])
            NSGraphicsContext.restoreGraphicsState()

            // The icon keeps the Wide shape, about 80% of the tile across, whatever the Touch Bar uses.
            let iconShape = Mascot.Shape.wide
            let robot = Mascot.image(.calm, height: tile.width * 0.8 / iconShape.ratio, shape: iconShape)
            let origin = NSPoint(x: tile.midX - robot.size.width / 2, y: tile.midY - robot.size.height / 2)
            robot.draw(in: NSRect(origin: origin, size: robot.size))
            return true
        }
    }

    static func exportIconset(to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let pixels = points * scale
                let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
                try png(pixels: pixels).write(to: directory.appendingPathComponent(name))
            }
        }
    }

    private static func png(pixels: Int) throws -> Data {
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        ) else { throw CocoaError(.fileWriteUnknown) }
        let size = CGFloat(pixels)
        bitmap.size = NSSize(width: size, height: size)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image(size: size).draw(in: NSRect(x: 0, y: 0, width: size, height: size))
        NSGraphicsContext.restoreGraphicsState()

        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        return data
    }
}
