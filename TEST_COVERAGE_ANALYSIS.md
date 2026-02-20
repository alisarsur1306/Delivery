# Test Coverage Analysis

**Date:** 2026-02-20
**Current state:** Zero test coverage across the entire codebase. No `test/` directories, no `_test.dart` files, no test configurations in any app or package.

---

## Executive Summary

This monorepo contains four Flutter apps, two shared packages, five Supabase Edge Functions, and complex SQL business logic — all with **zero automated tests**. The platform handles financial transactions (checkout, payments, promo codes), real-time delivery tracking, and multi-role access control. The absence of tests creates significant risk in the most critical business paths.

This document identifies and prioritizes the areas where tests would provide the highest return on investment.

---

## Priority 1 — CRITICAL (Financial & Security Logic)

These areas handle money, prevent fraud, or enforce access control. Bugs here directly cause financial loss or security breaches.

### 1.1 `create_order_from_cart()` SQL Function

**Location:** `supabase/migrations/` (latest: `20260220000011_create_order_eta_snapshot_param.sql`)

This is the single most critical function in the system. It performs server-side price calculation to prevent client-side manipulation. Test cases:

- **Price tampering:** Client sends a lower price than the DB menu item price — server must use DB price
- **Modifier tampering:** Client sends an invalid modifier ID or fake modifier price — server must reject or use DB price
- **Promo code validation:** Expired codes, usage limit enforcement, assigned-user (referral) codes used by wrong user, discount type (percent vs fixed), discount capped at subtotal
- **Restaurant closed:** Order creation must fail if `is_open = false`
- **Empty cart:** Zero subtotal handling
- **Input validation:** Delivery address length (5–500 chars), delivery fee range (0–100 NIS), ETA range (5–180 min), valid payment methods, valid order types
- **Pickup vs delivery:** Address optional for pickup, delivery fee = 0 for pickup
- **Concurrency:** Two simultaneous promo redemptions at the usage limit — only one should succeed

**Recommended approach:** pgTAP unit tests or a dedicated SQL test harness that runs against a test database.

### 1.2 `sign-payment-request` Edge Function

**Location:** `supabase/functions/sign-payment-request/index.ts`

Initiates Hyp payment gateway flow. Test cases:

- **JWT fraud check:** `customerId` in body must match JWT subject — prevents one user paying for another
- **Amount validation:** Zero, negative, and fractional agorot conversion (NIS × 100)
- **XML escaping:** Special characters in orderId/terminalNumber (`&`, `<`, `>`, `"`, `'`)
- **Hyp response parsing:** Success (resultCode 000), failure codes, malformed XML
- **Missing credentials:** Fallback placeholder URL when `HYP_API_URL` not configured
- **Rate limiting:** 10 req/min enforcement

### 1.3 `validate-promo` Edge Function

**Location:** `supabase/functions/validate-promo/index.ts`

Server-side promo validation prevents clients from applying unauthorized discounts. Test cases:

- **Code lookup:** Case-insensitive matching, nonexistent codes
- **Expiration:** Expired, not-yet-expired, null `valid_until` (never expires)
- **Assigned user:** Referral codes — user match, mismatch, null (public codes)
- **Usage limits:** Under limit, at limit, exceeded
- **Discount calculation:** Percent type (10%, 50%, 100%), fixed type, subtotal capping (max 5000 NIS)
- **JWT requirement:** Assigned codes without JWT auth, with invalid JWT

### 1.4 RLS (Row Level Security) Policies

**Location:** `supabase/migrations/20260115000002_rls.sql`

RLS is the sole authorization mechanism. Test cases:

- Customer cannot read another customer's orders
- Partner cannot read another partner's restaurant orders
- Courier cannot read unassigned orders
- Admin can read all records
- Customer can only read courier location for their own active order
- Menu items visible only for open restaurants (public), all for partner owner

**Recommended approach:** Integration tests with multiple Supabase client instances authenticated as different roles.

---

## Priority 2 — HIGH (Core Business Logic in `delivery_common`)

