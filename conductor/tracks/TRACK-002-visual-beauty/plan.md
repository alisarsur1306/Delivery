# TRACK-002 Execution Plan: Visual Beauty — Wolt-Caliber UI Polish

## Pre-Analysis Findings

Read all affected files before writing this plan. Key adjustments from spec:

- `RestaurantCard` in `delivery_ui`: currently uses `AspectRatio(compact ? 1 : 4/3)` for image — V3 changes only non-compact mode (list view). All home screen usage passes `compact: true` (grid squares). V3's gradient overlay + name-in-image will apply to non-compact mode, keeping compact unchanged (name still below image in grid). This avoids breaking the grid layout which works well compact.
- **ETA badge position conflict**: Existing ETA badge is at `PositionedDirectional(bottom: 8, start: 8)`. Spec V3 says move it to `top-right` — but heart icon is already at `PositionedDirectional(top: 4, end: 4)`. Plan: ETA badge stays at `top-start` (physically top-right in Hebrew RTL), heart stays at `top-end` (physically top-left in RTL). No conflict.
- **No "delivery fee" row** currently exists in `RestaurantCard` — the spec says "keep delivery fee + category below the image". The card currently shows name + rating + address below in non-compact. Plan: after moving name+rating into the gradient, show only category label below in non-compact (address removed to keep card clean).
- **"Popular" badge** is already implemented but uses `primaryContainer` (green). V4 spec asks for amber — correct change.
- **`HomeScreen`** is currently `ConsumerWidget`. V5 (entrance animations) and V8 (cart bounce) both require `AnimationController` — convert to `ConsumerStatefulWidget` in one task (Phase 4 Task 1), avoiding double-conversion.
- **`profileProvider`** is already importable from `apps/customer_app/lib/providers/profile_provider.dart`. The greeting in V1 needs `profile.fullName` — use `profileProvider` already in scope.
- **"Asian" category** color not specified in spec. Using `Colors.teal` for catAsian (cohesive with the food category palette).
- **TRACK-001 heart icon** compatibility: TRACK-001 added `onFavoriteToggle` overlay + Hebrew semantics in `RestaurantCard`. V3 changes add a gradient overlay; the heart `PositionedDirectional(top:4, end:4)` sits above the gradient and is unaffected. Must verify no regression.
- **V6 `EmptyState`** upgrade: The widget is in `delivery_ui` and used across all 4 apps. The gradient circle icon container must degrade gracefully when no `icon` is provided (the `if (icon != null)` guard already exists).
- **Image `_buildMenuItem`**: price color is `scheme.onSurfaceVariant` — V4 changes this to `scheme.primary`. Out-of-stock currently just disables the `+` button — V4 adds a grey overlay + "אזל" text on the image.
- **Cart banner bounce (V8)**: The `_buildCartBanner` method returns `SizedBox.shrink()` when no active cart. Bounce animation wraps only when cart is active. Track `itemCount` changes via a field in state to detect additions.

---

## Phase 1 — Lint Baseline

**Rationale:** Clean slate before any visual changes. Catch any new warnings introduced since TRACK-001 completion.

- [x] Run `flutter analyze apps/customer_app` — fix any issues found
- [x] Run `flutter analyze packages/delivery_ui` — fix any issues found
- [x] Confirm both return 0 issues before proceeding

---

## Phase 2 — Design Tokens Enhancement (V7)

**Rationale:** All subsequent phases consume these tokens. Define them first so no phase hard-codes values.

