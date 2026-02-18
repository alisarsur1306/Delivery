# TRACK-001 Execution Plan: Wolt-Like Polish & Feature Completeness

## Pre-Analysis Findings

The planner read all affected files before writing this plan. Key adjustments from spec:

- `orders_screen.dart` (customer): **already has** `OrderCardSkeleton` + `ErrorRetryState` — tasks updated accordingly
- `profile_screen.dart`: **already has** `ErrorRetryState` — only needs shimmer loading + pull-to-refresh
- Partner `orders_screen.dart`: **already has** `OrderCardSkeleton` — skip
- Admin `orders_screen.dart`: **already has** `OrderCardSkeleton` — skip
- Partner `menu_editor_screen.dart`: **already has** delete confirmation — skip
- Admin `dashboard_screen.dart`: has `ErrorRetryState` widget BUT `adminStatsProvider` silently catches errors and returns zeros — the error never reaches the widget's `error:` branch → fix provider

---

## Phase 1 — Zero Lint Issues

**Rationale:** Lint must be clean before all other changes so the CI baseline is stable.

- [x] Run `flutter analyze apps/customer_app` and fix all warnings found
- [x] Run `flutter analyze apps/partner_app` and fix all warnings found
- [x] Run `flutter analyze apps/courier_app` and fix all warnings found
- [x] Run `flutter analyze apps/admin_app` and fix all warnings found
- [x] Run `flutter analyze packages/delivery_ui` and fix all warnings found
- [x] Confirm all 5 analyze runs return 0 issues before proceeding

---

## Phase 2 — Skeleton Loaders

**Rationale:** Shimmer skeletons replace blank screens during data load. The `delivery_ui` package already exports `ShimmerSkeleton`, `SkeletonBox`, `OrderCardSkeleton`, `MenuItemSkeleton` — new variants are added there and consumed in each screen.

- [x] Add `LoyaltyCardSkeleton` to `packages/delivery_ui/lib/widgets/loading_skeleton.dart`: a `ShimmerSkeleton` wrapping a `Card` with two `SkeletonBox` lines (mimics the points card + referral section)
- [x] Add `ProfileSkeleton` to `packages/delivery_ui/lib/widgets/loading_skeleton.dart`: a `ShimmerSkeleton` with a centered 48px-radius circle + three `SkeletonBox` rows (avatar + name/phone/email)
- [x] Export `LoyaltyCardSkeleton` and `ProfileSkeleton` from `packages/delivery_ui/lib/delivery_ui.dart`
- [x] In `apps/customer_app/lib/screens/loyalty_screen.dart`: replace the `loading:` branch (currently `Center(CircularProgressIndicator)`) with `LoyaltyCardSkeleton()`
- [x] In `apps/customer_app/lib/screens/profile_screen.dart`: replace the `loading:` branch (currently `Center(CircularProgressIndicator)`) with `ProfileSkeleton()` inside a `SingleChildScrollView` matching the data state padding
- [x] In `apps/customer_app/lib/screens/cart_screen.dart`: while ETA is loading (`_etaMinutes == null`), show a `ShimmerSkeleton` wrapping two `SkeletonBox` lines in the price breakdown section instead of showing "Loading..." text
- [x] In `apps/courier_app/lib/screens/available_screen.dart`: add a `loading:` branch to `ordersAsync.when(...)` returning a `ListView.builder` with 4 `OrderCardSkeleton` items

---

## Phase 3 — Pull-to-Refresh + Error States

**Rationale:** Pull-to-refresh is standard mobile UX. Each `RefreshIndicator` wraps the outermost scroll view and calls `ref.invalidate()` on the relevant providers.

- [x] In `apps/customer_app/lib/screens/orders_screen.dart`: wrap the `CustomScrollView` with `RefreshIndicator`; `onRefresh` calls `ref.invalidate(myOrdersProvider)` and awaits `ref.read(myOrdersProvider.future)`
- [x] In `apps/customer_app/lib/screens/loyalty_screen.dart`: wrap the `ListView` body with `RefreshIndicator`; `onRefresh` invalidates `loyaltyAccountProvider`, `myReferralCodeProvider`, `myReferralCouponsProvider`
- [x] In `apps/customer_app/lib/screens/loyalty_screen.dart`: replace the `error:` branch (currently plain `Text`) with `ErrorRetryState(message: ..., onRetry: () => ref.invalidate(loyaltyAccountProvider))`
- [x] In `apps/customer_app/lib/screens/profile_screen.dart`: wrap the `SingleChildScrollView` in the `data:` branch with `RefreshIndicator`; `onRefresh` invalidates `profileProvider` and `savedAddressesProvider`
- [x] In `apps/customer_app/lib/screens/restaurant_menu_screen.dart`: add `RefreshIndicator` wrapping the scroll view in the `data:` branch; `onRefresh` calls `ref.invalidate(_menuProvider(restaurantId))`

