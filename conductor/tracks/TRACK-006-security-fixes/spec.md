# TRACK-006: Security Fixes — Checkout Price Manipulation & Review Auth Bypass

## Goal

Fix two security vulnerabilities found in the security review:

1. **HIGH — Price Manipulation**: The active `create_order_from_cart` (10-param V6) ignores modifier prices, skips server-side promo code validation, and dropped customer name lookup — a regression from V2-V5.

2. **MEDIUM — Review Auth Bypass**: The `order_reviews` INSERT RLS policy only checks `auth.uid() = customer_id` without verifying order ownership, DELIVERED status, or restaurant match.

## Scope

- 2 new SQL migrations (no Flutter code changes needed)
- `20260220000009_fix_checkout_security.sql` — corrected `create_order_from_cart`
- `20260220000010_fix_review_policy.sql` — corrected review INSERT policy

## Success Criteria

- Modifier prices are validated server-side and included in order total
- Promo codes are validated server-side (lookup, expiration, assignment, usage limit, redemption tracking)
- Customer name is populated from profiles on order creation
- Reviews can only be inserted for DELIVERED orders owned by the authenticated customer
- `flutter analyze` passes on all 4 apps + delivery_ui (0 issues)