- [x] In `packages/delivery_ui/lib/theme/design_tokens.dart`: add the following constants to the `DesignTokens` class:
  ```dart
  // Restaurant card
  static const double cardElevation = 2.0;
  static const double restaurantCardImageHeight = 168.0; // non-compact list view
  static const double categoryChipHeight = 40.0;

  // Gradients (use in ShaderCallback with Alignment, not AlignmentDirectional per convention)
  static LinearGradient get imageOverlayGradient => const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.transparent, Color(0x99000000)], // 0% → 60% black
  );

  // Category colors (key = translation key suffix from home_screen._kCategoryKeys)
  static const Map<String, Color> categoryColors = {
    'catAll': Color(0xFF2E7D32),     // green (primary)
    'catPizza': Color(0xFFC62828),   // red
    'catBurgers': Color(0xFFE65100), // deep orange
    'catAsian': Color(0xFF00695C),   // teal
    'catCoffee': Color(0xFF4E342E),  // brown
    'catSushi': Color(0xFF1565C0),   // blue
  };
  ```
- [x] No new exports needed — `DesignTokens` is already exported from `delivery_ui.dart`

---

## Phase 3 — Restaurant Card Visual Upgrade (V3)

**Rationale:** `RestaurantCard` is the primary visual element of the home screen. Upgrading it to premium Wolt-style is the highest-impact single change.

**Target file**: `packages/delivery_ui/lib/widgets/restaurant_card.dart`

- [x] **Image area (non-compact)**: Replace `AspectRatio(4/3)` with `SizedBox(height: DesignTokens.restaurantCardImageHeight)` (168px) in the non-compact branch. Keep `AspectRatio(1)` for compact.
- [x] **Gradient overlay**: In the image `Stack`, add a `Positioned.fill` child (below the ETA badge and heart icon) with:
  ```dart
  Positioned.fill(
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: DesignTokens.imageOverlayGradient),
    ),
  )
  ```
  Apply only in non-compact mode (`if (!compact)`) so the grid cards are unchanged.
- [x] **Name + rating in gradient** (non-compact only): Add a `PositionedDirectional(bottom: 8, start: 12, end: 12)` inside the `Stack` containing:
  - `Text(restaurant.name)` in `white` with `FontWeight.w700`, `fontSize: 15`, maxLines 1 + ellipsis
  - Rating row below name: `RatingStars` + review count in `white70`, only if `restaurant.rating != null && restaurant.rating! > 0`
- [x] **Remove name/rating/address from below-image row** (non-compact only): In the `Padding` below the image Stack, keep only category text (if `restaurant.category != null`). Remove the name `Text`, rating `Row`, and address `Text` from the non-compact branch. Keep compact's name/rating/address below unchanged.
- [x] **ETA badge repositioned**: Move `PositionedDirectional(bottom: 8, start: 8)` → `PositionedDirectional(top: 8, start: 8)` in non-compact mode. In compact mode leave it at `bottom: 8, start: 8` (small cards, gradient not applied).
- [x] **Closed overlay**: In the image `Stack` (both compact and non-compact), add:
  ```dart
  if (!restaurant.isOpen)
    Positioned.fill(
      child: ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
    ),
  if (!restaurant.isOpen)
    Center(
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
        ),
        child: Text('סגור', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    ),
  ```
  Note: `Semantics` wrapper on the card already includes `isFavorite` label — add `restaurant.isOpen ? '' : ' · סגור'` to `semanticLabel` string.
- [x] **Run `flutter analyze packages/delivery_ui`** — fix any issues before proceeding

---

## Phase 4 — Home Screen: Greeting Hero + Category Chip Upgrade (V1, V2)

**Rationale:** The top section is the first thing users see. The greeting + colored chips add personality and Wolt-caliber polish. Converting `HomeScreen` to `ConsumerStatefulWidget` here (once) enables V5 + V8 in Phase 5.

**Target file**: `apps/customer_app/lib/screens/home_screen.dart`

