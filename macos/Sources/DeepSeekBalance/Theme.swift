import SwiftUI

enum Theme {
    /// App mark teal/emerald (#0E8C82) — decorative only: setting glyphs and fallback mark.
    static let accent = Color(red: 0x0E / 255.0, green: 0x8C / 255.0, blue: 0x82 / 255.0)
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