Pure Dart logic that can be tested with fast, isolated unit tests. No mocking of Supabase needed.

### 2.1 Order Status State Machine — `validNextStatuses()`

**Location:** `packages/delivery_common/lib/src/models.dart:411–426`

The order lifecycle enforcer. Every status transition in the system depends on this. Test cases:

| Current Status | Expected Valid Next Statuses |
|---|---|
| `CREATED` | `{CONFIRMED, REJECTED, CANCELLED}` |
| `CONFIRMED` | `{PREPARING, CANCELLED}` |
| `PREPARING` | `{READY_FOR_PICKUP, CANCELLED}` |
| `READY_FOR_PICKUP` | `{OUT_FOR_DELIVERY, CANCELLED}` |
| `OUT_FOR_DELIVERY` | `{DELIVERED, CANCELLED}` |
| `DELIVERED` | `{}` (terminal) |
| `REJECTED` | `{}` (terminal) |
| `CANCELLED` | `{}` (terminal) |
| Unknown string | `{CANCELLED}` |

### 2.2 `Restaurant.isCurrentlyOpen` Getter

**Location:** `packages/delivery_common/lib/src/models.dart:100–116`

Time-dependent logic with weekday mapping. Test cases:

- Weekday mapping: `DateTime.weekday` (1=Mon…7=Sun) mapped to DB format (0=Sun, 1=Mon…6=Sat)
- Time window: Current time within open/close range → true
- Time window: Current time outside range → false
- Null `openingHours` → falls back to `isOpen` flag
- Missing day schedule → false
- Missing open/close times → false
- Edge: Exactly at open time (inclusive), exactly at close time (inclusive)

### 2.3 Price & Financial Functions

**`formatPrice(num amount)`** — `models.dart:8–15`
- Whole numbers: `29.0` → `"29 ₪"` (no decimals)
- Fractional: `29.90` → `"29.90 ₪"`
- Zero: `0` → `"0 ₪"`
- Small values: `0.01` → `"0.01 ₪"`

**`computeModifiersTotal(List<SelectedModifier>)`** — `models.dart:303–304`
- Empty list → 0.0
- Multiple modifiers summed correctly
- Floating point precision (e.g., 3 × 3.33)

**`parsePaymentAmount(String input)`** — `result.dart:17–24`
- Empty string → `Left('Amount is required')`
- Non-numeric → `Left('Invalid amount')`
- Negative → `Left('Amount cannot be negative')`
- Valid → `Right(PaymentAmountResult(value))`
- Zero → `Right` (valid)

### 2.4 Safe JSON Parsing Helpers

**Location:** `models.dart:18–37` — `_str()`, `_int()`, `_num()`, `_dateTime()`

These prevent `type 'Null' is not a subtype of type 'String'` crashes across all model deserialization. Test cases:

- Key exists with correct type → returns value
- Key exists with wrong type (e.g., String where int expected) → returns null
- Key missing → returns null
- Key exists with null value → returns null

### 2.5 Model Deserialization

Complex models with nested relations that parse Supabase PostgREST responses:

- **`Order.fromJson()`** — Nested `restaurant`, `items[]`, `courierLocation` (all nullable)
- **`MenuItem.fromJson()`** — JSONB `modifiers` → `MenuItemModifiers` computed property
- **`Restaurant.fromJson()`** — JSONB `openingHours` map parsing
- **`OrderItem.fromJson()`** — `modifiers` snapshot as JSONB

### 2.6 Auth Error Mapping — `authErrorMessage()`

**Location:** `packages/delivery_common/lib/src/strings.dart:209–229`

Maps raw Supabase error strings to user-friendly Hebrew messages. Test cases:

- `"invalid login credentials"` → translated invalid credentials message
- `"email not confirmed"` → translated email confirmation message
- `"user already registered"` → translated already registered message
- `"password"` (substring match) → translated password error
- Unknown error → raw string returned as fallback
- Null/empty → generic "something went wrong"

### 2.7 Cache Manager TTL Logic