- [x] **Convert `HomeScreen` to `ConsumerStatefulWidget`**: Change class declaration to `class HomeScreen extends ConsumerStatefulWidget` and create `class _HomeScreenState extends ConsumerState<HomeScreen>`. Move `build` content to the state class. Add `AnimationController? _animController` and `bool _firstLoad = true` fields to `_HomeScreenState` (used in Phase 5). Import `profile_provider.dart`.
- [x] **V1 — Replace `_buildTopBar`**: Replace the current `_buildTopBar` implementation with a gradient hero section:
  - Outer `Container` with `BoxDecoration(gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [scheme.primary.withValues(alpha: 0.10), Colors.transparent]))`
  - Inside: `Row` with greeting text + gift icon button (keep existing gift icon onPressed)
  - Greeting text: `Text('שלום, [שם] 👋', style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold))`
  - User name comes from `ref.watch(profileProvider).value?.fullName ?? 'אורח'` (read from `profileProvider`, fallback to "אורח")
  - Below greeting: location pill — `InkWell` containing `Row([Icon(Icons.location_on, color: primary, size: 16), SizedBox(4), Expanded(Text(address, maxLines: 1, overflow: ellipsis)), Icon(keyboard_arrow_down)])` styled as a rounded pill: `BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(20))`
  - Keep existing `ref.invalidate(deliveryLocationProvider)` onTap behavior
  - All padding uses `EdgeInsetsDirectional`
- [x] **V2 — Replace `_buildCategoryChips`**: Replace the current `FilterChip` row with custom animated pill chips:
  - Each chip is a `GestureDetector` wrapping an `AnimatedContainer` (duration: 200ms) that scales `0.95` when not selected and `1.0` when selected
  - Chip shape: `BoxDecoration(color: isSelected ? categoryColor : Colors.transparent, borderRadius: BorderRadius.circular(20), border: Border.all(color: categoryColor, width: 1.5))`
  - Chip height: `DesignTokens.categoryChipHeight` (40px), min-width 80px (`ConstrainedBox`)
  - Chip content: emoji (14px) + `SizedBox(4)` + label text (12px, bold when selected)
  - Category color: `DesignTokens.categoryColors[key] ?? scheme.primary`
  - Text color: `isSelected ? Colors.white : categoryColor`
  - Replace `FilterChip` `showCheckmark: false` `selectedColor` etc. — remove all `FilterChip` usage
  - `Semantics(label: ..., button: true, selected: isSelected)` wrapper preserved
  - `onTap`: `ref.read(selectedCategoryProvider.notifier).state = key`
- [x] **Run `flutter analyze apps/customer_app`** — fix any issues before proceeding

---

## Phase 5 — Entrance Animations + Cart Banner Bounce (V5, V8)

**Rationale:** Micro-animations add delight without adding complexity. Both use `_HomeScreenState` fields established in Phase 4.

**Target file**: `apps/customer_app/lib/screens/home_screen.dart`

- [x] **V5 — Staggered fade-in setup**: In `_HomeScreenState`:
  - Add `late AnimationController _animController` initialized in `initState` with `vsync: this` (add `SingleTickerProviderStateMixin`)
  - `_animController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..forward()`
  - `_firstLoad = true` flag; set to `false` after `RefreshIndicator.onRefresh` triggers invalidation (pass a callback or use a `bool _refreshTriggered`)
  - Dispose: `_animController.dispose()` in `dispose()`
- [x] **V5 — Animate grid items**: In the `SliverGrid`'s `SliverChildBuilderDelegate`, wrap each `RestaurantCard` with:
  ```dart
  AnimatedBuilder(
    animation: _animController,
    builder: (_, child) {
      final delay = (i * 50).clamp(0, 400);
      final anim = CurvedAnimation(
        parent: _animController,
        curve: Interval(delay / 600, (delay + 400) / 600, curve: Curves.easeOutCubic),
      );
      return FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(anim),
          child: child,
        ),
      );
    },
    child: RestaurantCard(...),  // child is the actual card (not rebuilt per animation tick)
  )
  ```
  Apply only when `_firstLoad` is true — when `_firstLoad` is false (after pull-to-refresh), render cards without animation wrapper.
