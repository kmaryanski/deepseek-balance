# DeepSeek API Balance for macOS

Native menu bar app: **icon only** in the menu bar (original rounded-square chip with a `$`, no text), SwiftUI popover with the balance on click. Built with a Swift package + `build.sh` that assembles `DeepSeekBalance.app`; no Xcode project and no third-party dependencies.

Behavior follows [`../SPEC.md`](../SPEC.md).

## Requirements

- macOS 13 or later
- Xcode Command Line Tools (Swift 5.9+ toolchain; tested with Swift 6.4)

## Layout

```
macos/
├── Package.swift
├── build.sh                          assembles build/DeepSeekBalance.app
├── install.sh                        local dev: builds, copies to /Applications, relaunches
├── release.sh                        tests, packages the tap zip + cask; --publish uploads both
├── Resources/
│   ├── Info.plist                    LSUIElement = true, bundle id com.kmaryanski.deepseekapibalance2
│   ├── AppIcon.icns                  app icon: microchip on teal tile (Notifications, Settings, Dock)
│   └── Assets/                       PNG sets: menu bar template, menu bar red, popover microchip
├── scripts/
│   ├── make_icons.swift              procedurally draws Resources/Assets (no source image)
│   └── make_app_icon.swift           procedurally draws Resources/AppIcon.icns
├── Sources/
│   ├── DeepSeekBalanceCore/          no AppKit; unit-tested
│   │   ├── Config.swift              config.json load/save (dir 0700, file 0600, atomic rename)
│   │   ├── DeepSeekClient.swift      GET /user/balance, USD parsing, error mapping
│   │   ├── ThresholdParser.swift     alert amount input (accepts "." or "," decimals)
│   │   └── AlertLatch.swift          one notification per below-threshold episode
│   └── DeepSeekBalance/              menu bar app
│       ├── DeepSeekBalanceApp.swift  @main, AppDelegate, NSStatusItem + NSPopover
│       ├── AppState.swift            state machine, threshold latch, refresh timer, wake refresh
│       ├── Notifier.swift            UNUserNotificationCenter permission + low-balance alert
│       ├── IconAssets.swift          loads PNG assets, SF Symbol fallback
│       ├── PopoverView.swift         SwiftUI popover (all view states)
│       ├── Components.swift          StatusPill, Banner, SettingRow, field style
│       ├── Theme.swift               accent teal (#0E8C82), semantic colors, sizes
│       └── Formatting.swift          USD / relative-time formatting
└── Tests/DeepSeekBalanceCoreTests/   Swift Testing (@Test, #expect) against ../shared/fixtures
```

## Build, test, run

```sh
cd macos
swift test          # 31 tests: balance parser, threshold input, alert latch, config store, HTTP client
./build.sh          # -> build/DeepSeekBalance.app (ad-hoc signed)
./install.sh        # build + copy to /Applications/DeepSeekBalance.app + launch from there (local dev)
```

Homebrew users install with `brew tap kmaryanski/tap && brew trust kmaryanski/tap && brew install --cask deepseek-balance`;
after a Homebrew install, update with `brew upgrade --cask deepseek-balance` rather than `./install.sh`.

> **Install to `/Applications`.** Don't run the app from inside `~/Documents`: macOS privacy
> protection (TCC) covers Documents, so system daemons (Notification Center, the Settings
> notifications list) cannot read the bundle icon from there and show a generic placeholder, and
> launch-at-login is less reliable. `./install.sh` handles the copy, LaunchServices registration,
> and notification-daemon refresh. Re-run it after rebuilding; the copy in `/Applications` is what
> you actually use.

Regenerate the icon assets (only needed if the drawing code or palette changes; the design is
documented in [`../shared/brand/README.md`](../shared/brand/README.md)):

```sh
swift scripts/make_icons.swift Resources/Assets
swift scripts/make_app_icon.swift Resources/AppIcon.icns
```

Icons are fully procedural — no source image is read. The `$` outline is rasterized from the
system Helvetica Bold font; no font file is bundled.

## First run

1. Click the chip in the menu bar.
2. Paste your DeepSeek API key and press **Save & Check**.
3. Set **Alert below** to your USD threshold and, if you like, **Refresh every** in minutes (default 30; 1–1440).
4. Approve the notification prompt when it appears (or toggle Notifications off — the red icon still works).
5. Optionally enable **Open at Login**.

## Menu bar states

| State | Icon |
|---|---|
| No key yet / healthy | Template (alpha-only, uncolored) rounded-square chip — macOS tints it black or white |
| Below threshold (confirmed) | Red rounded-square chip |
| Fetch failed before any balance | Neutral template chip; error shown in the popover |
| Fetch failed after a balance | Last confirmed icon state; popover shows "Offline — showing last known" |

## Releasing (Homebrew tap)

The tap is [`kmaryanski/homebrew-tap`](https://github.com/kmaryanski/homebrew-tap); downloads live in the
public [`kmaryanski/deepseek-balance-releases`](https://github.com/kmaryanski/deepseek-balance-releases)
repo because the source repo is private.

1. Bump `CFBundleShortVersionString` in `Resources/Info.plist`.
2. `./release.sh` — runs tests, builds, writes `build/DeepSeekBalance-<version>.zip`,
   `build/DeepSeekBalance-<version>.zip.sha256`, and `build/deepseek-balance.rb` (dry run).
3. `./release.sh --publish` — creates/updates the GitHub release in the public releases repo and
   updates `Casks/deepseek-balance.rb` in the public tap through `gh`.

Current builds are **arm64 only** (Apple Silicon, macOS 13+) and ad-hoc signed (no notarization);
the cask declares `depends_on arch: :arm64`. Homebrew 7 quarantines downloaded apps, so the cask's
`postflight` clears `com.apple.quarantine` from the installed app (no Gatekeeper prompt). Homebrew 7
also requires `brew trust kmaryanski/tap` before installing from a third-party tap.

## Local data

- Config: `~/Library/Application Support/DeepSeekBalance/config.json` (`0600`, directory `0700`, plaintext — see SPEC §7)
- No Keychain item, no LaunchAgent except the optional Open at Login registration (`SMAppService`).
- No analytics, no logging of the API key.

## Notes

- **API key storage** is plaintext on purpose, like OpenCode's provider credentials; see SPEC §7. Delete the folder above to reset the app.
- **Notifications** require a real `.app` bundle with a bundle identifier; they do not work when running the bare binary from `.build/`.
- **Ad-hoc signing:** every rebuild changes the code signature, which can reset the notification permission. If that happens, trigger the alert and click **Allow** on the prompt again (dismissing the prompt counts as Don't Allow).
- **Rebuilds** change the ad-hoc code signature. If macOS has cached an older notification permission for the app, re-toggle it in System Settings → Notifications → DeepSeek API Balance.
