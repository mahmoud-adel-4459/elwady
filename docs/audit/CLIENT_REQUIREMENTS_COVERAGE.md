# Client Requirements Coverage

The items below come from the approved plan, `docs/superpowers/plans/2026-11-28-alwadi-client-modifications.md` in the backend repo. An item is marked **Done** only when the code path is wired to the API and covered by a passing test. UI strings alone don't count.

| Client note | Backend | App | Evidence | Status |
|---|---|---|---|---|
| Mandatory cutting («الرجاء اختيار التقطيع») | `CartService` returns 422 on `cutting_preparation_option_id` when a cut applies to the chosen portion | Add is blocked, and the screen scrolls to the error | `purchase_flow_test` journey and `ProductCustomizationTest` | Done. Cutting is required whenever a cut applies to the chosen portion; there is no per-product `requires_cutting` flag. |
| Weight range | `weight_max_kg` in `ProductResource` | `weightMaxKg` parsed and shown | `catalog_api_test` | Done |
| Points price on the product | `points_price` (`LoyaltyService::pointsPriceFor`) | Card shown when present | `catalog_api_test`, `LoyaltyPointsTest` | Done |
| Pay the whole order with points (admin-controlled) | `points_payment_enabled`, `quoteFullCoverage`, `POINTS_PAYMENT_DISABLED`, `INSUFFICIENT_POINTS` | **Added in this audit:** wallet option, «رصيدك لا يكفي» when the balance is too low, and errors handled | 4 new tests in `account_flow_test` | Done |
| Edit a cart item and keep selections | `PATCH cart/items/{id}` accepts every option | **Added in this audit:** edit button, prefilled screen, PATCH that keeps the server id | 2 new tests | Done |
| Butcher notes shown in the cart | Stored on the cart item | **Added in this audit:** notes shown on the cart line | Cart edit widget test | Done |
| Bottom bar (quantity + price + «أضف للسلة») | n/a | **Added in this audit:** stepper moved to the bottom bar; label «أضف للسلة» | Journey test, design test at 320 px and 1.3× text | Done |
| «أكمل الطلب» button | n/a | **Changed in this audit** from «إتمام الطلب» | Journey tests | Done |
| Delivery days and times from the backend | `GET delivery-slots`, `DELIVERY_SLOT_UNAVAILABLE` | Slots loaded per day; a slot conflict returns the customer to slot selection | `account_flow_test` | Done |
| Show the delivery slot after checkout | `scheduled_at` | Checkout and thank-you screens show the date and slot | `purchase_flow_test` | Done |
| Packaging and preferences | Validated on the server | Required packaging blocks add | Journey test | Done |
| Product data (description, origin, barcode, specifications) | Only `description` exists | Only the description is shown | — | **Not done.** Needs a backend migration, admin form fields and an app section. |
| «السعر شامل الضريبة» | `price_with_tax` returned; `ALWADI_TAX_RATE` defaults to 0 | The label shows only when the server sends a tax-inclusive price or tax | — | **Waiting on the client.** The plan says not to add the label until VAT is confirmed. |
| Strict points payment rules | Admin on/off, full balance required, whole order only | Mirrors the server | — | Built as the plan describes. Whether extra limits are needed is still open with the client. |
| Keep the white/red theme | n/a | No palette changes | — | Done |

## Open client decisions (unchanged)

1. Are catalog prices VAT-inclusive?
2. Does paying with points need limits beyond the admin switch and a sufficient balance?