- [x] **V8 — Cart banner bounce**: Track cart item count changes in state. In `_HomeScreenState`, add `int _lastCartCount = 0`. In `_buildCartBanner`, replace the outer `GestureDetector` with a `TweenAnimationBuilder<double>`:
  ```dart
  TweenAnimationBuilder<double>(
    tween: Tween(begin: 1.0, end: 1.0),
    duration: const Duration(milliseconds: 200),
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
    child: GestureDetector(...existing cart banner...),
  )
  ```
  On each `build`, if `activeCart?.itemCount != _lastCartCount && (activeCart?.itemCount ?? 0) > _lastCartCount`, trigger a `setState(() { _lastCartCount = ...; })` and restart the `TweenAnimationBuilder` tween from `1.05 → 1.0` using a `Key` or `AnimationController` approach. Simplest approach: use a `_cartAnimKey` `UniqueKey` that's regenerated when count increases — swapping keys forces the `TweenAnimationBuilder` to restart. Tween: `1.05 → 1.0`, duration 200ms.
- [x] **Run `flutter analyze apps/customer_app`** — fix any issues before proceeding

---

## Phase 6 — Menu Item Card Enhancement (V4)

**Rationale:** The menu is where purchase decisions are made. Small visual improvements (green price, amber badge, bigger + button, stock overlay) increase perceived quality.

**Target file**: `apps/customer_app/lib/screens/restaurant_menu_screen.dart`

- [x] **Price color → green**: In `_buildMenuItem`, change price `Text` style `color: scheme.onSurfaceVariant` → `color: scheme.primary` (bold primary green). The price is in the `Text(formatPrice(basePrice)...)` line at the `bodySmall` style.
- [x] **Popular badge → amber**: Change `isPopular` badge `Container` `decoration.color` from `scheme.primaryContainer` → `Colors.amber.shade100`; change text `color` from `scheme.onPrimaryContainer` → `Colors.amber.shade900`. Label unchanged (`_t.tr('customer.menu.bestSeller')`).
- [x] **Add-to-cart button → 48dp**: In the `+` `IconButton`, change `minimumSize: const Size(36, 36)` → `const Size(48, 48)`. Change `padding: EdgeInsets.zero` → `EdgeInsets.zero` (keep). The `-` button remains 36dp (style distinction: add is prominent, remove is subtle).
- [x] **Image → 88px**: Change the `SizedBox(width: 96, height: 96)` → `SizedBox(width: 88, height: 88)`. `BorderRadius` stays `DesignTokens.radiusSm` (12px).
- [x] **Out-of-stock overlay**: In the image `ClipRRect` `Stack` (replace the current `SizedBox(96, 96, child: Container(...))` with a `Stack`):
  ```dart
  Stack(
    children: [
      SizedBox(
        width: 88, height: 88,
        child: Container(color: scheme.surfaceContainer, child: imageUrl != null ... : placeholder),
      ),
      if (!isAvailable)
        Positioned.fill(
          child: ColoredBox(color: Colors.black.withValues(alpha: 0.45)),
        ),
      if (!isAvailable)
        Positioned.fill(
          child: Center(
            child: Text(
              _t.tr('customer.menu.outOfStock'),
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ),
    ],
  )
  ```
  Note: The existing image is inside `ClipRRect(borderRadius: BorderRadius.circular(DesignTokens.radiusSm))` — the `Stack` must be inside the `ClipRRect` so the overlay is also clipped to the rounded corners.
- [x] **Run `flutter analyze apps/customer_app`** — fix any issues before proceeding

---

## Phase 7 — Empty State Visual Upgrade (V6)

**Rationale:** Empty states are high-visibility moments. A styled icon container looks premium vs. a plain outline icon.

**Target file**: `packages/delivery_ui/lib/widgets/empty_state.dart`

