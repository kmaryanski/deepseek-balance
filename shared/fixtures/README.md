# Balance API fixtures

Sample `GET /user/balance` responses used by every platform's test suite to verify the rules in [`../../SPEC.md`](../../SPEC.md).

| File | Scenario | Expected result |
|---|---|---|
| `balance-usd.json` | Single USD entry | `ok`, balance `12.43`, granted `2.43`, topped-up `10.00` |
| `balance-usd-and-cny.json` | CNY first, USD second | `ok`, USD entry chosen (`12.43`), CNY ignored |
| `balance-cny-only.json` | No USD entry | `unavailable` (not an error, no alert) |
| `balance-zero.json` | USD balance `0.00`, `is_available: false` | `ok`, balance `0.00` → below any positive threshold |
| `error-401.json` | Invalid API key (representative error body) | `authError` (HTTP 401) |

Amounts are decimal strings in the real API and in every fixture.
