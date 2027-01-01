import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Builds Resources/AppIcon.icns from shared/brand/whale-mark.png:
// a rounded brand-blue tile with the whale as a white silhouette (readable at 16 px in
// Notification Center). Usage (from macos/):
//   swift scripts/make_app_icon.swift ../shared/brand/whale-mark.png Resources/AppIcon.icns

struct ToolError: Error, CustomStringConvertible {
    let description: String
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fatalError("usage: swift scripts/make_app_icon.swift <shared/brand/whale-mark.png> <output.icns>")
}
let sourceURL = URL(fileURLWithPath: arguments[1])
let outputURL = URL(fileURLWithPath: arguments[2])

guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
      let sourceImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    fatalError("cannot load \(sourceURL.path)")
}
guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
    fatalError("cannot create sRGB color space")
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw ToolError(description: "cannot create \(url.lastPathComponent)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw ToolError(description: "cannot write \(url.lastPathComponent)")
    }
}

/// Renders the source whale into the given pixel size as a flat-colored silhouette
/// (color taken from the source alpha channel).
func tintedWhale(pixelWidth: Int, pixelHeight: Int, red: Double, green: Double, blue: Double) -> CGImage {
    guard let context = CGContext(
        data: nil, width: pixelWidth, height: pixelHeight, bitsPerComponent: 8,
        bytesPerRow: pixelWidth * 4, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("cannot create whale context")
    }
    context.interpolationQuality = .high
    context.clear(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
    context.draw(sourceImage, in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

    guard let data = context.data else { fatalError("no bitmap data") }
    let buffer = data.bindMemory(to: UInt8.self, capacity: pixelWidth * pixelHeight * 4)
    for index in 0..<(pixelWidth * pixelHeight) {
        let alpha = Double(buffer[index * 4 + 3]) / 255.0
        buffer[index * 4 + 0] = UInt8((red * alpha * 255.0).rounded())
        buffer[index * 4 + 1] = UInt8((green * alpha * 255.0).rounded())
        buffer[index * 4 + 2] = UInt8((blue * alpha * 255.0).rounded())
        buffer[index * 4 + 3] = UInt8((alpha * 255.0).rounded())
    }
    guard let image = context.makeImage() else { fatalError("cannot render whale") }
    return image
}

/// macOS icon grid: rounded square centered on the canvas (824 of 1024 px, ~185 px corner radius).
func renderAppIcon(size: Int) -> CGImage {
    let dimension = Double(size)
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8,
        bytesPerRow: size * 4, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("cannot create icon context")
    }
    context.interpolationQuality = .high
    context.clear(CGRect(x: 0, y: 0, width: dimension, height: dimension))

    let inset = dimension * (100.0 / 1024.0)
    let tile = dimension - 2.0 * inset
    let radius = tile * (185.0 / 824.0)
    let tileRect = CGRect(x: inset, y: inset, width: tile, height: tile)
    let tilePath = CGPath(roundedRect: tileRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    context.saveGState()
    context.addPath(tilePath)
    context.clip()
    let colors = [
        CGColor(red: 0.40, green: 0.52, blue: 1.00, alpha: 1.0),   // lighter brand blue, top-left
        CGColor(red: 0.24, green: 0.36, blue: 0.95, alpha: 1.0),   // deeper brand blue, bottom-right
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: dimension),
            end: CGPoint(x: dimension, y: 0),
            options: []
        )
    }
    context.restoreGState()

    // White whale, about 60% of the tile width, centered.
    let whaleWidth = tile * 0.60
    let aspect = Double(sourceImage.width) / Double(sourceImage.height)
    let whaleHeight = whaleWidth / aspect
    let pixelWidth = max(1, Int(whaleWidth.rounded()))
    let pixelHeight = max(1, Int(whaleHeight.rounded()))
    let whale = tintedWhale(pixelWidth: pixelWidth, pixelHeight: pixelHeight, red: 1.0, green: 1.0, blue: 1.0)
    let whaleRect = CGRect(
        x: (dimension - Double(pixelWidth)) / 2.0,
        y: (dimension - Double(pixelHeight)) / 2.0 + tile * 0.01,
        width: Double(pixelWidth),
        height: Double(pixelHeight)
    )
    context.draw(whale, in: whaleRect)

    guard let image = context.makeImage() else { fatalError("cannot render icon") }
    return image
}

let iconsetURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("DeepSeekBalance-\(UUID().uuidString).iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconsetURL) }

let entries: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]
for entry in entries {
    let image = renderAppIcon(size: entry.pixels)
    try writePNG(image, to: iconsetURL.appendingPathComponent(entry.name))
}

try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconsetURL.path, "-o", outputURL.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    throw ToolError(description: "iconutil exited with \(iconutil.terminationStatus)")
}
print("wrote \(outputURL.lastPathComponent) (\(entries.count) representations)")
