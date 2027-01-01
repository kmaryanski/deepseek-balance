# DeepSeek API Balance — Specification

This is the behavioral contract for every platform implementation (macOS today, Windows later). If an implementation and this document disagree, the implementation is wrong. Anything not fixed here is an implementation detail.

## 1. Purpose

A menu bar / system tray app that watches the USD balance of a DeepSeek API account. It shows the balance only when clicked, refreshes it periodically (every 30 minutes by default, configurable in minutes), turns its icon red when the balance falls below a user-configurable threshold, and sends one system notification per threshold crossing.

## 2. DeepSeek API

- **Request:** `GET https://api.deepseek.com/user/balance`
- **Headers:** `Authorization: Bearer <apiKey>`, `Accept: application/json`
- **Success (HTTP 200):**

  ```json
  {
    "is_available": true,
    "balance_infos": [
      {
        "currency": "USD",
        "total_balance": "12.43",
        "granted_balance": "2.43",
        "topped_up_balance": "10.00"
      }
    ]
  }
  ```

- All amounts are **decimal strings**; parse them as exact decimals (Swift `Decimal`, Rust `rust_decimal`), never binary floating point for threshold comparisons.
- `balance_infos` may contain several currencies. **Only the entry with `currency == "USD"` is used.**
- `balance = total_balance` of the USD entry. Display `topped_up_balance` and `granted_balance` as a secondary caption.
- `is_available` is stored for display only and does not change threshold logic.

### Result mapping

| Condition | Result |
|---|---|
| HTTP 200, USD entry present | `ok(balance, granted, toppedUp, isAvailable)` |
| HTTP 200, no USD entry | `unavailable` (key valid, no USD balance reported) |
| HTTP 401 / 403 | `authError` |
| Network failure, timeout, 5xx, malformed body | `networkError` / `parseError` |

Only an `ok` result may change the icon state or trigger a notification. Errors never alert and never turn the icon red; they keep the last confirmed threshold state and surface as a stale/error indicator in the popover.

## 3. Refresh schedule

- Every **`refreshMinutes` minutes** (`refreshMinutes × 60 s`), aligned to nothing in particular. `refreshMinutes` is an integer from 1 to 1440; default **30** (`1800 s`). When the value changes the next refresh is scheduled one full new interval after the change.
- Timer implementations should allow leeway of `min(180 s, 10 % of the interval)` so the OS can coalesce the wake-up; a late refresh is fine, a missed one is not.
- Additionally on: app launch, manual Refresh, and wake from sleep (if more than ~1 minute has passed since the last successful fetch).
- Requests must not overlap; a manual refresh during an in-flight request is ignored.
- Request timeout: 15 seconds.

## 4. Threshold and alert latch

- `thresholdUSD` is a non-negative decimal, configured by the user. Default: `10`.
- Define `below = balance < thresholdUSD` (strictly less than).
- The app tracks one flag per continuous low-balance episode: `notified` (in memory, starts `false`). An episode starts when a successful evaluation finds `below` and ends when one finds not `below`.
- **On every successful balance evaluation** — a successful fetch, or a threshold change applied to the last known balance:
  1. If `below` is true, `notified` is false, and `notificationsEnabled` is true: post one notification and set `notified = true`.
  2. If `below` is true and notifications are disabled: post nothing; `notified` stays false, so **enabling notifications while still below posts one notification immediately**.
  3. If `below` is false: set `notified = false` (re-arm). Recovering never posts a notification.
- Consequences:
  - At most one notification per continuous below-threshold episode.
  - Raising the threshold above the current balance starts an episode and alerts (if enabled); lowering the threshold so the balance is no longer below re-arms.
  - Turning notifications off never posts and never resets `notified`; turning them back on while still below, in an episode that has already been notified, posts nothing.
- Failed fetches and `unavailable` responses are not evaluations: they never change `notified`, the threshold state, or the icon.
- The latch is in-memory only. A relaunch below the threshold alerts once again (intended: at most once per launch).

## 5. Icon

The menu bar / tray shows **only an icon — no text, no balance, no account name**.

| Balance state | Icon |
|---|---|
| `ok`, not below threshold | Monochrome (template) rounded-square chip with a cut-out `$`, system-tinted |
| `ok`, below threshold | Same chip mark, red |
| Error before any successful fetch | Neutral monochrome mark |
| Error after a successful fetch | Last confirmed state (§2) |

