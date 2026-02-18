# TRACK-002: Visual Beauty — Wolt-Caliber UI Polish

## Goal

Make the customer app visually stunning. Move from "functional but plain" to "premium consumer product" — the level of Wolt, Uber Eats, or DoorDash. Every screen should feel polished, cohesive, and delightful.

## Context

- Customer app only (primary user-facing product)
- Material 3 + Heebo/Assistant fonts + green theme — **keep the design system, enhance it**
- Hebrew RTL throughout
- No backend changes — pure Flutter UI work
- TRACK-001 already added functionality (skeletons, pull-to-refresh, favorites, sticky tabs)

## Current Visual State (from code analysis)

| Element | Current State | Gap |
|---------|--------------|-----|
| Home app bar | "Delivery" title + gift icon + location text | Generic, no personality |
| Category chips | Emoji + text in `FilterChip` | Flat, text-only, no visual impact |
| Restaurant card | 140px image + flat card | Good structure, needs more visual punch |
| Menu item cards | 96px thumbnail + text list | Too dense, not appetizing |
| Entrance animations | None | Content appears instantly (jarring) |
| Gradients | None anywhere | Flat surfaces, no depth |
| Home screen top | Just a title bar | Missing greeting / hero moment |
| Bottom navigation | Standard NavigationBar | Fine but generic |
| Empty states | Icon + text | Functional but bland |

## Requirements

### V1 — Home Screen Hero Section
**Current**: App bar with "Delivery" title + location row
**Target**: Warm greeting section:
- "שלום, [שם] 👋" headline (Heebo Bold 24)
- Location pill below (map pin icon + address text in a rounded chip)
- Subtle gradient background on top section (green 10% opacity to transparent)
- No separate app bar — integrate into a `SliverAppBar` with gradient

### V2 — Category Chips Visual Upgrade
**Current**: Emoji + text `FilterChip` in a horizontal scroll
**Target**: Visual category tiles:
- Each chip: colored icon + label, pill shape with category-specific accent color
- Height: 40px, min-width: 80px, rounded pill with elevation shadow
- Selected state: filled primary color with white text + gentle scale animation
- Categories: define color per category (burger=orange, pizza=red, sushi=blue, coffee=brown, all=green)
- Add smooth selection animation (AnimatedContainer scale 0.95 → 1.0)

### V3 — Restaurant Card Visual Upgrade
**Current**: `RestaurantCard` in delivery_ui — image 140px + basic info row
**Target**: Premium card design:
- Image height: 168px (from 140)
- **Gradient overlay** on image bottom: transparent → black 60% → with restaurant name + rating on top of image (not below)
- Card elevation: `elevation: 2` with subtle shadow (`boxShadow`)
- Delivery time badge: green pill on image top-right (`PositionedDirectional`)
- Closed state: 50% opacity overlay with "סגור" text
- Remove the separate text row below image for name/rating (move to gradient overlay)
- Keep the existing delivery fee + category below the image

### V4 — Menu Item Card Enhancement
**Current**: Row with 96×96 image + name/price text
**Target**: More premium item card:
- Item image: 88×88 rounded (radius 12) — keep compact but improve border-radius
- Subtle divider between items instead of full card background
- Price displayed in primary green color (bold)
- "הכי נמכר" badge: yellow/amber pill (`statusChip` style)
- Add-to-cart button: circular `+` button (48dp, green filled) on the right — more app-like
- Out-of-stock: desaturated image + "אזל" text overlay

### V5 — Entrance Animations (Staggered Fade-In)
**Target**: When home screen loads, restaurant cards fade in + slide up in staggered order:
- Each card animates with `FadeTransition` + `SlideTransition`
- Stagger delay: `index * 50ms`
- Duration: 400ms, `Curves.easeOutCubic`
- Category chips: single fade-in (not staggered)
- Only animates on first load (not after pull-to-refresh)

### V6 — Empty State Visual Upgrade
**Current**: `EmptyState` widget with icon + title + subtitle
**Target**: More illustrative empty states:
- Home (no restaurants): Food illustration (use `Icons.restaurant_menu` with large size 80 + colored container)
- Orders (no history): Clock illustration with warm message
- Each empty state: gradient icon container (circle with category gradient fill) + bold title + lighter subtitle

### V7 — Design Tokens Enhancement
**Current**: Spacing, radius, shadow defined in `design_tokens.dart`
**Target**: Add to design tokens:
- `cardElevation`: 2.0
- `imageOverlayGradient`: LinearGradient (transparent → Colors.black.withOpacity(0.65))
- `restaurantCardImageHeight`: 168.0 (was 140.0)
- `categoryChipHeight`: 40.0
- Category color map (static const Map<String, Color>)

### V8 — Micro-interactions: Cart Button
**Current**: Cart banner at bottom of home screen (colored container)
**Target**: Floating action area:
- Keep the cart banner but add a subtle bounce animation when items are added (`TweenAnimationBuilder` scale 1.0 → 1.05 → 1.0, 200ms)
- Add item-count badge with `AnimatedSwitcher` for count changes

## Out of Scope

- No new features (functional changes)
- No backend/Supabase changes
- No partner/courier/admin app changes
- No font changes (keep Heebo/Assistant)
- No color scheme changes (keep green primary)

## Success Criteria

1. `flutter analyze apps/customer_app` → 0 issues
2. `flutter analyze packages/delivery_ui` → 0 issues
3. Home screen has greeting with user name
4. Category chips have icon + color + animation
5. Restaurant cards show name/rating in image gradient overlay
6. Menu items have green price + improved layout
7. Home screen cards stagger-animate on first load
8. Empty states have styled icon containers
9. All RTL conventions maintained
10. No regressions (all TRACK-001 features still work)
