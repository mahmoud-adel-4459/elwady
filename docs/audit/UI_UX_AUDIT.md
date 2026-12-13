# UI/UX Audit

## Method

- `test/design_verification_test.dart` renders 29 screen states (splash, onboarding, login, OTP, profile setup, location, home, categories, listing, search, product and carcass details, cart, checkout, thank-you, tracking, orders, profile, addresses, notifications, favorites, weight-adjustment notice). It scrolls each screen to the bottom and fails on any overflow or framework exception.
- **Added in this audit:** a fourth pass at 360 px with 1.3× system text scale, on top of the existing 320, 390 and 430 px passes. The app doesn't clamp text scaling, so this reflects a phone with a larger font setting.
- **Not done:** visual review on a physical device. No device was connected during the audit; see [TEST_RESULTS.md](TEST_RESULTS.md).

## Results

| Area | Result |
|---|---|
| RTL | Locale is fixed to `ar_SA` and all screens render RTL. No mirrored-icon or alignment defects found in the automated passes. |
| Overflow | No overflow at 320, 390 or 430 px, or at 360 px with 1.3× text. |
| Keyboard | The product notes field keeps the total and the add button above a 300 px keyboard (journey test). |
| Loading, empty and error states | Present for the catalog, orders (`ordersFailed`), cart, slots («لا توجد مواعيد متاحة»), loyalty quote retry, and checkout errors. |
| Checkout points toggle | **Fixed:** `SwitchListTile` had no `Material` ancestor inside a colored panel, so the tap ripple was invisible and Flutter asserted. |
| VAT caption | **Fixed:** «شامل ضريبة القيمة المضافة» was always shown under the checkout total. It now shows only when the server charged tax. |
| Product bottom bar | **Changed:** the quantity stepper moved from the page body to the bottom bar. The bar now has two rows (stepper and total, then a full-width «أضف للسلة») so it fits 320 px at 1.3× text. |
| Cart | **Added:** an edit button on each line, and the line's notes are shown. |
| Brand | White/red palette unchanged (`lib/core/constants/colors.dart`). |

## Still to check on a device

- Real font rendering and Saudi Riyal glyph on Android 8–16.
- Gesture navigation and the back button through checkout, then the thank-you screen.
- The location permission flow on Android 16.
