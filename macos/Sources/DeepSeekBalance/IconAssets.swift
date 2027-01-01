import AppKit

/// Loads the PNG assets from the app bundle (`Contents/Resources/Assets`).
/// Missing assets degrade to SF Symbols so the app still works without brand images.
enum IconAssets {
    /// Whale mark, 22×16 pt canvas (aspect 1.375 keeps the 228×165 source undistorted).
    static let menuBarSize = NSSize(width: 22, height: 16)

    static func menuBarIcon(alert: Bool) -> NSImage {
        if let image = load(alert ? "MenuBarAlert" : "MenuBarTemplate", size: menuBarSize) {
            image.isTemplate = !alert
            return image
        }
        return symbolFallback(alert: alert)
    }

    /// Full-color whale for the popover header / onboarding, 28×20 pt.
    static let whaleBrand: NSImage? = {
        guard let image = load("WhaleBrand", size: NSSize(width: 28, height: 20)) else { return nil }
        image.isTemplate = false
        return image
    }()

    /// `name.png`, `name@2x.png`, `name@3x.png` combined into one multi-representation image.
    private static func load(_ name: String, size: NSSize) -> NSImage? {
        guard let directory = Bundle.main.resourceURL?.appendingPathComponent("Assets", isDirectory: true) else {
            return nil
        }
        let image = NSImage(size: size)
        var found = false
        for scale in 1...3 {
            let suffix = scale == 1 ? "" : "@\(scale)x"
            let url = directory.appendingPathComponent("\(name)\(suffix).png")
            guard let data = try? Data(contentsOf: url), let representation = NSBitmapImageRep(data: data) else {
                continue
            }
            representation.size = size
            image.addRepresentation(representation)
            found = true
        }
        guard found else { return nil }
        return image
    }

    private static func symbolFallback(alert: Bool) -> NSImage {
        let base = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        if alert {
            let palette = NSImage.SymbolConfiguration(paletteColors: [.systemRed])
            if let image = NSImage(systemSymbolName: "dollarsign.circle.fill", accessibilityDescription: "DeepSeek API Balance, below threshold")?
                .withSymbolConfiguration(palette.applying(base)) {
                image.isTemplate = false
                return image
            }
        }
        if let image = NSImage(systemSymbolName: "dollarsign.circle", accessibilityDescription: "DeepSeek API Balance")?
            .withSymbolConfiguration(base) {
            image.isTemplate = true
            return image
        }
        return NSImage(size: menuBarSize)
    }
}