- macOS: template PNG (`isTemplate = true`) for the normal state (20 pt canvas, `$` transparent so the menu bar shows through); non-template red-tinted PNG (`#FF453A`) for the alert state.
- The app icon, notification icon, and popover mark are a matching original microchip symbol (three legs per side, `$`). Menu bar and app icons are original artwork generated procedurally (`shared/brand/README.md`); no DeepSeek artwork is used.
- Windows (later): `normal.ico` / `alert.ico` containing 16, 20, 24, 32, 48 px sizes, from the same design.
- If icon assets are missing, both menu bar icons fall back to a monochrome/red `dollarsign.circle` system symbol.

## 6. Popover / menu contents

Only shown after a click on the icon.

- **Balance:** USD `total_balance`, large, on the left of a header row. Its caption block sits to the right of the balance as stacked lines: `Topped-up $…`, `Granted $…`, and `Updated …`. The balance shrinks (down to 55 % of its 44 pt size) when needed so it never truncates beside the caption. Below the row is a plain-language status label naming the alert amount: `Above your $X alert`, `Below your $X alert`, `Checking…`, `Offline — showing last known`, or `No USD balance`. (No jargon such as "healthy", and no balance-vs-threshold bar.)
- **Last updated:** relative time of the last successful fetch as the third caption line (with the absolute date/time on hover). When the last attempt failed, the error banner appears below the header row in place of that line.
- **Alert below:** editable USD amount bound to `thresholdUSD`, with − and + buttons that step the amount by $1 (never below $0). Input accepts `.` or `,` as the decimal separator (`10.50` and `10,50` both mean $10.50), an optional leading `$`, and grouping separators when both are present (`1,234.56`, `1.234,56`).
- **Refresh every:** whole minutes bound to `refreshMinutes`, range 1–1440, with − and + buttons that step by 1 minute (clamped to the range). Invalid input is flagged and leaves the stored value and timer unchanged. Default 30.
- **Notifications:** toggle bound to `notificationsEnabled`. If the OS has denied notification permission, show a hint instead of silently failing.
- **API key:** once a key is saved it is not shown in the settings rows. A **Change API Key** button (footer) swaps the settings for a masked entry with Save and Cancel, bound to `apiKey`; stored only in the local config file (§7).
- **Open at Login:** toggle (macOS `SMAppService.mainApp`; Windows `HKCU\…\Run`).
- **Refresh** and **Quit**.
- **Footer:** `Change API Key` (left) and `Quit` (right) as soft-filled buttons; the version string sits next to the title in the header, not in the footer.
- **First run (no API key):** a short onboarding view asking for the API key and a "Save & Check" action; settings rows appear once a key exists.

## 7. Configuration

- JSON object, validated by [`config.schema.json`](config.schema.json):

  ```json
  {
    "apiKey": "sk-…",
    "thresholdUSD": 10,
    "notificationsEnabled": true,
    "refreshMinutes": 30
  }
  ```

- `refreshMinutes` is optional in older files: missing reads as `30`; values outside 1–1440 are clamped into the range.

- **macOS location:** `~/Library/Application Support/DeepSeekBalance/config.json`
- **Windows location (planned):** `%APPDATA%\DeepSeekBalance\config.json`
- File permissions: owner read/write only (`0600` on POSIX; per-user profile ACL on Windows). Writes are atomic (temp file + rename) and preserve permissions.
- The API key is stored **in plaintext in this file, like OpenCode stores its provider credentials**. It is deliberately not in the macOS Keychain or Windows Credential Manager. The file must never be logged, committed, or copied elsewhere.
- Missing or unreadable config → app starts in first-run state; corrupt JSON → treated as missing, with the corrupt file left untouched.

## 8. Notifications

- One OS notification per alert event (§4), with the default notification sound.
- Text: title "DeepSeek balance low", body `Balance $12.43 is below your $15.00 alert.` (amounts formatted with two decimals, `$` prefix).
- Permission is requested from the OS the first time notifications are needed (toggle enabled or first alert with notifications on), not at launch.
- If permission is denied, no error is raised beyond the hint in the popover.

## 9. Cross-platform parity checklist

Both implementations must satisfy these, verified against `shared/fixtures/`:

1. Picks the USD entry even when it is not first; treats a missing USD entry as `unavailable`.
2. Compares balances and thresholds as exact decimals (`"9.99"` < `10`, `"10.00"` not < `10`).
3. Latches: alerts once per crossing, re-arms on recovery, alerts when the threshold is raised above the current balance.
4. Never alerts or shows red on a failed fetch.
5. Writes config with owner-only permissions and atomic replace.
6. Icon shows no text in any state.
