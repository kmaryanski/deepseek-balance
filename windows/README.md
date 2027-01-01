# DeepSeek API Balance for Windows (planned)

System tray app implementing [`../SPEC.md`](../SPEC.md) on Windows 10/11. No code yet — this file records the intended shape so the repo stays symmetric.

## Planned stack

- Rust, built with Cargo
- `tray-icon` + `muda` + `tao` for the tray icon, menu, and event loop
- `ureq` + `serde_json` for the balance request
- `rust_decimal` for exact USD amounts
- Toast notification with a tray-balloon fallback if toast registration is unavailable
- Autostart via `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` (`auto-launch`)

## Planned layout

```
windows/
├── Cargo.toml
├── src/                          main.rs, state.rs, config.rs, client.rs, tray.rs
├── assets/
│   ├── normal.ico                16/20/24/32/48 px rounded-square chip glyph (geometry in ../shared/brand/README.md)
│   ├── alert.ico                 same, red (#FF453A)
│   └── brand.png                 full-colour microchip mark for menus/dialogs (same design doc)
├── tests/                        parsing + latch tests against ../shared/fixtures
└── README.md
```

## Platform notes

- Config: `%APPDATA%\DeepSeekBalance\config.json`, same schema as macOS, per-user ACL (no other local users can read it).
- Single instance via a named mutex so launch-at-login plus a manual start never shows two tray icons.
- Unpackaged Win32 toasts normally need an AppUserModelID and a Start Menu shortcut carrying it; otherwise fall back to a tray balloon notification.
