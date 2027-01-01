# Brand assets

The icons are **original artwork generated procedurally** — there is no imported image or
third-party artwork in this repository. The macOS scripts draw everything with CoreGraphics;
the Windows port should reproduce the same geometry in `windows/`.

## Design

- **Menu bar / tray glyph:** rounded-square *chip* with a punched-out `$` (transparent cut-out, so
  the menu bar shows through).
  - 20 × 20 unit canvas, chip 16.5 × 16.5, corner radius 4.7, `$` height 11.7.
  - Template black normally (macOS tints it for light/dark menu bars); `#FF453A` (system red,
    dark-appearance variant) below the alert threshold.
- **App icon / popover mark:** *microchip* with three legs per side and a white `$`.
  - 20 × 20 unit mark: body 11.6 × 11.6 (corner radius 2.55), 12 legs 2.2 long × 1.6 wide
    (offsets −3.15 / 0 / +3.15 along each side), `$` height 8.1.
  - Filled with the teal → emerald gradient; white `$` on top.
- **Palette:** `#1FBF9A` → `#0E8C82` (55 %) → `#0A4F5F`, top-left to bottom-right.
- **`$` outline:** Helvetica Bold (`HelveticaNeue-Bold`), rasterized from the system font. No font
  file is bundled.
- **App icon (`AppIcon.icns`):** macOS grid — 824 px rounded tile (radius 185) centred on a
  1024 px canvas; white microchip spanning 58.6 % of the tile, `$` cut out so the gradient shows
  through. 10 representations from 16 to 1024 px.

## Where they are used

- **macOS** — `macos/scripts/make_icons.swift` writes `Resources/Assets` (`MenuBarTemplate`,
  `MenuBarAlert`, `BrandChip` at @1x/@2x/@3x); `macos/scripts/make_app_icon.swift` writes
  `Resources/AppIcon.icns`.
- **Windows (planned)** — `normal.ico` / `alert.ico` (16–48 px) and `brand.png` should be derived
  from the same geometry so both platforms share one visual identity.

## Trademark

"DeepSeek" is a trademark of DeepSeek. The name is used only to identify the service this tool
connects to. The icons above are original and are not DeepSeek's whale logo or any other DeepSeek
artwork. See the Disclaimer in the [repository README](../../README.md).
