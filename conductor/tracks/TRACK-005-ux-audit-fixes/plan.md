# TRACK-005: UX Audit — Critical & High Priority Fixes

## Spec
Implement all Critical and High priority findings from the comprehensive UX audit across all 4 apps (customer, partner, courier, admin) and the shared design system (delivery_ui, delivery_common).

---

## Phase 1: Design System & Quick Wins (delivery_ui + delivery_common) <!-- 719431b -->

- [x] Task 1.1: Fix SnackBar display duration (300ms → 4s) <!-- 719431b -->
- [x] Task 1.2: Fix favorite button touch target (36dp → 48dp) <!-- 719431b -->
- [x] Task 1.3: Fix ETA badge hardcoded light-mode color <!-- 719431b -->
- [x] Task 1.4: Replace hardcoded Hebrew "סגור" with translation key <!-- 719431b -->
- [x] Task 1.5: Add new translation keys for admin form labels <!-- 719431b -->
- [x] Task 1.6: Add new translation keys for auth flow <!-- 719431b -->
- [x] Task 1.7: Fix ErrorRetryState EdgeInsets → EdgeInsetsDirectional <!-- 719431b -->
- [x] Task 1.8: Fix SearchBarCustom double-fire on clear <!-- 719431b -->

---

## Phase 2: Customer App <!-- e8cf8c5 -->

- [x] Task 2.1: Add ShellRoute with persistent BottomNavigationBar <!-- e8cf8c5 -->
- [x] Task 2.2: Add "Forgot Password" to auth screen <!-- e8cf8c5 -->
- [x] Task 2.3: Add email validation to auth screen <!-- e8cf8c5 -->
- [x] Task 2.4: Add CTA to empty cart state <!-- e8cf8c5 -->
- [x] Task 2.5: Disable checkout button until delivery fee loads <!-- e8cf8c5 -->
- [x] Task 2.6: Pre-select default saved address in checkout <!-- e8cf8c5 -->
- [x] Task 2.7: Add cancel order button to tracking screen <!-- e8cf8c5 -->
- [x] Task 2.8: Add loyalty program explanation section <!-- e8cf8c5 -->
- [x] Task 2.9: Fix category chips accessibility (GestureDetector → ChoiceChip) <!-- e8cf8c5 -->
- [x] Task 2.10: Make cart banner more prominent (floating bottom bar) <!-- e8cf8c5 -->

---

## Phase 3: Partner App <!-- f1e9c30 -->

- [x] Task 3.1: Add order count badges to KDS tabs <!-- f1e9c30 -->
- [x] Task 3.2: Add elapsed-time indicator per order card <!-- f1e9c30 -->
- [x] Task 3.3: Filter realtime subscription by restaurant_id <!-- f1e9c30 -->
- [x] Task 3.4: Improve new-order alert (louder sound + visual banner) <!-- f1e9c30 -->
- [x] Task 3.5: Add "Add Item" fields: description and category display <!-- f1e9c30 -->
- [x] Task 3.6: Add printer test button and status indicator <!-- f1e9c30 -->
- [x] Task 3.7: Add logout confirmation dialog <!-- f1e9c30 -->
- [x] Task 3.8: Make restaurant details editable in settings <!-- f1e9c30 -->

---

## Phase 4: Courier App <!-- 6bc7e1f -->

- [x] Task 4.1: Move online/offline toggle to home screen <!-- 6bc7e1f -->
- [x] Task 4.2: Add distance info to available order cards <!-- 6bc7e1f -->
- [x] Task 4.3: Enlarge navigation and status buttons <!-- 6bc7e1f -->
- [x] Task 4.4: Queue status updates when offline <!-- 6bc7e1f -->
- [x] Task 4.5: Add connectivity indicator to all screens <!-- 6bc7e1f -->
- [x] Task 4.6: Make cash payment orders visually prominent <!-- 6bc7e1f -->

---

## Phase 5: Admin App <!-- 5b90f51 -->

- [x] Task 5.1: Fix all incorrect translation keys in form labels <!-- 5b90f51 -->
- [x] Task 5.2: Add error handling to dispute resolution <!-- 5b90f51 -->
- [x] Task 5.3: Remove raw exception messages from user-facing SnackBars <!-- 5b90f51 -->
- [x] Task 5.4: Fix Select All and Checkbox semantic labels <!-- 5b90f51 -->
- [x] Task 5.5: Add order creation timestamp to list items <!-- 5b90f51 -->
- [x] Task 5.6: Add courier assignment confirmation dialog <!-- 5b90f51 -->
- [x] Task 5.7: Add persistent bottom navigation <!-- 5b90f51 -->

---

## Phase 6: Verification

- [x] Task 6.1: Run flutter analyze on all apps — 0 issues
  - customer_app: No issues found!
  - partner_app: No issues found!
  - courier_app: No issues found!
  - admin_app: No issues found!
  - delivery_ui: No issues found!

---

## Execution Evaluation Report (Round 1)

**Date**: 2026-02-18
**Verdict**: FAIL — 4 issues in Phase 2 (Customer App)

Issues: Task 2.5 (checkout button not gated by ETA), Task 2.7 (cancel order missing), Task 2.8 (loyalty explanation missing), Task 2.9 (GestureDetector instead of ChoiceChip).

---

## Fix Phase (Round 1) <!-- c69c81f -->

- [x] Fix 2.5: Disable checkout button until `_etaLoaded` for delivery orders <!-- c69c81f -->
- [x] Fix 2.7: Add cancel order button with confirmation dialog (CREATED/CONFIRMED) <!-- c69c81f -->
- [x] Fix 2.8: Add "How it works" ExpansionTile + remove duplicate logout/accessibility <!-- c69c81f -->
- [x] Fix 2.9: Replace GestureDetector+AnimatedContainer with ChoiceChip <!-- c69c81f -->

Verification: `flutter analyze apps/customer_app` — No issues found!

---

## Re-evaluation Report (Round 2)

**Date**: 2026-02-18

### Fix Verification
| Task | Status | Notes |
|------|--------|-------|
| 2.5 | PASS | `_buildStickyCheckout` computes `disabled = _loading \|\| (isDelivery && !_etaLoaded)` and passes `onPressed: disabled ? null : _checkout`. When disabled for ETA loading, label shows `_t.tr('ui.calculating')`. |
| 2.7 | PASS | `OutlinedButton.icon` rendered when `o.status == 'CREATED' \|\| o.status == 'CONFIRMED'`. `_cancelOrder` shows `showConfirmDialog`, updates status to `CANCELLED` via Supabase, has full `try/catch` with `debugPrint` and error SnackBar. |
| 2.8 | PASS | `ExpansionTile` with `title: Text(_t.tr('ui.howLoyaltyWorks'))` present inside a `Card`. No duplicate accessibility statement or logout `ListTile` found anywhere in the file. |
| 2.9 | PASS | `_buildCategoryChips` uses `ChoiceChip` with `showCheckmark: false`. Selected color is `DesignTokens.categoryColors[key] ?? scheme.primary`; label is white when selected, category color when unselected; unselected background is transparent with a colored border — matching prior design intent. |

### Verdict: PASS
