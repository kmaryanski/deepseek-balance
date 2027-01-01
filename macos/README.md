# DeepSeek Balance for macOS

Native menu bar app: **icon only** in the menu bar (DeepSeek whale mark, no text), SwiftUI popover with the balance on click. Built with a Swift Package + `build.sh` that assembles `DeepSeekBalance.app`; no Xcode project and no third-party dependencies.

> Status: planned. The behavior contract is [`../SPEC.md`](../SPEC.md); Swift sources land next.

## Requirements

- macOS 13 or later
- Xcode Command Line Tools (Swift 6 toolchain)

## Layout

```
macos/
├── Package.swift
├── build.sh                      assembles build/DeepSeekBalance.app
├── Resources/
│   ├── Info.plist                LSUIElement = true, bundle id local.deepseekbalance
│   └── Assets/                   PNG sets: menu bar template, menu bar red, brand whale
├── Sources/DeepSeekBalance/
│   ├── main.swift                NSStatusItem + NSPopover + timer
│   ├── AppState.swift            state machine, threshold latch, refresh scheduling
│   ├── Config.swift              config.json load/save (0600, atomic)
│   ├── DeepSeekClient.swift      GET /user/balance + parsing
│   ├── Theme.swift               colors, spacing, field/toggle styles
│   ├── Components.swift          StatusPill, ThresholdRail, Banner, SettingRow
│   └── PopoverView.swift         SwiftUI popover, all view states
└── Tests/                        parsing + latch tests against ../shared/fixtures
```

## Build and run

```sh
cd macos
./build.sh
open build/DeepSeekBalance.app
```

First run: paste your DeepSeek API key in the popover, set "Alert below", approve notifications if you keep them enabled.

## Local data

- Config: `~/Library/Application Support/DeepSeekBalance/config.json` (`0600`, plaintext — see SPEC §7)
- No Keychain item, no LaunchAgent except the optional Open at Login registration.