**Location:** `packages/delivery_common/lib/src/cache_manager.dart`

- `get()` returns data if TTL not expired
- `get()` returns null and removes entry if TTL expired
- `invalidate()` removes specific key
- `clear()` removes all entries

---

## Priority 3 — HIGH (Critical App-Level Business Logic)

### 3.1 Cart Provider (Customer App)

**Location:** `apps/customer_app/lib/providers/cart_provider.dart`

- Stable cart keys: `menuItemId|modifiers_hash` distinguishes same item with different modifiers
- Add/remove/quantity management
- Modifier pricing: base price + computed modifier total
- Debounced persistence (500ms) to SharedPreferences
- Per-restaurant cart isolation

### 3.2 Checkout Flow (Customer App — CartScreen)

**Location:** `apps/customer_app/lib/screens/cart_screen.dart`

End-to-end checkout orchestration:

- Delivery vs. pickup toggle (affects required fields and fee)
- Pre-checkout ETA fetch (Edge Function)
- Promo code validation (Edge Function)
- Minimum order threshold check
- Payment method selection and persistence
- `create_order_from_cart` RPC call with validated parameters
- Error handling at each step

### 3.3 Courier Location Tracking (Courier App)

**Location:** `apps/courier_app/lib/courier_location_service.dart`, `location_task_handler.dart`, `pending_location_store.dart`

- **Adaptive filtering:** 20m when moving, 50m when stationary, 100m geofence near restaurant
- **Stationary detection:** 3 recent positions all within 40m → stationary mode
- **Offline queue:** SQLite persistence for location updates when offline
- **Queue flush:** FIFO pop + retry on reconnect
- **Pending queue warning:** UI threshold at 20 items

### 3.4 KDS Order Workflow (Partner App — OrdersScreen)

**Location:** `apps/partner_app/lib/screens/orders_screen.dart`

- Prep time selection (5–35 min in 5-min increments)
- Status transitions: CREATED → CONFIRMED → PREPARING → READY_FOR_PICKUP
- Thermal printer integration with error type classification
- Auto-print toggle on order confirm
- Offline queue for status updates

### 3.5 Admin Order Filtering & Courier Assignment

**Location:** `apps/admin_app/lib/screens/orders_screen.dart`

- Multi-filter query: status, type, date range, restaurant, payment method, price range
- Pagination: 50 per page with offset
- Courier assignment: Haversine distance sorting, online courier prioritization

---

## Priority 4 — MEDIUM (ETA & Distance Calculations)

### 4.1 ETA Edge Functions

Three Edge Functions share haversine distance calculation and ETA logic:

**`discovery-eta`** — Bulk ETA for restaurant list
- Haversine accuracy (known lat/lng pairs)
- Distance-to-minutes conversion: `distance_km × 3`, capped [10, 45]
- ETA = prep_speed + delivery minutes
- Fallback to 25 min when coordinates missing

**`pre-checkout-eta`** — ETA + delivery fee before checkout
- Delivery fee: 10 NIS + 2 NIS/km
- Subscription discount: active subscription → 0 fee
- Google Maps fallback chain: Maps API → haversine → constant
- ETA snapshot recording (non-blocking)

**`delivery-eta`** — Live ETA during delivery
- Location fallback: courier location → restaurant location → order.eta_minutes
- Location age check: >30 min old → ignore live deduction
- Minimum ETA cap: 5 minutes

### 4.2 Haversine Distance (Shared Across Apps)

Used in customer (order tracking), courier (available orders), and admin (courier assignment). Each app has its own implementation — consider extracting to `delivery_common` and testing once.

---

## Priority 5 — MEDIUM (Shared UI Components)

### 5.1 `SearchBarCustom` Widget

**Location:** `packages/delivery_ui/lib/widgets/search_bar_custom.dart`

- Debounce timer (300ms): rapid text changes cancel previous timer
- Clear button visibility tied to text content
- Controller lifecycle (owns vs. wraps external)

