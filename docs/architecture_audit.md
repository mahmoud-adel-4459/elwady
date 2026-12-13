# Architecture Audit — Al-Wady Flutter App

Audit date: 2026-10-29. Branch: `main`. No application source was modified during this audit.
(`flutter pub get` was run as part of the baseline; `git status` is unchanged by it.)

## 1. Current architecture and technology stack

Flutter (SDK `>=3.5.0`), single package `alwady_app`, Arabic-only RTL (`Locale('ar','SA')`), Cairo font, Material 3 theme.
Dependencies: `provider ^6.1.1`, `http ^1.2.2`, `shared_preferences ^2.2.2`, `flutter_svg`, `flutter_localizations`. No router, DI, or serialization package. `intl` is imported in `cart_screen.dart` but is not declared in `pubspec.yaml` (transitive only).

Layout (~6.9k LOC in `lib/`, 19 screen files, 2 widget files):

```
lib/main.dart                  entry point + MaterialApp + flow switch
lib/core/{config,constants,theme,utils}
lib/data/api/{api_client,alwady_api}.dart
lib/data/repositories/catalog_repository.dart
lib/models/*.dart              7 plain model files
lib/providers/{app_provider,mock_catalog}.dart
lib/screens/*.dart             19 files
lib/widgets/{design_widgets,store_widgets}.dart
backend/   Laravel API (separate project, untracked, out of scope)
database/  MySQL schema + seed (untracked, out of scope)
```

## 2. State management

`provider` with **one** global `AppProvider extends ChangeNotifier` (547 lines), created in `main()` and injected via `ChangeNotifierProvider.value`. Screens read it with `context.read/watch/select` or `Consumer` (≈40 call sites across 18 files). Ephemeral UI state uses `setState` (≈44 uses, in forms, product details, cart, onboarding, OTP). No BLoC/Riverpod/GetX.

`AppProvider` owns: app flow/navigation, tab and category state, search, auth/OTP, profile, addresses, cards, wishlist, cart, orders, notifications flag, catalog, pricing totals, persistence, and API calls.

## 3. Navigation and dependency injection

- **Navigation**: hybrid. The top-level flow is an enum `AppFlow` (splash → onboarding → login → otp → profileSetup → locationPermission → main) rendered by a `switch` in `main.dart`. Inside `main`, tabs are `MainNavigationScreen` + `provider.currentTab`. Secondary screens use imperative `Navigator.push(MaterialPageRoute)` (≈55 `Navigator.` calls; 17 route constructions). No named routes, no deep links, no route guards. Back handling for the flow is custom (`PopScope` → `AppProvider.canExitApp/handleBack`).
- **DI**: none. `AppProvider` constructs `CatalogRepository()` and `AlwadyApi()` itself, which create `ApiClient()`/`http.Client()`. Not injectable or mockable without changing the constructor.

## 4. Feature inventory (≈ 25 screens/sheets)

| Feature | Files |
|---|---|
| Boot / onboarding | splash, onboarding |
| Auth | login, otp, profile_setup, location_permission |
| Catalog / home | home, categories, product_details, `StoreProductCard/Grid`, search |
| Cart / checkout / order | cart, checkout, thank_you, orders, order_tracking, flow_screens (`RateOrderScreen`) |
| Account | profile, account_screens (addresses, location picker, personal info, favorites), flow_screens (support, payment methods, address form) |
| Misc | notifications, main_navigation |

## 5. Data flow today

```
Screen --context.read--> AppProvider --> AlwadyApi --> ApiClient --> http --> Laravel /api/v1
                                   \--> CatalogRepository --> AlwadyApi / MockCatalog (fallback)
                                   \--> SharedPreferences (direct)
```

Real endpoints used: `GET /catalog`, `POST /orders`, `POST /auth/otp/verify`. Base URL from `--dart-define=API_BASE_URL` (default `10.0.2.2:8000` on Android, `127.0.0.1:8000` otherwise); `USE_API` define toggles mock mode. No auth header is ever attached to requests.

Persisted keys (SharedPreferences): `flow, tab, phoneForOtp, isFirstTimeUser, customerName, customerEmail, customerCity, customerPhone`.

Screens do **not** call `http`/`SharedPreferences`/`AlwadyApi` directly (verified by grep) — the data boundary at the UI is already clean.

## 6. Confirmed architectural problems