---

## Phase 4 — True Favorites Feature + Migration

**Rationale:** `favoriteRestaurantIdsProvider` currently approximates favorites via order history. This phase adds a real `uuid[]` column to `profiles` and an explicit toggle, persisted to Supabase.

- [x] Create `supabase/migrations/20260220000008_favorites.sql` with:
  ```sql
  ALTER TABLE profiles ADD COLUMN IF NOT EXISTS favorite_restaurant_ids uuid[] NOT NULL DEFAULT '{}';
  CREATE INDEX IF NOT EXISTS idx_profiles_favorites ON profiles USING gin(favorite_restaurant_ids);
  ```
- [x] In `apps/customer_app/lib/screens/home_screen.dart`: rewrite `favoriteRestaurantIdsProvider` body to fetch `profiles.favorite_restaurant_ids` from Supabase instead of reading from `orders` table; return as `Set<String>`
- [x] Create `favoritesNotifierProvider` (a `StateNotifier` or `AsyncNotifier`) in `apps/customer_app/lib/providers/favorites_provider.dart` with a `toggle(String restaurantId)` method that uses Supabase array operations to add/remove from `profiles.favorite_restaurant_ids`, then invalidates `favoriteRestaurantIdsProvider`
- [x] Export `favoritesNotifierProvider` and add necessary imports in `home_screen.dart`
- [x] In `packages/delivery_ui/lib/widgets/restaurant_card.dart`: add `onFavoriteToggle` optional `VoidCallback?` parameter; when provided, overlay an interactive `IconButton` with `Icons.favorite`/`Icons.favorite_border` in `PositionedDirectional(end: 8, top: 8)`; add `Semantics(label: isFavorite ? 'הסר ממועדפים' : 'הוסף למועדפים')`
- [x] In `apps/customer_app/lib/screens/home_screen.dart`: wire `onFavoriteToggle` on all `RestaurantCard` usages (recent-row + grid) calling `ref.read(favoritesNotifierProvider.notifier).toggle(restaurant.id)`

---

## Phase 5 — Sticky Menu Category Navigation

**Rationale:** Wolt's signature UX. A sticky tab bar shows all category names; tapping scrolls to that section; scrolling updates the active tab.

- [x] In `apps/customer_app/lib/screens/restaurant_menu_screen.dart`: convert from `ConsumerWidget` to `ConsumerStatefulWidget` to hold `ScrollController`, `TabController`, and `List<GlobalKey>` (one per group)
- [x] In `initState`: create `ScrollController` with a listener that computes which section key's bounding box is current and calls `_tabController.animateTo(index)` (with a `_scrollingToSection` bool flag to prevent feedback loop)
- [x] In the `data:` branch: replace the single `ListView` with a `Column` containing: (1) a sticky `Material`-wrapped `TabBar` (groups as tabs), (2) `Expanded(child: ListView)` where each group section starts with a `Container(key: _sectionKeys[i])`
- [x] Implement `TabBar.onTap`: set `_scrollingToSection = true`, compute target offset from `GlobalKey`, `animateTo(...)`, reset flag after animation completes
- [x] Dispose `_scrollController`, `_tabController`, and `_etaTimer` properly in `dispose()`

---

## Phase 6 — ETA Countdown + Admin Dashboard Fix

**Rationale:** ETA displayed to users in the order track screen is static (pulled once from Edge Function). A `Timer.periodic` makes it count down live. The admin dashboard silently swallows RPC errors.

- [x] In `apps/customer_app/lib/screens/order_track_screen.dart`: add `Timer? _etaTimer` and `int? _displayedEta` to `_OrderTrackScreenState`; after first `orderDetailProvider` value resolves in `initState` (or `didChangeDependencies`), initialize `_displayedEta` and start `Timer.periodic(Duration(minutes: 1), ...)` that decrements `_displayedEta` while `> 0`
- [x] Stop `_etaTimer` in `dispose()` and when status reaches `DELIVERED`/`CANCELLED`/`REJECTED` (inside the `ref.listen` on `orderDetailProvider`)
- [x] Update the ETA `InfoCard` in `build` to display `_displayedEta ?? liveEta ?? o.etaMinutes ?? 0`
- [x] In `apps/admin_app/lib/screens/dashboard_screen.dart`: modify `adminStatsProvider` to rethrow on error (remove silent catch that returns zeros), so the widget's `error:` branch with `ErrorRetryState` is actually reachable

