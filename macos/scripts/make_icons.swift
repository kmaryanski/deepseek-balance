import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

// Generates the in-app PNG assets procedurally — no source image is read.
// Design (see shared/brand/README.md):
//   • Menu bar glyph: rounded-square chip with a punched-out "$" (Helvetica Bold outline).
//   • Popover mark ("BrandChip"): microchip with three legs per side and a white "$",
//     filled with the teal → emerald gradient.
// Usage (from macos/): swift scripts/make_icons.swift Resources/Assets

struct ToolError: Error, CustomStringConvertible {
    let description: String
}

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    fatalError("usage: swift scripts/make_icons.swift <output-dir>")
}
let outputDirectory = URL(fileURLWithPath: arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
    fatalError("cannot create sRGB color space")
}

let black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
// systemRed, dark-appearance variant (#FF453A) so it reads on dark and light menu bars.
let red = CGColor(srgbRed: 1.0, green: 69.0 / 255.0, blue: 58.0 / 255.0, alpha: 1)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
let gradientColors = [
    CGColor(srgbRed: 0x1F / 255.0, green: 0xBF / 255.0, blue: 0x9A / 255.0, alpha: 1),
    CGColor(srgbRed: 0x0E / 255.0, green: 0x8C / 255.0, blue: 0x82 / 255.0, alpha: 1),
    CGColor(srgbRed: 0x0A / 255.0, green: 0x4F / 255.0, blue: 0x5F / 255.0, alpha: 1),
] as CFArray
let gradientLocations: [CGFloat] = [0, 0.55, 1]

/// Mark geometry in a 20 × 20 unit box centred on the origin.
struct Geometry {
    let chipSide: CGFloat          // square body side
    let cornerRadius: CGFloat
    let pinLength: CGFloat         // 0 for the plain rounded-square chip
    let pinWidth: CGFloat
    let pinOffsets: [CGFloat]      // positions along each side
    let dollarHeight: CGFloat      // total glyph height, including the vertical bar
    var extent: CGFloat { chipSide + 2 * pinLength }
}

// Menu bar: rounded-square chip.
let geoChip = Geometry(chipSide: 16.5, cornerRadius: 4.7, pinLength: 0, pinWidth: 0, pinOffsets: [],
                       dollarHeight: 11.7)
// Popover / app mark: microchip with three legs per side.
let geoMicrochip = Geometry(chipSide: 11.6, cornerRadius: 2.55, pinLength: 2.2, pinWidth: 1.6,
                            pinOffsets: [-3.15, 0, 3.15], dollarHeight: 8.1)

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
        fatalError("cannot create bitmap context")
    }
    context.interpolationQuality = .high
    return context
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

func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Filled mark outlines: legs first, then the body (overlap hides antialiasing seams).
func markPaths(_ geometry: Geometry) -> [CGPath] {
    var paths: [CGPath] = []
    let half = geometry.chipSide / 2
    if geometry.pinLength > 0 {
        let overlap: CGFloat = 0.4
        let length = geometry.pinLength + overlap
        let width = geometry.pinWidth
        for offset in geometry.pinOffsets {
            let top = CGRect(x: offset - width / 2, y: half - overlap, width: width, height: length)
            let bottom = CGRect(x: offset - width / 2, y: -half - length + overlap, width: width, height: length)
            let left = CGRect(x: -half - length + overlap, y: offset - width / 2, width: length, height: width)
            let right = CGRect(x: half - overlap, y: offset - width / 2, width: length, height: width)
            for rect in [top, bottom, left, right] {
                paths.append(roundedPath(rect, radius: width * 0.35))
            }
        }
    }
    paths.append(roundedPath(CGRect(x: -half, y: -half, width: geometry.chipSide, height: geometry.chipSide),
                             radius: geometry.cornerRadius))
    return paths
}

/// Menu bar glyph (template or red): solid chip with the "$" punched out (transparent).
/// Canvas is 20 × 20 pt; `pixels` is the canvas size at the requested scale factor.
func renderMenuGlyph(pixels: Int, color: CGColor) -> CGImage {
    let context = makeContext(pixels, pixels)
    let scale = CGFloat(pixels) / 20.0
    context.translateBy(x: CGFloat(pixels) / 2, y: CGFloat(pixels) / 2)
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(color)
    for path in markPaths(geoChip) {
        context.addPath(path)
        context.fillPath()
    }
    context.setBlendMode(.clear)
    context.addPath(dollarGlyph(height: geoChip.dollarHeight))
    context.fillPath()
    guard let image = context.makeImage() else { fatalError("cannot render menu glyph") }
    return image
}

/// Full-colour popover mark: teal → emerald microchip with a white "$".
/// Canvas is 28 × 28 pt; `pixels` is the canvas size at the requested scale factor.
func renderBrandChip(pixels: Int) -> CGImage {
    let context = makeContext(pixels, pixels)
    let scale = CGFloat(pixels) / 20.0
    context.translateBy(x: CGFloat(pixels) / 2, y: CGFloat(pixels) / 2)
    context.scaleBy(x: scale, y: scale)
    let gradient = CGGradient(colorsSpace: colorSpace, colors: gradientColors, locations: gradientLocations)!
    for path in markPaths(geoMicrochip) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.drawLinearGradient(gradient, start: CGPoint(x: -10, y: 10), end: CGPoint(x: 10, y: -10),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }
    context.setFillColor(white)
    context.addPath(dollarGlyph(height: geoMicrochip.dollarHeight))
    context.fillPath()
    guard let image = context.makeImage() else { fatalError("cannot render brand chip") }
    return image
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

func writeVariant(_ name: String, points: Int, render: (Int) -> CGImage) throws {
    for scale in 1...3 {
        let pixels = points * scale
        let suffix = scale == 1 ? "" : "@\(scale)x"
        let url = outputDirectory.appendingPathComponent("\(name)\(suffix).png")
        try writePNG(render(pixels), to: url)
        print("wrote \(url.lastPathComponent) (\(pixels)x\(pixels))")
    }
}

try writeVariant("MenuBarTemplate", points: 20) { renderMenuGlyph(pixels: $0, color: black) }
try writeVariant("MenuBarAlert", points: 20) { renderMenuGlyph(pixels: $0, color: red) }
try writeVariant("BrandChip", points: 28) { renderBrandChip(pixels: $0) }
