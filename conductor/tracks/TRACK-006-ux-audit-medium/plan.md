# TRACK-006: UX Audit — Remaining High & Medium Priority Fixes

## Spec
Implement ALL remaining UX audit findings after TRACK-005. Covers 23 items across 4 apps.

---

## Phase 1: Customer App (5 tasks)

- [ ] Task 1.1: Persist payment method between orders
  - File: `apps/customer_app/lib/screens/cart_screen.dart`
  - Save last-used payment method to SharedPreferences
  - Load it on CartScreen init, pre-select in SegmentedButton
  - Acceptance: Payment method remembered across orders

- [ ] Task 1.2: Phone TextField textDirection: ltr
  - File: `apps/customer_app/lib/screens/auth_screen.dart`, `profile_screen.dart`
  - Add `textDirection: TextDirection.ltr` to phone number TextFields
  - Acceptance: Phone numbers display LTR in RTL UI

- [ ] Task 1.3: Profile screen visual grouping
  - File: `apps/customer_app/lib/screens/profile_screen.dart`
  - Group related items into Cards (Account, Preferences, Support)
  - Add section headers and dividers
  - Acceptance: Profile items visually grouped

- [ ] Task 1.4: Minimum order validation in UI
  - File: `apps/customer_app/lib/screens/cart_screen.dart`
  - Check restaurant's `min_order` value against subtotal
  - Show warning message and disable checkout if below minimum
  - Acceptance: User sees "Minimum order ₪X" message

- [ ] Task 1.5: Points redemption flow in loyalty screen
  - File: `apps/customer_app/lib/screens/loyalty_screen.dart`
  - Add "Redeem Points" button that generates a promo code
  - Show available redemption tiers (e.g., 100pts = ₪10)
  - Acceptance: User can redeem loyalty points for discount

---

## Phase 2: Partner App (6 tasks)

- [ ] Task 2.1: "Copy hours to all days" shortcut
  - File: `apps/partner_app/lib/screens/settings_screen.dart`
  - Add button in opening hours editor to copy current day's hours to all other days
  - Acceptance: One-tap to set uniform hours

- [ ] Task 2.2: Unsaved-changes guard on modifier editor
  - File: `apps/partner_app/lib/screens/menu_editor_screen.dart`
  - Track dirty state when modifiers are edited
  - Show confirmation dialog on back/dismiss if unsaved changes exist
  - Acceptance: Accidental loss of modifier edits prevented

- [ ] Task 2.3: Delete icon visual differentiation
  - File: `apps/partner_app/lib/screens/menu_editor_screen.dart`
  - Make delete icons red/outlined, add icons green/filled
  - Ensure visual hierarchy: destructive actions look distinct
  - Acceptance: Delete buttons visually distinct from add buttons

- [ ] Task 2.4: Specific print failure error messages
  - File: `apps/partner_app/lib/thermal_printer_service.dart`, `settings_screen.dart`
  - Differentiate: connection refused, timeout, paper out, unknown
  - Show actionable error message per failure type
  - Acceptance: Partner knows why printing failed

- [ ] Task 2.5: Auto-print on order approval
  - File: `apps/partner_app/lib/screens/orders_screen.dart`
  - When order status changes to CONFIRMED, auto-trigger print
  - Add toggle in settings to enable/disable auto-print
  - Acceptance: Orders print automatically when approved

- [ ] Task 2.6: Swipe to claim order (reduced friction)
  - File: `apps/partner_app/lib/screens/orders_screen.dart`
  - Replace confirm dialog with Dismissible swipe-to-confirm pattern
  - Show undo SnackBar after claim
  - Acceptance: Single swipe to accept, undo available

---

## Phase 3: Courier App (3 tasks)

- [ ] Task 3.1: Enlarge progress dots (12dp → 24dp)
  - File: `apps/customer_app/lib/screens/order_track_screen.dart`
  - Increase `_StepDot` size from 24/32 to 32/40 for better visibility
  - Acceptance: Progress dots visible at arm's length

- [ ] Task 3.2: Request location permission at go-online
  - File: `apps/courier_app/lib/screens/home_screen.dart`
  - Check and request location permission when toggling online
  - Show explanation dialog if permission denied
  - Don't allow going online without location permission
  - Acceptance: Permission requested proactively, not at first delivery

- [ ] Task 3.3: Swipe to claim available order
  - File: `apps/courier_app/lib/screens/available_screen.dart`
  - Replace confirmation dialog with swipe gesture + undo SnackBar
  - Acceptance: Single swipe to claim, undo available for 5 seconds

---

## Phase 4: Admin App (5 tasks)

- [ ] Task 4.1: Role names in Hebrew
  - File: `apps/admin_app/lib/screens/users_screen.dart`
  - Map role values to Hebrew labels: customer→לקוח, courier→שליח, partner→שותף, admin→מנהל
  - Acceptance: Role names display in Hebrew

- [ ] Task 4.2: User search supports email
  - File: `apps/admin_app/lib/screens/users_screen.dart`
  - Expand search to match both name AND email fields
  - Acceptance: Admin can find users by email

- [ ] Task 4.3: Dispute type filter as dropdown
  - File: `apps/admin_app/lib/screens/disputes_screen.dart`
  - Replace free-text filter with DropdownButtonFormField
  - Options: All, quality, delivery, missing_item, wrong_item, overcharge
  - Acceptance: Dispute filtering uses dropdown, not free text

- [ ] Task 4.4: Pagination on orders list
  - File: `apps/admin_app/lib/screens/orders_screen.dart`
  - Add `.range(offset, offset + pageSize)` to Supabase query
  - Add "Load More" button or infinite scroll
  - Acceptance: Orders list loads in pages of 50

- [ ] Task 4.5: Courier assignment shows distance info
  - File: `apps/admin_app/lib/screens/orders_screen.dart`
  - Show each courier's distance from the restaurant in assignment dialog
  - Use Haversine formula with courier's last_lat/last_lng
  - Acceptance: Admin sees "X.X km" next to each courier option

---

## Phase 5: Previously Deferred Items (3 tasks)

- [ ] Task 5.1: FCM push notifications for partner app
  - Files: `apps/partner_app/lib/main.dart`, new `apps/partner_app/lib/fcm_service.dart`
  - Add `firebase_messaging` package to pubspec.yaml
  - Create FCM service: request permission, get token, save to profiles table
  - Handle foreground notifications with `onMessage` stream
  - Handle background via `onBackgroundMessage` handler
  - Show local notification for new orders when app is backgrounded
  - Acceptance: Partner receives push notification when new order arrives

- [ ] Task 5.2: Onboarding/welcome screens for customer app
  - Files: new `apps/customer_app/lib/screens/onboarding_screen.dart`, `apps/customer_app/lib/app_router.dart`
  - Create 3-slide PageView: Welcome, How It Works, Get Started
  - Check SharedPreferences `onboarding_complete` on app start
  - Redirect to onboarding if first launch, then to home
  - Skip button on each slide
  - Add translation keys for slide titles/descriptions
  - Acceptance: First-time users see onboarding, not shown again

- [ ] Task 5.3: Contact courier/restaurant during delivery
  - File: `apps/customer_app/lib/screens/order_track_screen.dart`
  - Add "Call Restaurant" button (always visible) using `url_launcher` tel: scheme
  - Add "Call Courier" button (visible when courier assigned)
  - Get phone numbers from restaurant.phone and courier profile
  - Acceptance: Customer can call restaurant or courier from tracking screen

---

## Phase 6: Verification

- [ ] Task 6.1: Run flutter analyze on all apps — 0 issues