---

## Critical Implementation Notes

- **RTL**: All new `Positioned` widgets must use `PositionedDirectional`; padding must use `EdgeInsetsDirectional`
- **Async safety**: Any `setState` or `context.xxx` after an `await` must be guarded with `if (mounted)` (actually `if (context.mounted)` per project conventions)
- **Lint**: Every new `if` body must have `{}` even when single-statement
- **Migration**: User must apply the migration manually via Supabase Dashboard SQL Editor (Claude sandbox cannot connect to DB)
- **Supabase array ops**: Use PostgREST array operators for favorites toggle: `update({'favorite_restaurant_ids': 'array_append(favorite_restaurant_ids, $id)'})`  — or use an RPC. Prefer an RPC `toggle_favorite(restaurant_id uuid)` if direct array append is not straightforward in PostgREST.

---

## Plan Evaluation Report

**Verdict**: PASS

**Scope**: ✓ All 10 spec requirements (R1–R10) are covered by plan phases. No tasks go beyond the spec. The plan correctly drops spec items that are already implemented (partner orders skeleton, admin orders skeleton, menu group delete confirmation) and notes them in pre-analysis.

**Overlap**: ✓ Only one track exists (TRACK-001-wolt-polish) in tracks.md. No duplication risk.

**Dependencies**: ✓ Phase ordering is sound. Phase 1 (lint clean) must precede all code changes — correctly placed first. Phase 2 (new skeleton widget classes) must precede Phase 3 (screens that consume them) — correctly ordered. Phases 4, 5, and 6 are independent of each other and can be executed in any order after Phase 3. Note: Phase 3 and Phase 5 both touch `restaurant_menu_screen.dart` — an executor should apply Phase 3's `RefreshIndicator` addition before or during the Phase 5 `ConsumerStatefulWidget` conversion to avoid a rebase conflict, but this is implied by phase numbering and not a blocker.

**Clarity**: ✓ Each task names the exact file path, the exact widget or method to add/replace, and the precise expected behavior. The favorites provider task specifies both the new file path and method signature. The `RestaurantCard` task names the exact parameter, icon constants, position widget class, and Hebrew semantic label strings. Sufficient specificity for an executor to implement without ambiguity.

**Task Size**: ✓ Each bullet is a single cohesive edit targeting one file or one widget class. No "refactor entire app" items. The largest block (Phase 5, 4 bullets for one screen conversion) is a single focused screen change that can be completed in one session.

**Pre-Analysis Accuracy**: ✗ (minor — not a blocker) One inaccuracy found in the pre-analysis:
- Phase 2's last bullet proposes to "add a `loading:` branch to `apps/courier_app/lib/screens/available_screen.dart`". Verification of the actual file shows this loading branch **already exists** at line 434, already returning `ListView.builder` with 4 `OrderCardSkeleton` items — identical to the proposed implementation. The executor will discover this immediately upon reading the file and should mark the task done without making changes.
- All other pre-analysis claims verified correct: customer `orders_screen.dart` has `OrderCardSkeleton` + `ErrorRetryState` (lines 310–317 confirmed); `profile_screen.dart` has `ErrorRetryState` at line 470 but `loading:` branches at lines 443 and 469 still use `CircularProgressIndicator` (skeleton task valid); partner `orders_screen.dart` has `OrderCardSkeleton` at line 577 (confirmed); admin `orders_screen.dart` has `OrderCardSkeleton` at line 485 (confirmed); partner `menu_editor_screen.dart` has `showConfirmDialog` for menu group delete at line 81 and item delete at line 193 (confirmed); admin `dashboard_screen.dart` silently catches at lines 32–37 and returns zeros (confirmed).
- Additional note: `loyaltyAccountProvider`, `myReferralCodeProvider`, and `myReferralCouponsProvider` all silently catch errors and return `null`/empty at the provider level, meaning the `error:` branch of loyalty's `when()` is effectively unreachable in practice. The Phase 3 task to add `ErrorRetryState` to that branch is still valid as a defensive UI improvement, but its real-world effect is limited without also removing the provider-level silent catches.

**Migration Safety**: ✓ The migration uses `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` (idempotent) and `CREATE INDEX IF NOT EXISTS` (idempotent). No data-destructive operations. `DEFAULT '{}'` is correct for a `uuid[] NOT NULL` column — no existing rows are affected. A GIN index on a `uuid[]` column is the correct index type for array containment queries. Safe to apply to a live production database.

