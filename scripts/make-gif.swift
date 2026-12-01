// Turns Touch Bar screenshots into an animated GIF, with no tools beyond macOS itself.
// Usage: swift scripts/make-gif.swift <out.gif> <crop-width-px> <scale> <frames-dir>
// Frames are PNGs named <milliseconds>.png; the gaps between the names become frame delays,
// and runs of identical frames are merged into one longer frame.
import AppKit
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 5, let cropWidth = Int(arguments[2]), let scale = Double(arguments[3]) else {
    FileHandle.standardError.write(Data("usage: make-gif.swift <out.gif> <crop-width-px> <scale> <frames-dir>\n".utf8))
    exit(2)
}
let directory = URL(fileURLWithPath: arguments[4])
let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
let frames = names.compactMap { name -> (Int, URL)? in
    guard name.hasSuffix(".png"), let stamp = Int(name.dropLast(4)) else { return nil }
    return (stamp, directory.appendingPathComponent(name))
}.sorted { $0.0 < $1.0 }
guard frames.count > 1 else { exit(1) }

func image(_ url: URL) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let full = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let cropped = full.cropping(to: CGRect(x: 0, y: 0, width: min(cropWidth, full.width), height: full.height)) else { return nil }
    let width = Int(Double(cropped.width) * scale), height = Int(Double(cropped.height) * scale)
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    context.interpolationQuality = .high
    context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()
}

func fingerprint(_ image: CGImage) -> Data? {
    image.dataProvider?.data as Data?
}

// Merge identical neighbours.
var merged: [(CGImage, Double)] = []
var previous: Data?
for (index, frame) in frames.enumerated() {
    guard let picture = image(frame.1) else { continue }
    let next = index + 1 < frames.count ? frames[index + 1].0 : frame.0 + 100
    let delay = Double(next - frame.0) / 1000
    let print = fingerprint(picture)
    if let print, print == previous, !merged.isEmpty {
        merged[merged.count - 1].1 += delay
    } else {
        merged.append((picture, delay))
        previous = print
    }
}

let out = URL(fileURLWithPath: arguments[1])
guard let destination = CGImageDestinationCreateWithURL(out as CFURL, UTType.gif.identifier as CFString, merged.count, nil) else { exit(1) }
CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (picture, delay) in merged {
    let properties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay]]
    CGImageDestinationAddImage(destination, picture, properties as CFDictionary)
}
guard CGImageDestinationFinalize(destination) else { exit(1) }
let size = (try? FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? 0
print("Wrote \(out.path): \(merged.count) frames, \(size / 1024) KB")
