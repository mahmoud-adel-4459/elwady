# Bug Fix Report

Each change below is in the working tree of `alwady_flutter/` and has not been committed. The repo already had unrelated uncommitted changes before this audit, so stage files selectively.

| # | Change | Files | Test |
|---|---|---|---|
| 1 | Pay the whole order with points: reads `points_payment_enabled` and `sar_per_point` from `GET loyalty`, adds a wallet option with balance check, sends `payment_method: wallet` without `loyalty_points`, and handles `POINTS_PAYMENT_DISABLED`, `LOYALTY_DISABLED` and `INSUFFICIENT_POINTS` | `lib/providers/app_provider.dart`, `lib/screens/checkout_screen.dart` | `account_flow_test`: four tests in the «pay the whole order with points» group |
| 2 | Persistent login in `flutter_secure_storage`. The token is written on login and register and deleted on sign-out. At launch, the session is checked with `GET profile`, and a 401 response returns the customer to login. | `pubspec.yaml`, `lib/main.dart`, `lib/providers/app_provider.dart` | `account_flow_test`: «session persistence» group (2 tests) |
| 3 | Cart line editing: `CartItem.weightId/cuttingId`, `AppProvider.updateCartItem` (PATCH), prefilled `ProductDetailsScreen(editing:)`, and an edit button in the cart | `lib/models/cart_item.dart`, `lib/providers/app_provider.dart`, `lib/screens/product_details_screen.dart`, `lib/screens/cart_screen.dart` | `account_flow_test` (PATCH keeps the id), `purchase_flow_test` (prefill and save in place) |
| 4 | Cart line shows the item's notes | `lib/screens/cart_screen.dart` | `purchase_flow_test` |
| 5 | VAT caption under the checkout total only when `tax_amount > 0` | `lib/screens/checkout_screen.dart` | Covered by the checkout widget tests |
| 6 | `Material` wrapper for the checkout points `SwitchListTile` (fixes an assertion and the invisible ripple) | `lib/screens/checkout_screen.dart` | The checkout widget tests failed before this fix |
| 7 | Quantity stepper moved to the product bottom bar; copy «أضف للسلة» and «أكمل الطلب» | `lib/screens/product_details_screen.dart`, `lib/screens/cart_screen.dart` | Journey tests and the design test at 320 px and 1.3× text |
| 8 | targetSdk 34 → 36 | `android/app/build.gradle` | Release build, then `aapt2 dump badging` |
| 9 | Removed 22 unreferenced or duplicate images (3.1 MB → 1.5 MB). Test fixtures now point to images the app still uses. | `assets/images/`, `test/catalog_fixture.dart`, `test/widget_test.dart` | Full suite |
| 10 | Added a 1.3× text-scale pass to the design verification test | `test/design_verification_test.dart` | Passed |

## Removed assets

`alwadi_logo_original.png`, `flag_AE/BH/EG/JO/KW/OM/QA.svg`, `header_Search.svg`, `hero_banner.jpg`, `logo_alwadi_sheep.svg`, `logo_alwadi_transparent_burgundy.png`, `logo_alwady_card.svg`, `logo_cleavers.svg`, `splash_logo_card.png`, `nav_home_selected.svg`, `nav_home_active_selected.svg`, `onboarding_1.jpg` (identical to the `.png`), `onboarding_3.jpg`, `product_1.jpg`, `product_3.jpg`, `product_4.jpg`.

These were checked against static paths and against the dynamic patterns `nav_*`, `social_*` and `feature-*`. All are tracked in git and can be restored with `git checkout -- assets/images/<file>`.

## Formatting side effect

`dart format lib test` also reformatted whitespace in six files that were not otherwise changed: `lib/data/device_location.dart`, `lib/providers/loyalty_provider.dart`, `lib/screens/location_permission_screen.dart`, `lib/screens/otp_screen.dart`, `test/catalog_api_test.dart` and `test/loyalty_provider_test.dart`. These files already had uncommitted changes, so the formatting was not reverted.
