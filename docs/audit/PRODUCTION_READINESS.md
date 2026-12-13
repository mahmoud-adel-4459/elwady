# Production Readiness

**Verdict: ready for Google Play internal testing.** The store blockers are closed in code. Before production rollout, deploy the backend (migrations + the deletion page) and run the device journey once more.

## Blockers (updated 2026-12-01)

| # | Item | Status |
|---|---|---|
| 1 | **Account deletion.** | **Done.** `DELETE /api/v1/account` anonymizes the customer (name, phone, email, addresses, cart, wishlist, notifications, OTPs, tokens, order address snapshots), forfeits points and soft-deletes the user. Orders and invoices stay without personal data. Blocked while an order is in progress or the wallet has a balance. The app's «حذف الحساب» calls it. Public web page for Google Play: **`https://alwadiksa.net/account/delete`** (phone + OTP), live once the backend is deployed. |
| 2 | **Production signing.** | **Done.** Upload key generated, signed AAB `1.0.0+2` built and verified. See [RELEASE_BUILD_REPORT.md](RELEASE_BUILD_REPORT.md). |
| 3 | **On-device verification.** | **Done on Android 16 (CPH2711)** before this round: login, OTP, cart edit, slot, cash checkout. Re-run after this round was blocked by the phone's USB-debugging authorization prompt. |

## Tablets, foldables and landscape (2026-12-01)

Every device supports portrait and landscape. Phones keep their layout; from 600 px the content gets more grid columns and a readable width cap, and from 840 px (tablets, iPads, phones held sideways) navigation moves to a side rail, product details and the cart switch to two panes. Verified by widget tests at 19 sizes, from a Flip cover screen (260×512) to iPad Pro landscape (1366×1024), including phone landscape at 1.3× text. Not run on a physical tablet, foldable or iPad.

## Not blocking, but decide before launch

- **Product data section** (barcode, origin, specifications): built (admin form, API, app section «بيانات المنتج»). Fill the data in the dashboard.
- **iOS signing:** needs a Mac with Xcode and an Apple Developer account.
- **VAT wording:** waiting for the client to confirm whether prices include VAT.
- **Points payment limits:** waiting for the client.
- **Catalog stock:** the local database has no in-stock products. Confirm production stock in warehouse `RUH-01` before launch.
- **Real SMS:** test Authentica and Corbit on staging with `OTP_STAGING_FIXED_CODE` empty.

## Ready

- Release build: targetSdk 36, not debuggable, no cleartext, 16 KB aligned, three ABIs, R8 enabled.
- Session token kept in Keystore/Keychain and checked at launch.
- Server-side validation of prices, delivery fee, slots, cutting and points.
- Duplicate checkout protection (client guard plus idempotency key).
- Timeouts and error states for network failures.
- Static analysis is clean, 40 Flutter tests pass, and the full 174-test backend suite passes.
