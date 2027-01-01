import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Generates the PNG assets from shared/brand/whale-mark.png.
// Usage (from macos/): swift scripts/make_icons.swift ../shared/brand/whale-mark.png Resources/Assets

struct ToolError: Error, CustomStringConvertible {
    let description: String
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fatalError("usage: swift scripts/make_icons.swift <shared/brand/whale-mark.png> <output-dir>")
}
let sourceURL = URL(fileURLWithPath: arguments[1])
let outputDirectory = URL(fileURLWithPath: arguments[2], isDirectory: true)

guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
      let sourceImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    fatalError("cannot load \(sourceURL.path)")
}
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
    fatalError("cannot create sRGB color space")
}

struct Variant {
    let name: String
    let width: Int        // logical points at @1x
    let height: Int
    let tint: (r: Double, g: Double, b: Double)?   // nil keeps the source colors
}

// Template icons are pure black; the system tints them for light/dark menu bars.
let black: (r: Double, g: Double, b: Double) = (0, 0, 0)
// systemRed, dark-appearance variant (#FF453A) so it reads on dark and light menu bars.
let red: (r: Double, g: Double, b: Double) = (1.0, 69.0 / 255.0, 58.0 / 255.0)

let variants: [Variant] = [
    Variant(name: "MenuBarTemplate", width: 22, height: 16, tint: black),
    Variant(name: "MenuBarAlert", width: 22, height: 16, tint: red),
    Variant(name: "WhaleBrand", width: 28, height: 20, tint: nil),
]

func render(width: Int, height: Int, tint: (r: Double, g: Double, b: Double)?) -> CGImage {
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
    context.clear(CGRect(x: 0, y: 0, width: width, height: height))

    // Aspect-fit the whale into the target canvas.
    let sourceWidth = Double(sourceImage.width)
    let sourceHeight = Double(sourceImage.height)
    let scale = min(Double(width) / sourceWidth, Double(height) / sourceHeight)
    let drawWidth = sourceWidth * scale
    let drawHeight = sourceHeight * scale
    let rect = CGRect(
        x: (Double(width) - drawWidth) / 2.0,
        y: (Double(height) - drawHeight) / 2.0,
        width: drawWidth,
        height: drawHeight
    )
    context.draw(sourceImage, in: rect)

    // Re-tint from the source alpha channel: RGB = tint * alpha (premultiplied), alpha kept.
    if let tint, let data = context.data {
        let buffer = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
        for index in 0..<(width * height) {
            let alpha = Double(buffer[index * 4 + 3]) / 255.0
            buffer[index * 4 + 0] = UInt8((tint.r * alpha * 255.0).rounded())
            buffer[index * 4 + 1] = UInt8((tint.g * alpha * 255.0).rounded())
            buffer[index * 4 + 2] = UInt8((tint.b * alpha * 255.0).rounded())
            buffer[index * 4 + 3] = UInt8((alpha * 255.0).rounded())
        }
    }
    guard let image = context.makeImage() else { fatalError("cannot render image") }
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

for variant in variants {
    for scale in 1...3 {
        let pixelWidth = variant.width * scale
        let pixelHeight = variant.height * scale
        let image = render(width: pixelWidth, height: pixelHeight, tint: variant.tint)
        let suffix = scale == 1 ? "" : "@\(scale)x"
        let url = outputDirectory.appendingPathComponent("\(variant.name)\(suffix).png")
        try writePNG(image, to: url)
        print("wrote \(url.lastPathComponent) (\(pixelWidth)x\(pixelHeight))")
    }
}
