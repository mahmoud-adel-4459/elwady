# AL WADI App Audit Report

Audit date: 30 November 2026. Scope: the Flutter app (`alwady_flutter/`), its Android configuration, and the Laravel API contracts it calls. Each finding was checked against the source code or a build before it was acted on.

Related reports: [Client requirements](CLIENT_REQUIREMENTS_COVERAGE.md) · [UI/UX](UI_UX_AUDIT.md) · [Bug fixes](BUG_FIX_REPORT.md) · [API integration](API_INTEGRATION_REPORT.md) · [Test results](TEST_RESULTS.md) · [Production readiness](PRODUCTION_READINESS.md) · [Release build](RELEASE_BUILD_REPORT.md)

## Findings from the APK inspection

The APK that was inspected was a **debug** build. Most of the reported issues come from the debug variant, not from the release configuration.

| Reported issue | Verified cause | Status |
|---|---|---|
| `android:debuggable` enabled | Debug builds only. The release manifest has no debuggable flag. | Not present in the release APK |
| Cleartext HTTP allowed | Enabled only in `android/app/src/debug/AndroidManifest.xml`. The release build uses `network_security_config.xml`, which has no cleartext exceptions. | Not present in the release APK |
| APK size of 105.4 MiB | Debug overhead (JIT kernel, unstripped engine). Images totalled 3.1 MB. | The release APK is 57.4 MB with three ABIs. Images are now 1.5 MB. |
| targetSdk 34 | Set in `android/app/build.gradle`. | Fixed: now 36 |
| Debug Flutter kernel and Vulkan validation libraries | Debug-only artifacts. | Not present in the release APK |
| Duplicate image and SVG assets | Confirmed: 4 byte-identical pairs and 22 files with no references. | Fixed: 22 files removed |
| Incomplete ABI compatibility | The release APK and AAB contain arm64-v8a, armeabi-v7a and x86_64. | Verified |
| Base URL `https://alwadiksa.net/api/v1/` | The default in `lib/main.dart`, which can be overridden with `--dart-define=API_BASE_URL`. HTTPS only. | No change needed |

## Issues found during the audit

| # | Severity | Finding | Status |
|---|---|---|---|
| 1 | High | The app had no way to pay the whole order with points (client item F7). The backend already supported `payment_method=wallet`. | Fixed |
| 2 | High | Cart lines could not be edited (client item F4). The backend already supported PATCH for every option. | Fixed |
| 3 | High | The session token was kept in memory only, so customers had to log in again on every launch. | Fixed: stored in Keystore/Keychain through `flutter_secure_storage` |
| 4 | High | In-app account deletion is disabled when the app uses the API, and the backend has no customer delete endpoint. Google Play and the App Store require account deletion for apps that let users create accounts. | **Open (blocker)**: needs a backend endpoint and a decision |
| 5 | Medium | The checkout total always said «شامل ضريبة القيمة المضافة», even when the server charged no tax. The tax rate defaults to 0 and VAT is still an open question with the client. | Fixed: shown only when the server's `tax_amount` is above 0 |
| 6 | Medium | The points toggle in checkout had no `Material` ancestor. This triggered a Flutter assertion and hid the tap ripple. | Fixed |
| 7 | Medium | The product quantity control was in the page body instead of the bottom bar, and the copy didn't match the client («أضف للسلة», «أكمل الطلب»). | Fixed |
| 8 | Medium | Product data fields (barcode, origin, specifications) are missing from both the API and the app (client item F3/B3). | **Open**: backend and app work needed |
| 9 | Low | Cart lines did not show the customer's butcher notes. | Fixed |
| 10 | Info | The local development database has no in-stock products: warehouse stock rows point to deleted products. | Open: data only, approval needed |

## Areas checked with no defect found

- **Duplicate checkout:** a `submitting` flag, a disabled button, and an `Idempotency-Key` header. The server caches only successful responses.
- **Server-side pricing:** cart unit prices come from `PricingService`, and points are quoted and debited on the server (`quoteRedemption`, `quoteFullCoverage`). The delivery price is re-checked at checkout (`DELIVERY_METHOD_PRICE_CHANGED`).
- **Mandatory cutting:** enforced in `CartService::assertCustomizationSelections` and mirrored in the app.
- **Network failures:** `AccountApi` uses an 8 s connect timeout and a 15 s request timeout, and screens show retry or error states.
- **Debug logging:** there are no `print` or `debugPrint` calls in `lib/`.
- **Authorization:** checked by backend tests (`AuthorizationAndBranchIsolationTest`, `OrderLifecycleAndSecurityAuditTest`), all passing.
