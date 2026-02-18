# TRACK-006 Execution Plan

## Phase 1: Fix `create_order_from_cart` (HIGH — Price Manipulation)

- [x] Create `20260220000009_fix_checkout_security.sql` — merge V6 (payment_method, order_type) with V5 security logic:
  - [x] Restore modifier price validation from V2 (parse mi.modifiers JSONB, validate each selected option)
  - [x] Fix modifier JSON key format (support both snake_case `group_id` and camelCase `groupId`)
  - [x] Restore promo code server-side validation from V5 (lookup, expiration, assignment, usage_limit, redemption)
  - [x] Restore customer name lookup from V3 (profiles.full_name → orders.customer_name)
  - [x] Drop stale 8-param overload from V5
  - [x] REVOKE/GRANT for 10-param signature

## Phase 2: Fix `order_reviews` INSERT Policy (MEDIUM — Auth Bypass)

- [x] Create `20260220000010_fix_review_policy.sql` — add order ownership + status + restaurant checks

## Phase 3: Verification

- [x] Run `flutter analyze` on all 4 apps + delivery_ui — 0 issues
- [ ] Apply migrations to Supabase (user action — via MCP, SQL Editor, or `supabase db push`)
