# DeepSeek API Balance

A tiny menu bar (macOS) / system tray (Windows) app that keeps an eye on your DeepSeek API balance. The icon stays quiet while everything is fine, turns red when your balance drops below a threshold you choose, and sends one system notification so you can top up before API calls start failing.

> **Status:** macOS v1.0.0 is implemented (see [`macos/README.md`](macos/README.md)); Windows is planned. The behavior contract for both is [`SPEC.md`](SPEC.md).

## What it does

- **Icon only in the menu bar** — the DeepSeek whale mark, no text. Monochrome and native-looking normally; red while your balance is below the alert threshold.
- **Balance on click** — clicking opens a popover with the USD balance, topped-up / granted split, last-updated time, and all settings.
- **Configurable threshold** — "Alert below $X" in USD.
- **Refreshes every 30 minutes** — plus on launch, on wake from sleep, and via a manual Refresh button.
- **One notification per crossing** — a system notification (with sound) fires when the balance drops below the threshold and only re-arms after the balance recovers above it. A toggle turns notifications off while keeping the red icon.
- **Local only** — no server, no telemetry. The API key and settings live in a per-user `0600` JSON config file on your Mac.

## Platforms

| Platform | Stack | Status | Folder |
|---|---|---|---|
| macOS 13+ | Swift, AppKit status item + SwiftUI popover | v1.0.0 implemented | [`macos/`](macos/) |
| Windows 10/11 | Rust, `tray-icon` / `tao` (planned) | planned | [`windows/`](windows/) |

Both implementations follow the same contract in [`SPEC.md`](SPEC.md), share the config shape in [`config.schema.json`](config.schema.json), and are tested against the sample responses in [`shared/fixtures/`](shared/fixtures/).

## Repository layout

```
.
├── SPEC.md                 shared behavioral contract (both platforms)
├── config.schema.json      JSON schema for config.json
├── shared/
│   ├── fixtures/           sample DeepSeek balance responses for tests
│   └── brand/              source whale mark + trademark note
├── macos/                  Swift menu bar app
├── windows/                Windows tray app (planned)
└── .github/workflows/      path-filtered CI per platform
```

## Disclaimer

This is an **unofficial, personal, non-commercial** tool. It is not affiliated with, sponsored, or endorsed by DeepSeek.

"DeepSeek" and the DeepSeek whale logo are trademarks of DeepSeek. The name and logo are used here only to identify the service this tool connects to and to let you recognize the app in your menu bar. No license to these marks is granted, and nothing here should be read as permission to use them as your own branding.

The whale icons in `shared/brand/` and `macos/Resources/` are included for personal use with this tool only. If you fork or redistribute this project, replace them with your own icons — the app falls back to a built-in system symbol (`dollarsign.circle`) automatically when the assets are absent.

This project contains no DeepSeek API keys or account data. It calls only the public, documented `GET /user/balance` endpoint, once every 30 minutes.