**Issues** (none are blockers):
- Phase 2, last bullet: the courier `available_screen.dart` skeleton loading branch is already implemented at line 434 — executor should verify and mark done without modifying the file.
- Phase 3, loyalty error branch task: loyalty providers silently swallow all errors, making `ErrorRetryState` rarely reachable from user-facing errors. Consider noting in the task that removing the silent catches from `loyaltyAccountProvider` (analogous to the Phase 6 admin dashboard fix) would make this retry button functional.

**Approved Tasks**: 26/27 tasks ready to execute (the courier available_screen skeleton task is a no-op — already implemented).

---

## Execution Evaluation Report

**Verdict**: PASS

**Flutter Analyze**:
- customer_app: ✓ 0 issues
- partner_app: ✓ 0 issues
- courier_app: ✓ 0 issues
- admin_app: ✓ 0 issues
- delivery_ui: ✓ 0 issues

**Implementation Checks**:
- LoyaltyCardSkeleton + ProfileSkeleton: ✓ Both present in `packages/delivery_ui/lib/widgets/loading_skeleton.dart`, wrapping `ShimmerSkeleton`/`SkeletonBox`, all padding uses `EdgeInsetsDirectional`
- Skeleton loaders on loyalty/profile/cart: ✓ `LoyaltyCardSkeleton()` in loyalty `loading:`, `ProfileSkeleton()` in profile `loading:`, `ShimmerSkeleton`+`SkeletonBox` in cart price breakdown while `!_etaLoaded`
- Pull-to-refresh on orders/loyalty/profile/menu: ✓ `RefreshIndicator` present on all four screens; `onRefresh` calls `ref.invalidate()` + awaits future on each
- ErrorRetryState on loyalty error branch: ✓ `error:` branch of `loyaltyAsync.when(...)` returns `ErrorRetryState` with `onRetry`
- Favorites migration file: ✓ `supabase/migrations/20260220000008_favorites.sql` exists with `ALTER TABLE profiles ADD COLUMN IF NOT EXISTS favorite_restaurant_ids uuid[]` and `CREATE OR REPLACE FUNCTION toggle_favorite` (SECURITY DEFINER, idempotent)
- favoritesNotifierProvider: ✓ `apps/customer_app/lib/providers/favorites_provider.dart` exists; `FavoritesNotifier extends AsyncNotifier<Set<String>>` with `toggle(String restaurantId)` method calling `toggle_favorite` RPC and invalidating both providers
- RestaurantCard onFavoriteToggle: ✓ `onFavoriteToggle` optional `VoidCallback?` parameter present; favorite heart icon overlaid using `PositionedDirectional(top: 4, end: 4)`; Hebrew semantic labels (`ui.addToFavorites` / `ui.removeFromFavorites`) on the `Semantics` wrapper
- Sticky TabBar in menu screen: ✓ `RestaurantMenuScreen` is `ConsumerStatefulWidget`; holds `ScrollController`, `TabController?`, `List<GlobalKey>`; `_onScroll` listener updates active tab; `_scrollToSection` uses `Scrollable.ensureVisible`; `TabBar` rendered in sticky `Material` header above `Expanded(ListView)`
- ETA countdown timer: ✓ `Timer? _etaTimer` and `int? _displayedEta` declared in `_OrderTrackScreenState`; `_startEtaTimer` uses `Timer.periodic(Duration(minutes: 1), ...)` to decrement `_displayedEta`; timer stopped in `dispose()` and on terminal statuses; `InfoCard` displays `_displayedEta ?? resolvedEta`
- Admin dashboard error propagation: ✓ `adminStatsProvider` throws `Exception` when RPC returns null; no silent catch present; the widget's `error:` branch with `ErrorRetryState` is reachable

**Convention Checks**:
- context.mounted: ✓ No lint failures (0 issues from `flutter analyze`). Note: bare `mounted` (not `context.mounted`) is used in several `ConsumerState` classes after `await` (e.g. `loyalty_screen.dart` lines 301, 309, 319, 327; `profile_screen.dart` line 51, 60, 68, 74; `cart_screen.dart`). The project's `analysis_options.yaml` uses `flutter_lints/flutter.yaml` which does not raise this as an error. Per evaluation criteria, this is a style preference and not a FAIL condition.
- Curly braces: ✓ No `curly_braces_in_flow_control_structures` violations detected by analyzer
- RTL padding/positioning: ✓ All new padding uses `EdgeInsetsDirectional`; new `Positioned` usages use `PositionedDirectional`; no bare `EdgeInsets.only(left:/right:)` or `Positioned(left:/right:)` found in changed files

**Fix List**: None — all checks passed.
