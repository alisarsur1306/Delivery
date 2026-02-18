import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';
import 'rating_stars.dart';

/// Restaurant card – Food Delivery / Coffee Shop style (Foodu / Speedy Chow).
/// [compact]: true = grid mode, 1:1 image, name only; false = list mode, 168px image, gradient overlay.
class RestaurantCard extends StatelessWidget {
  const RestaurantCard({
    super.key,
    required this.restaurant,
    this.etaMinutes,
    this.isFavorite = false,
    this.imageUrl,
    this.compact = false,
    required this.onTap,
    this.onFavoriteToggle,
  });

  final Restaurant restaurant;
  final int? etaMinutes;
  final bool isFavorite;
  final String? imageUrl;
  final bool compact;
  final VoidCallback onTap;

  /// When provided, an interactive heart icon is overlaid on the card image.
  /// Tapping it calls this callback to toggle the favorite state.
  final VoidCallback? onFavoriteToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semanticLabel = [
      restaurant.name,
      if (etaMinutes != null) '$etaMinutes ${globalTranslationService.tr('ui.minutesUnit')}',
      if (restaurant.address != null && restaurant.address!.isNotEmpty)
        restaurant.address!,
      if (isFavorite) globalTranslationService.tr('ui.favorite'),
      if (!restaurant.isOpen) globalTranslationService.tr('ui.closed'),
    ].join(', ');

    return Semantics(
      label: semanticLabel,
      button: true,
      child: Container(
        margin: compact ? EdgeInsets.zero : const EdgeInsetsDirectional.only(bottom: 16),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
          boxShadow: DesignTokens.cardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Image area ──────────────────────────────────────────
                if (compact)
                  AspectRatio(
                    aspectRatio: 1,
                    child: _buildImageStack(context, scheme),
                  )
                else
                  SizedBox(
                    height: DesignTokens.restaurantCardImageHeight,
                    child: _buildImageStack(context, scheme),
                  ),

                // ── Below-image content ─────────────────────────────────
                Padding(
                  padding: compact
                      ? const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 10)
                      : const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
                  child: compact
                      ? _buildCompactBelowImage(context, scheme)
                      : _buildListBelowImage(context, scheme),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Full image stack with overlays in correct z-order:
  /// [image, gradient_overlay (non-compact), closed_overlay, eta_badge, heart_icon]
  Widget _buildImageStack(BuildContext context, ColorScheme scheme) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Background image
        Container(
          color: scheme.surfaceContainer,
          child: (imageUrl ?? restaurant.imageUrl) != null &&
                  (imageUrl ?? restaurant.imageUrl)!.isNotEmpty
              ? Image.network(
                  (imageUrl ?? restaurant.imageUrl)!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, __) {
                    debugPrint(
                      'RestaurantCard image load failed: ${imageUrl ?? restaurant.imageUrl} — $error',
                    );
                    return _buildPlaceholder(context);
                  },
                )
              : _buildPlaceholder(context),
        ),

        // 2. Gradient overlay (non-compact only) — transparent → 60% black bottom
        if (!compact)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: DesignTokens.imageOverlayGradient,
              ),
            ),
          ),

        // 3. Closed overlay (both modes)
        if (!restaurant.isOpen)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.5),
            ),
          ),

        // 4. "סגור" badge (both modes)
        if (!restaurant.isOpen)
          Center(
            child: Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
              ),
              child: Text(
                globalTranslationService.tr('ui.closed'),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

        // 5. Name + rating in gradient (non-compact only)
        if (!compact)
          PositionedDirectional(
            bottom: 8,
            start: 12,
            end: 48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  restaurant.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (restaurant.rating != null && restaurant.rating! > 0) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      RatingStars(rating: restaurant.rating!, size: 11),
                      const SizedBox(width: 4),
                      Text(
                        '(${restaurant.reviewCount ?? 0})',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

        // 6. ETA badge — top-start for non-compact, bottom-start for compact
        if (etaMinutes != null)
          PositionedDirectional(
            top: compact ? null : 8,
            bottom: compact ? 8 : null,
            start: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
              ),
              child: Text(
                '$etaMinutes ${globalTranslationService.tr('ui.minutesShort')}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ),

        // 7. Heart icon — always at top-end (TRACK-001, must remain on top)
        if (onFavoriteToggle != null)
          PositionedDirectional(
            top: 4,
            end: 4,
            child: Semantics(
              label: isFavorite
                  ? globalTranslationService.tr('ui.removeFromFavorites')
                  : globalTranslationService.tr('ui.addToFavorites'),
              button: true,
              child: IconButton(
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? scheme.error : scheme.surface,
                  size: 22,
                  shadows: [
                    Shadow(
                      color: scheme.shadow.withValues(alpha: 0.5),
                      blurRadius: 4,
                    ),
                  ],
                ),
                style: IconButton.styleFrom(
                  backgroundColor: scheme.surface.withValues(alpha: 0.7),
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
                onPressed: onFavoriteToggle,
              ),
            ),
          )
        else if (isFavorite)
          PositionedDirectional(
            top: 8,
            end: 8,
            child: Semantics(
              label: globalTranslationService.tr('ui.favorite'),
              child: Icon(
                Icons.favorite,
                color: scheme.error,
                size: 22,
              ),
            ),
          ),
      ],
    );
  }

  /// Below-image content for compact (grid) mode: name + rating.
  Widget _buildCompactBelowImage(BuildContext context, ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          restaurant.name,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (restaurant.rating != null && restaurant.rating! > 0) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              RatingStars(rating: restaurant.rating!, size: 12),
              const SizedBox(width: 4),
              Text(
                '(${restaurant.reviewCount ?? 0})',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
              ),
            ],
          ),
        ],
        if (restaurant.address != null && restaurant.address!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            restaurant.address!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  /// Below-image content for list (non-compact) mode: category tag + chevron.
  Widget _buildListBelowImage(BuildContext context, ColorScheme scheme) {
    return Row(
      children: [
        Expanded(
          child: restaurant.category != null
              ? Text(
                  restaurant.category!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : const SizedBox.shrink(),
        ),
        Icon(
          Directionality.of(context) == TextDirection.rtl
              ? Icons.chevron_left
              : Icons.chevron_right,
          color: scheme.onSurfaceVariant,
          semanticLabel: globalTranslationService.tr('ui.restaurantDetails'),
        ),
      ],
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Icon(
        Icons.restaurant,
        size: 48,
        color: scheme.onSurfaceVariant,
        semanticLabel: globalTranslationService.tr('ui.image'),
      ),
    );
  }
}
