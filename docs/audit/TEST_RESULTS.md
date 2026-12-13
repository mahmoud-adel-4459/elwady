# Test Results

Only commands that were actually run are listed as executed. Run date: 30 November 2026. Flutter 3.47.7, PHP 8.4, Laravel 13.

## Executed

| Suite | Command | Result |
|---|---|---|
| Flutter static analysis | `flutter analyze lib test` | **No issues** |
| Flutter unit and widget tests | `flutter test` | **40 passed, 1 skipped** (the live API test, which needs `CATALOG_TEST_BASE_URL`) |
| Design verification (29 screen states × 4 configurations) | Part of `flutter test` | **Passed** at 320, 390 and 430 px, and at 360 px with 1.3× text |
| Live catalog test against the local backend | `flutter test test/catalog_api_test.dart --dart-define=CATALOG_TEST_BASE_URL=http://192.168.1.83:8000/api/v1/` | **Failed:** `products` was empty (data state, see [API report](API_INTEGRATION_REPORT.md)) |
| Backend contract tests | `php artisan test --compact` on the LoyaltyPoints, CartCheckoutAndCoupon, ProductCustomization and Authentication test files | **48 passed, 319 assertions** |
| Backend full suite | `php artisan test --compact` | **174 passed, 1090 assertions** |
| Release APK and AAB build | `flutter build apk --release`, `flutter build appbundle --release` (verification key) | **Built** (see [release report](RELEASE_BUILD_REPORT.md)) |
| Release artifact checks | `aapt2 dump badging`, `zipalign -c -P 16`, `llvm-readelf -l` | **Passed** |

## New tests added in this audit

- Session persistence: token stored and restored; an expired token returns the customer to login.
- Pay with points: sends a wallet checkout; disabled when the balance is too low; hidden when the admin hasn't enabled it; a server rejection keeps the order unplaced.
- Cart editing: PATCH keeps the server id; a cart line reopens prefilled and saves in place.

## Not executed

| Item | Reason |
|---|---|
| On-device and emulator end-to-end journey | No Android device was connected, and no emulator was set up. |
| Flutter `integration_test` | The project has no `integration_test/` directory. |
| Full local checkout journey | The local catalog has no in-stock products. Seeding stock needs approval. |
| Real SMS (Authentica or Corbit) | Not part of this run. The `local` environment uses fixed code `123456`. |
| Production-signed build | Production keystore variables were not set in this shell. |
| iOS build | Out of scope for this Android release audit. |

No production records were changed and no real orders were placed.