| # | Priority | Problem | Evidence |
|---|---|---|---|
| 1 | High | God object: `AppProvider` mixes navigation flow, auth, cart, orders, catalog, profile, addresses, cards, persistence, search, API. Every change notifies all listeners. | `lib/providers/app_provider.dart` (547 lines) |
| 2 | High | Business rules live in the provider and are untestable in isolation: price recalculation (`unitPrice * qty`), order payload mapping (incl. date formatting, `unit_price = totalPrice/quantity`), Arabic search normalization, phone normalization, local order-number fallback `5413 + orders.length`. | `app_provider.dart:212-231, 290-338, 438-493, 501-525` |
| 3 | High | No dependency injection: concrete `CatalogRepository`/`AlwadyApi` created inside the provider; `AppProvider()` constructor seeds a hard-coded cart item from `MockCatalog`. Tests cannot fake the backend. | `app_provider.dart:23-26, 196-209` |
| 4 | High | Silent error swallowing: `confirmOrder` falls back to a fake local order number on any API error (user sees success without a server order); `verifyOtpCode` returns `false` for every failure including network; catalog silently falls back to mock data. | `app_provider.dart:323-325, 459-461`; `catalog_repository.dart:41-47` |
| 5 | Medium | Mock/demo data baked into production state: default profile (name/email/phone), 3 default addresses, a saved card, wishlist `{1,3}`, `_registeredPhones` hard-coded, `unreadNotifications` constant `3`. | `app_provider.dart:124-189` |
| 6 | Medium | `apiToken`/`customerId` are held in memory only, never persisted and never sent as `Authorization`; session is not restored on cold start. (Backend contract is unknown — do not change without approval.) | `app_provider.dart:28-30, 454-456`; `api_client.dart:_headers` |
| 7 | Medium | `deleteAccount()` clears prefs then immediately re-persists state via `_persist()`; local-only, no API call. | `app_provider.dart:408-429` |
| 8 | Medium | Direct mutation of model: `updateQuantity` sets `item.quantity` and then replaces the item; `OrderRecord.delivered/rating` mutated by callers. | `app_provider.dart:507-510, 340-348` |
| 9 | Medium | Oversized UI files with mixed responsibilities: `flow_screens.dart` (712 lines, 5 unrelated screens/sheets), `account_screens.dart` (429), `store_widgets.dart` (462), `cart_screen.dart` (471), `product_details_screen.dart` (461). | file sizes |
| 10 | Medium | `ApiClient` has no timeout, no logging, no token handling; `http.Client` never closed. | `lib/data/api/api_client.dart` |
| 11 | Low | `filteredProducts` re-normalizes and runs `categories.firstWhere` on every access (no caching; throws if a product references an unknown category). | `app_provider.dart:212-231` |
| 12 | Low | Data-layer file imports from `providers/` (`catalog_repository.dart` → `mock_catalog.dart`): inverted dependency direction. | `catalog_repository.dart:5` |
| 13 | Low | `intl` used but not declared in `pubspec.yaml`. | `cart_screen.dart:2`; analyzer `depend_on_referenced_packages` |
| 14 | Low | No `CLAUDE.md`/architecture docs in the Flutter project; no tests for provider/repository/API. | repo root, `test/` |

