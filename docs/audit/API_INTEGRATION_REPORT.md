# API Integration Report

Base URL: `https://alwadiksa.net/api/v1/` (override with `--dart-define=API_BASE_URL=...`). The client is `dart:io` `HttpClient` with an 8 s connect timeout and a 15 s request timeout. Responses use `{success, data, code}`.

## Contract checks

| Endpoint | App usage | Checked against | Result |
|---|---|---|---|
| `POST auth/otp/request`, `auth/otp/verify`, `auth/register` | Login and registration | `AuthenticationTest` (backend) and `account_flow_test` | OK |
| `GET profile` | **New:** validates a restored session at launch | `ProfileController::show` → `UserResource` (`name`, `phone`, `email`) | OK |
| `GET loyalty` | Balance, `min_redeem_points`, **new:** `points_payment_enabled`, `sar_per_point`, `enabled` | `LoyaltyController::show` | OK |
| `POST loyalty/quote` | Partial redemption quote | `LoyaltyPointsTest` | OK |
| `POST cart/items`, `PATCH cart/items/{id}`, `DELETE cart/items/{id}` | Add, **edit (new)**, quantity, remove | `UpdateCartItemRequest` accepts `product_weight_option_id`, `cutting_preparation_option_id`, `packaging`, `preferences`, `quantity`, `notes` | OK |
| `GET delivery-slots?date=` | Slot list | `DeliveryScheduleTest` | OK |
| `POST checkout` (`Idempotency-Key`) | `payment_method: cash` or **`wallet` (new)** | `CheckoutRequest` (`PaymentMethod` enum includes `wallet`), `OrderService::checkout` | OK |
| `GET products`, `categories`, `promotions` | Catalog | Live test against the local API | **Failed locally: 0 products** (data issue, see below) |

## Server-side enforcement (checked in backend code and tests)

- **Prices:** line prices come from `PricingService::unitPrice`, not from the client. The client sends only option ids and quantities.
- **Delivery fee:** the client sends `delivery_method_price`, and the server rejects a mismatch with `DELIVERY_METHOD_PRICE_CHANGED`.
- **Points:** the redemption discount (`quoteRedemption`) and full-payment points (`quoteFullCoverage`) are computed on the server under a row lock. When paying by wallet, the client never sends a points amount.
- **Idempotency:** the middleware caches only 2xx responses and returns 409 if the same key is reused with a different body. That's why the app may unlock the payment choice only after a definite 4xx rejection.

## Error codes the app now handles

`DELIVERY_SLOT_UNAVAILABLE`, `DELIVERY_METHOD_REQUIRED/UNAVAILABLE/PRICE_CHANGED`, `REGISTRATION_TOKEN_INVALID`, `POINTS_PAYMENT_DISABLED` (new), `LOYALTY_DISABLED` (new), `INSUFFICIENT_POINTS` (new), and 401 on a restored session (new).

## Local backend data issue

`GET products` on the local backend returns an empty list. The catalog only lists products with stock in the warehouse branch `RUH-01`. All 10 stock rows there belong to soft-deleted products, and none of the 40 active products have stock. This is a data state, not a code defect. Check production stock the same way before release.
