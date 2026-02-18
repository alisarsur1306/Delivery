# TRACK-001: Wolt-Like Polish & Feature Completeness

## Goal

Bring all 4 Flutter apps to production-quality Wolt-like standards. The platform is ~70% feature-complete; this track closes the remaining UX and functionality gaps to deliver a polished, consumer-grade delivery experience.

## Context

- **Stack**: Flutter monorepo (customer, partner, courier, admin) + Supabase (no backend server)
- **State mgmt**: Riverpod 3.x | **Nav**: GoRouter | **UI**: Material 3, Hebrew RTL
- **Existing strengths**: Real-time order streaming, live courier map, full checkout flow with edge functions, modifier system

## Current Gaps (from code analysis)

### Customer App (highest priority — user-facing)

| Area | Issue |
|------|-------|
| Skeleton loaders | Only home + menu have them; cart, orders, loyalty, profile screens show blank during load |
| Pull-to-refresh | Only home has `RefreshIndicator`; orders, loyalty, profile, menu screens have none |
| Error states | orders, loyalty, profile show error text but no retry button |
| Favorites | "Favorites" = order history approximation; no explicit favorite toggle UI or DB storage |
| Home screen | No promotional banner slot; category chips use text only (Wolt uses image tiles) |
| Menu screen | No sticky category tab bar as user scrolls (Wolt signature feature) |
| Order track | ETA countdown timer doesn't tick in real-time (static from Edge Function) |
| Accessibility | Quantity +/- buttons in cart lack `semanticLabel` |

### Partner App
| Area | Issue |
|------|-------|
| Orders screen | No skeleton loader when loading initial orders |
| Menu editor | Delete confirmation dialog missing for menu groups |
| Settings | "My Restaurant" default name is a placeholder — should guide partner to fill real name |

### Courier App
| Area | Issue |
|------|-------|
| Available screen | No skeleton loader during order load |
| Active delivery | ETA section lacks live countdown (static) |

### Admin App
| Area | Issue |
|------|-------|
| Dashboard | `admin_dashboard_stats` RPC error shows zeros silently; needs error indicator |
| Orders screen | No skeleton loader for initial load |

### All Apps
- `flutter analyze` must show 0 issues (verify and fix any lint warnings)
- RTL: audit all screens for any remaining absolute `Left`/`Right` (replace with `Directional`)

## Requirements

### R1 — Customer App: Universal Skeleton Loaders
Add `LoadingSkeleton`/shimmer placeholders to:
- `cart_screen.dart` — while ETA and address load on init
- `orders_screen.dart` — while order history loads
- `loyalty_screen.dart` — while loyalty account loads
- `profile_screen.dart` — while profile loads

Use the existing `loading_skeleton.dart` widget from `delivery_ui` (extend with `OrderCardSkeleton`, `ProfileSkeleton` as needed).

### R2 — Customer App: Universal Pull-to-Refresh
Add `RefreshIndicator` (wrapping the scroll view) to:
- `restaurant_menu_screen.dart`
- `orders_screen.dart`
- `loyalty_screen.dart`
- `profile_screen.dart`

Each refresh must call `ref.invalidate()` on the relevant provider(s).

### R3 — Customer App: Error Retry Consistency
All screens that show an error state must show an `ErrorRetryState` widget (from `delivery_ui`) with a retry callback, not just text. Fix:
- `orders_screen.dart`
- `loyalty_screen.dart`
- `profile_screen.dart`

### R4 — Customer App: True Favorites Feature
**UI**: Add a heart icon button overlay on `RestaurantCard` in home screen (and on restaurant header in menu screen).
**DB**: `profiles` table already has no favorites column — add `favorite_restaurant_ids` as `uuid[]` column via migration.
**Provider**: `favoritesProvider` — reads/writes to `profiles.favorite_restaurant_ids`.
**Behavior**: Toggle saves immediately to Supabase; home screen sorts favorites first (already does this but uses order history — switch to real favorites).
**Migration**: `supabase/migrations/20260220000008_favorites.sql`

### R5 — Customer App: Sticky Menu Category Navigation
In `restaurant_menu_screen.dart`, add a sticky category tab bar that:
- Shows all `MenuGroup` names as horizontal tabs at top
- Animates scroll to the matching group section when a tab is tapped
- Highlights the active tab as user scrolls through groups
- Implementation: Use `ScrollController` + `GlobalKey` per section, or `slivers` approach

### R6 — Customer App: Live ETA Countdown
In `order_track_screen.dart`, make the ETA countdown tick every minute:
- Use a `Timer.periodic` that decrements the displayed minutes
- Stop when order reaches `DELIVERED`/`CANCELLED`/`REJECTED`
- Display format: "הגעה בעוד X דקות"

### R7 — Partner App: Skeleton + Delete Confirmation
- Add skeleton loader to `orders_screen.dart` (partner) during initial load
- Add `ConfirmDialog` before deleting a menu group in `menu_editor_screen.dart`

### R8 — Courier App: Skeleton Loader
- Add skeleton to `available_screen.dart` while orders load

### R9 — Admin App: Error Indicator on Dashboard
- When `admin_dashboard_stats()` RPC fails, show a visible error banner instead of silently showing zeros

### R10 — All Apps: Zero Lint Issues
- Run `flutter analyze` on all 4 apps + `delivery_ui` package
- Fix all warnings/errors found
- Pay special attention to: `context.mounted`, curly braces, `initialValue`, directional padding

## Out of Scope

- Push notifications (separate track)
- Payment flow changes
- New Edge Functions
- Courier earnings/wallet
- Admin analytics reports
- Two-factor authentication
- i18n changes

## Success Criteria

1. `flutter analyze apps/customer_app` → 0 issues
2. `flutter analyze apps/partner_app` → 0 issues
3. `flutter analyze apps/courier_app` → 0 issues
4. `flutter analyze apps/admin_app` → 0 issues
5. `flutter analyze packages/delivery_ui` → 0 issues
6. All 4 screens in customer app show shimmer while loading (not blank)
7. All customer app screens have pull-to-refresh
8. Error states show retry buttons (not just text)
9. Favorites toggle visible on restaurant cards
10. Menu screen has sticky category tab navigation
11. ETA countdown ticks live on order track screen
12. Migration file created for favorites column
