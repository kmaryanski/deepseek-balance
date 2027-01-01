import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

// Builds Resources/AppIcon.icns procedurally:
// a teal → emerald rounded tile with the microchip mark (three legs per side, "$" cut out)
// as a white silhouette — readable at 16 px in Notification Center and System Settings.
// Usage (from macos/):
//   swift scripts/make_app_icon.swift Resources/AppIcon.icns

struct ToolError: Error, CustomStringConvertible {
    let description: String
}

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    fatalError("usage: swift scripts/make_app_icon.swift <output.icns>")
}
let outputURL = URL(fileURLWithPath: arguments[1])

guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
    fatalError("cannot create sRGB color space")
}

func makeContext(_ width: Int, _ height: Int) -> CGContext {
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("cannot create icon context")
    }
    context.interpolationQuality = .high
    return context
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

func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Filled "$" outline from the system Helvetica Bold font, normalised to `height`.
func dollarGlyph(height: CGFloat) -> CGPath {
    let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 100, nil)
    var characters: [UniChar] = [0x24] // "$"
    var glyphs: [CGGlyph] = [0]
    guard CTFontGetGlyphsForCharacters(font, &characters, &glyphs, 1),
          let glyphPath = CTFontCreatePathForGlyph(font, glyphs[0], nil) else {
        fatalError("cannot create dollar glyph path")
    }
    let box = glyphPath.boundingBoxOfPath
    let scale = height / box.height
    var transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale,
                                      tx: -box.midX * scale, ty: -box.midY * scale)
    return glyphPath.copy(using: &transform) ?? glyphPath
}

/// Microchip mark in a 20 × 20 unit box centred on the origin: rounded body, three legs
/// per side, and a punched-out "$" — same geometry as the popover mark in make_icons.swift.
let microchipBody: CGFloat = 11.6
let microchipRadius: CGFloat = 2.55
let pinLength: CGFloat = 2.2
let pinWidth: CGFloat = 1.6
let pinOffsets: [CGFloat] = [-3.15, 0, 3.15]
let microchipExtent: CGFloat = microchipBody + 2 * pinLength
let microchipDollarHeight: CGFloat = 8.1

func microchipPaths() -> [CGPath] {
    var paths: [CGPath] = []
    let half = microchipBody / 2
    let overlap: CGFloat = 0.4
    let length = pinLength + overlap
    for offset in pinOffsets {
        let top = CGRect(x: offset - pinWidth / 2, y: half - overlap, width: pinWidth, height: length)
        let bottom = CGRect(x: offset - pinWidth / 2, y: -half - length + overlap, width: pinWidth, height: length)
        let left = CGRect(x: -half - length + overlap, y: offset - pinWidth / 2, width: length, height: pinWidth)
        let right = CGRect(x: half - overlap, y: offset - pinWidth / 2, width: length, height: pinWidth)
        for rect in [top, bottom, left, right] {
            paths.append(roundedPath(rect, radius: pinWidth * 0.35))
        }
    }
    paths.append(roundedPath(CGRect(x: -half, y: -half, width: microchipBody, height: microchipBody),
                             radius: microchipRadius))
    return paths
}

/// macOS icon grid: rounded square inset 100 px on a 1024 px canvas, corner radius 185 px.
func renderAppIcon(size: Int) -> CGImage {
    let dimension = CGFloat(size)
    let context = makeContext(size, size)
    context.clear(CGRect(x: 0, y: 0, width: dimension, height: dimension))

    let inset = dimension * (100.0 / 1024.0)
    let tile = dimension - 2.0 * inset
    let radius = tile * (185.0 / 824.0)
    let tileRect = CGRect(x: inset, y: inset, width: tile, height: tile)

    // Tile: teal → emerald gradient, top-left to bottom-right.
    context.saveGState()
    context.addPath(roundedPath(tileRect, radius: radius))
    context.clip()
    let colors = [
        CGColor(srgbRed: 0x1F / 255.0, green: 0xBF / 255.0, blue: 0x9A / 255.0, alpha: 1),
        CGColor(srgbRed: 0x0E / 255.0, green: 0x8C / 255.0, blue: 0x82 / 255.0, alpha: 1),
        CGColor(srgbRed: 0x0A / 255.0, green: 0x4F / 255.0, blue: 0x5F / 255.0, alpha: 1),
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 0.55, 1]) {
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: tileRect.minX + tile * 0.04, y: tileRect.maxY),
            end: CGPoint(x: tileRect.maxX, y: tileRect.minY + tile * 0.04),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    context.restoreGState()

    // White microchip layer; the "$" is cleared so the gradient tile shows through.
    // The layer uses the 1024 px design grid; the mark spans 58.6 % of the 824 px tile.
    let scale = dimension / 1024.0
    let markScale = (824.0 * 0.586) / microchipExtent
    let layer = makeContext(size, size)
    layer.scaleBy(x: scale, y: scale)
    layer.translateBy(x: 512, y: 512)
    layer.scaleBy(x: markScale, y: markScale)
    layer.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    for path in microchipPaths() {
        layer.addPath(path)
        layer.fillPath()
    }
    layer.setBlendMode(.clear)
    layer.addPath(dollarGlyph(height: microchipDollarHeight))
    layer.fillPath()
    guard let layerImage = layer.makeImage() else { fatalError("cannot render icon layer") }
    context.draw(layerImage, in: CGRect(x: 0, y: 0, width: dimension, height: dimension))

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