- [x] **Gradient icon container**: Replace `Icon(icon, size: 64, color: theme.colorScheme.outline)` with:
  ```dart
  Container(
    width: 80,
    height: 80,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          theme.colorScheme.primaryContainer,
          theme.colorScheme.primary.withValues(alpha: 0.6),
        ],
      ),
    ),
    child: Icon(icon, size: 40, color: theme.colorScheme.onPrimaryContainer),
  )
  ```
  Guard with `if (icon != null)` — unchanged from current.
- [x] **Add `SizedBox(height: 16)`** between icon container and title — already present, verify it remains.
- [x] **No export change needed** — `EmptyState` is already exported from `delivery_ui.dart`.
- [x] **Run `flutter analyze packages/delivery_ui`** — fix any issues

---

## Phase 8 — Final Lint + Evaluation

- [x] Run `flutter analyze apps/customer_app` — confirm 0 issues
- [x] Run `flutter analyze packages/delivery_ui` — confirm 0 issues
- [x] Verify success criteria checklist (from spec):
  - [x] 1. `flutter analyze apps/customer_app` → 0 issues
  - [x] 2. `flutter analyze packages/delivery_ui` → 0 issues
  - [x] 3. Home screen shows "שלום, [שם] 👋" greeting with gradient background
  - [x] 4. Category chips show accent color + animation (no plain `FilterChip`)
  - [x] 5. Non-compact `RestaurantCard` shows name + rating in gradient overlay on image
  - [x] 6. Menu item price is primary green; popular badge is amber; + button is 48dp
  - [x] 7. Home screen restaurant cards fade-in + slide-up on first load
  - [x] 8. Empty states have gradient circle icon container
  - [x] 9. All RTL conventions maintained (no `EdgeInsets.only(left/right)`, no absolute `Positioned`)
  - [x] 10. TRACK-001 features still work: heart overlay visible, pull-to-refresh functional, sticky tabs functional

---

## Critical Implementation Notes

- **RTL**: All padding uses `EdgeInsetsDirectional`. New `Positioned` widgets use `PositionedDirectional`. The `imageOverlayGradient` uses `Alignment` (not `AlignmentDirectional`) per project ShaderMask convention — gradient paint callbacks have no `Directionality` context.
- **Gradient in `DecoratedBox`**: `DecoratedBox` does NOT use a paint callback — it can use `AlignmentDirectional`. But for consistency with existing `DesignTokens.cardShadow` pattern, use `Alignment` constants as defined in Phase 2.
- **`AnimationController` in `_HomeScreenState`**: Add `SingleTickerProviderStateMixin`. Only ONE `AnimationController` in the screen — reuse for all staggered items via `Interval` curves.
- **`withValues(alpha:)`**: Use `withValues(alpha: ...)` not deprecated `withOpacity(...)` per existing code convention in `restaurant_card.dart` and `design_tokens.dart`.
- **`CurvedAnimation` in `AnimatedBuilder`**: Creating `CurvedAnimation` inside `AnimatedBuilder.builder` is safe as long as the parent `_animController` is the same instance. Each build cycle re-creates the `CurvedAnimation` object but this is cheap and avoids manual disposal.
- **`_firstLoad` flag**: Set `_firstLoad = false` in the `onRefresh` callback of `RefreshIndicator` before awaiting the provider. This means second loads (after pull-to-refresh) do not replay the entrance animation.
- **TRACK-001 heart compatibility**: Heart is at `PositionedDirectional(top: 4, end: 4)`. V3 gradient overlay is `Positioned.fill`. Closed overlay is `Positioned.fill`. Stacking order in the `Stack` must be: `[image, gradient_overlay, closed_overlay, eta_badge, heart_icon_button]` so heart remains on top and tappable.
- **Semantic labels**: The closed overlay adds "סגור" visually — add it to the card's `semanticLabel` string when `!restaurant.isOpen`.
- **Async gap lint**: `_HomeScreenState` `initState` is not async. No `context.mounted` needed there.
