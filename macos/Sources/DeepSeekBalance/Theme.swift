import SwiftUI

enum Theme {
    /// DeepSeek brand blue (#4D6BFE) — decorative only: whale tile and setting glyphs.
    static let accent = Color(red: 77.0 / 255.0, green: 107.0 / 255.0, blue: 254.0 / 255.0)
    /// System accent color (System Settings → Appearance → Accent color; blue by default).
    /// Used for the default action button and, via the system, for toggles and focus rings.
    static let systemAccent = Color(nsColor: .controlAccentColor)
    static let positive = Color(nsColor: .systemGreen)
    static let warning = Color(nsColor: .systemOrange)
    static let danger = Color(nsColor: .systemRed)
    static let width: CGFloat = 320
    static let tileSize: CGFloat = 22
    static let fieldHeight: CGFloat = 26
}