Not confirmed (not reported as defects): resource-disposal leaks (no obvious ones in the inspected providers; per-screen controller disposal not exhaustively audited), circular imports (none seen between layers apart from #12), sensitive logging (no `print`/logging calls found).

## 7. Risks to UI/UX, functionality, compatibility

- **UI**: all screens read `AppProvider` getters directly; splitting the provider changes which object widgets subscribe to. A split must keep the same notification timing or screens will not rebuild (highest regression risk).
- **Persistence**: renaming/removing SharedPreferences keys would reset returning users' flow/profile. Keys must be kept as-is.
- **Backend**: request payloads (`/orders`, `/auth/otp/verify`) must remain byte-compatible, including `phone: _phoneForOtp` (formatted as `"<dial> <phone>"`).
- **Behavioural quirks to preserve**, even though questionable: local order-number fallback, mock-catalog fallback, OTP false-on-error, hard-coded demo data. Changing any of these is a behaviour change and needs explicit approval (see #4–#6).
- **Working tree**: 6 tracked files have uncommitted user changes and `backend/`, `database/`, `docs/`, `lib/core/config/`, `lib/data/`, `lib/providers/mock_catalog.dart` are untracked. Those untracked files include almost the entire current data layer. A refactor branch cannot be cleanly isolated from them until the user commits or confirms how to proceed.

## 8. Recommended target architecture

Pragmatic, incremental, **keeping Provider** and the current navigation. Full Clean Architecture (domain entities/use-cases for every feature) is not justified for ~7k LOC and 3 endpoints.

```
lib/
  core/            (existing) + core/network (ApiClient), core/storage (PrefsStore wrapper)
  data/            api/, repositories/ (CatalogRepository, OrderRepository, AuthRepository) behind abstract interfaces
  domain/          pure Dart: cart pricing, search normalization, phone normalization, order payload mapper
  models/          unchanged
  providers/       split AppProvider into focused ChangeNotifiers (see order below)
  screens/, widgets/   unchanged files; only provider access lines change if a split is approved
```

Principles: constructor injection into providers (wired in `main()`), repository interfaces so tests can fake them, pure functions for business rules, UI files untouched wherever possible.

## 9. Proposed migration order (each step independently shippable, UI untouched)

1. **Safety net**: add unit tests for the *current* `AppProvider` behaviour (cart totals/qty, search, phone normalization, order payload, OTP flow) using a fake API. Requires step 2's injection seam, so do the seam first, minimal.
2. **Injection seam**: add optional constructor params to `AppProvider` (`api`, `catalogRepository`, `SharedPreferences`) defaulting to current behaviour. No behaviour change.
3. **Extract pure business logic** from `AppProvider` into `domain/` functions (search normalization, phone normalization, order payload mapping, cart line repricing); provider delegates. Covered by the tests from step 1.
4. **Repositories behind interfaces** for orders and auth; fix dependency direction (#12) by moving `MockCatalog` fallback behind the repository boundary. Same endpoints, same fallbacks.
5. **Storage wrapper**: move SharedPreferences access into `core/storage` with identical keys.
6. **(Optional, needs separate approval) Split `AppProvider`** into Cart / Session / Catalog notifiers. Highest UI-touch risk because screens' `context.read<AppProvider>()` calls would change. Can be done with a facade that preserves `AppProvider`'s public API to avoid editing any screen.
7. **(Optional) Split `flow_screens.dart`** into one file per screen — pure move, no code edits.

Items #4–#6 of section 6 (error semantics, token persistence, demo data) are **behaviour changes** and are deliberately excluded from the plan until you decide on them.

## 10. Baseline testing status (run 2026-10-29, before any change)

| Command | Result |
|---|---|
| `flutter pub get` | OK (17 dependencies resolved; 30 have newer incompatible versions) |
| `dart format --output=none --set-exit-if-changed lib test` | **Fails**: 7 files would change — `main.dart`, `models/product.dart`, `screens/{checkout,flow_screens,onboarding,orders,profile}_screen.dart`. Pre-existing; not reformatted. |
| `flutter analyze` | **25 issues, all `info`** (0 errors/warnings): `prefer_const_constructors`, `curly_braces_in_flow_control_structures`, 2× `deprecated_member_use` (`activeColor` at `flow_screens.dart:701`, `TickerMode.of` at `store_widgets.dart:366`), 1× `depend_on_referenced_packages` (`intl`). |
| `flutter test` | **9 passed, 3 failed.** Failing: `design_verification_test.dart` "All application screens render at 320 / 390 / 430". Cause: Flutter framework error "ListTile background color or ink splashes may be invisible" (ListTile inside a `DecoratedBox` with a colour) on the **personal-info** screen (`PersonalInfoScreen`, `account_screens.dart`). Pre-existing, an actual rendering warning in current UI; not touched. |

Visual regression: **not yet established.** `design_verification_test.dart` renders screens at three widths but only asserts no exceptions; it does not compare screenshots. No golden files exist. A golden baseline should be captured before any UI-adjacent step (proposed as part of step 1).

## Open questions for you

1. The repo has uncommitted changes and untracked files that form the current data layer. Should I (a) work directly on `main` in the working tree without commits, or (b) wait for you to commit and then create a `refactor/architecture` branch? I will not commit or push either way.
2. Confirm scope: steps 1–5 only (no screen edits), or also the optional provider split (step 6) and file split (step 7)?
3. Should the pre-existing `PersonalInfoScreen` ListTile failure be left as-is (UI freeze) or fixed separately? I recommend leaving it and documenting it.
4. Do you want the known behaviour quirks in section 6 (#4–#6) preserved exactly, or addressed in a separate, explicitly approved change?