### 5.2 `OrderStatusStepper` Widget

**Location:** `packages/delivery_ui/lib/widgets/order_status_stepper.dart`

- Progress calculation: `(currentIndex + 1) / flow.length`
- Rejected state: X icon, error color, progress capped
- Delivery vs. pickup flow selection

### 5.3 `RestaurantCard` Widget

**Location:** `packages/delivery_ui/lib/widgets/restaurant_card.dart`

- Dual layout modes (compact grid vs. list)
- Closed state overlay
- Image error fallback
- Accessibility: aggregated semantic labels

---

## Priority 6 — LOWER (Standard Patterns)

- **Auth screens** (all 4 apps): Email regex, password length validation
- **Profile management** (customer): Simple CRUD
- **Theme generation**: Light/dark mode, seed color schemes
- **Translation service**: 3-tier fallback (cache → asset → remote), interpolation
- **Locale provider**: Device language detection, persistence

---

## Recommended Testing Strategy

### Phase 1: Unit Tests (Highest ROI, lowest effort)

**Target:** `packages/delivery_common/test/`

| Test file | Covers | Est. test count |
|---|---|---|
| `models_test.dart` | `validNextStatuses`, `formatPrice`, `isCurrentlyOpen`, `computeModifiersTotal`, safe parsing helpers, model deserialization | ~40 |
| `result_test.dart` | `parsePaymentAmount` | ~8 |
| `strings_test.dart` | `authErrorMessage`, `orderStatusLabel`, `disputeStatusLabel` | ~15 |
| `cache_manager_test.dart` | TTL expiry, invalidation, clear | ~10 |

**Total: ~73 unit tests** covering the most critical shared logic with zero infrastructure needed.

### Phase 2: Edge Function Tests

**Target:** `supabase/functions/*/index.test.ts` (Deno test runner)

| Test file | Covers | Est. test count |
|---|---|---|
| `validate-promo/index.test.ts` | Promo validation, discount calc, usage limits | ~20 |
| `sign-payment-request/index.test.ts` | JWT validation, amount conversion, XML escaping | ~15 |
| `pre-checkout-eta/index.test.ts` | Fee calc, subscription discount, Maps fallback | ~15 |
| `discovery-eta/index.test.ts` | Haversine, distance-to-time, rate limiting | ~12 |
| `delivery-eta/index.test.ts` | Fallback chain, age deduction, min cap | ~10 |

**Total: ~72 tests** for server-side business logic.

### Phase 3: Database Tests

**Target:** `supabase/tests/` (pgTAP or custom SQL test harness)

| Area | Covers | Est. test count |
|---|---|---|
| `create_order_from_cart` | Price validation, promo, modifiers, input validation | ~25 |
| RLS policies | Cross-role access control for all tables | ~20 |

**Total: ~45 tests** for the database layer.

### Phase 4: Widget & Integration Tests

**Target:** `apps/*/test/` and `packages/delivery_ui/test/`

Focus on widgets with significant logic:

| Area | Covers | Est. test count |
|---|---|---|
| Cart provider | Key generation, quantity, persistence | ~15 |
| Courier location service | Adaptive filtering, stationary detection, queue | ~12 |
| SearchBarCustom | Debounce, clear, controller lifecycle | ~5 |
| OrderStatusStepper | Progress calc, rejected state | ~5 |
| Thermal printer service | Error type classification, timeout | ~8 |

**Total: ~45 widget/integration tests.**

---

## Summary

| Phase | Scope | Test Count | Dependencies |
|---|---|---|---|
| **Phase 1** | `delivery_common` unit tests | ~73 | None (pure Dart) |
| **Phase 2** | Edge Function tests | ~72 | Deno test runner, mock HTTP |
| **Phase 3** | Database tests | ~45 | Test database, pgTAP |
| **Phase 4** | Widget & integration tests | ~45 | Flutter test, mockito |
| **Total** | | **~235** | |

Phase 1 should be started immediately — it requires no infrastructure, covers the most critical business logic, and can be completed independently of other work.
