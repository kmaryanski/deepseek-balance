# DeepSeek API Balance

A tiny menu bar (macOS) / system tray (Windows) app that keeps an eye on your DeepSeek API balance. The icon stays quiet while everything is fine, turns red when your balance drops below a threshold you choose, and sends one system notification so you can top up before API calls start failing.

> **Status:** macOS v1.0.2 is implemented (see [`macos/README.md`](macos/README.md)); Windows is planned. The behavior contract for both is [`SPEC.md`](SPEC.md).

## Install (macOS)

Homebrew, via the personal tap [`kmaryanski/tap`](https://github.com/kmaryanski/homebrew-tap) (macOS 13+, Apple Silicon):

```sh
brew tap kmaryanski/tap
brew trust kmaryanski/tap
brew install --cask deepseek-balance
```

Homebrew 7 asks you to trust third-party taps once. The source stays private; the cask lives in
[`kmaryanski/homebrew-tap`](https://github.com/kmaryanski/homebrew-tap) and packaged builds are
published in [`kmaryanski/deepseek-balance-releases`](https://github.com/kmaryanski/deepseek-balance-releases).

The app is ad-hoc signed and not notarized. The cask clears the quarantine flag after installation,
so it launches without a Gatekeeper prompt. If macOS still blocks it, allow DeepSeekBalance in
**System Settings → Privacy & Security**.

```sh
brew upgrade --cask deepseek-balance   # update
brew uninstall --cask deepseek-balance # remove the app (config stays)
```

To build from source instead, see [`macos/README.md`](macos/README.md).

## What it does

- **Icon only in the menu bar** — an original rounded-square chip with a `$`, no text. Monochrome and native-looking normally; red while your balance is below the alert threshold.
- **Balance on click** — clicking opens a popover with the USD balance, topped-up / granted split, last-updated time, and all settings.
- **Configurable threshold** — "Alert below $X" in USD.
- **Refreshes periodically** — every 30 minutes by default, configurable from 1 to 1440 minutes; plus on launch, on wake from sleep, and via a manual Refresh button.
- **One notification per crossing** — a system notification (with sound) fires when the balance drops below the threshold and only re-arms after the balance recovers above it. A toggle turns notifications off while keeping the red icon.
- **Local only** — no server, no telemetry. The API key and settings live in a per-user `0600` JSON config file on your Mac.

## Platforms

| Platform | Stack | Status | Folder |
|---|---|---|---|
| macOS 13+ | Swift, AppKit status item + SwiftUI popover | v1.0.2 implemented | [`macos/`](macos/) |
| Windows 10/11 | Rust, `tray-icon` / `tao` (planned) | planned | [`windows/`](windows/) |

Both implementations follow the same contract in [`SPEC.md`](SPEC.md), share the config shape in [`config.schema.json`](config.schema.json), and are tested against the sample responses in [`shared/fixtures/`](shared/fixtures/).

## Repository layout

```
.
├── SPEC.md                 shared behavioral contract (both platforms)
├── config.schema.json      JSON schema for config.json
├── shared/
│   ├── fixtures/           sample DeepSeek balance responses for tests
│   └── brand/              original icon design notes + palette (docs only, no image files)
├── macos/                  Swift menu bar app
├── windows/                Windows tray app (planned)
└── .github/workflows/      path-filtered CI per platform
```

## Disclaimer

This is an **unofficial, personal, non-commercial** tool. It is not affiliated with, sponsored, or endorsed by DeepSeek.

This repository contains **no DeepSeek images or artwork** — no logo, wordmark, or other third-party image files are bundled or used.

"DeepSeek" is a trademark of DeepSeek and is used here only as a name, to identify the service this tool connects to. No license to DeepSeek's marks is granted, and nothing here should be read as permission to use them as your own branding.

All icons are original: the menu bar rounded-square chip with a `$`, the popover mark, and the microchip app icon are drawn procedurally by the scripts in [`macos/scripts/`](macos/scripts/). See [`shared/brand/README.md`](shared/brand/README.md) for the design notes and palette.

This project contains no DeepSeek API keys or account data. It calls only the public, documented `GET /user/balance` endpoint, once per refresh interval (30 minutes by default).
