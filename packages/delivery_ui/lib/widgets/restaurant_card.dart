import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// Restaurant card – Food Delivery / Coffee Shop style (Foodu / Speedy Chow).
/// [compact]: true = grid mode, 1:1 image, name only; false = list mode, 4:3 image, full content.
class RestaurantCard extends StatelessWidget {
  const RestaurantCard({
    super.key,
    required this.restaurant,
    this.etaMinutes,
    this.isFavorite = false,
    this.imageUrl,
    this.compact = false,
    required this.onTap,
  });

  final Restaurant restaurant;
  final int? etaMinutes;
  final bool isFavorite;
  final String? imageUrl;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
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
              AspectRatio(
                aspectRatio: compact ? 1 : 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: scheme.surfaceContainer,
                      child: imageUrl != null && imageUrl!.isNotEmpty
                          ? Image.network(
                              imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _buildPlaceholder(context),
                            )
                          : _buildPlaceholder(context),
                    ),
                    if (isFavorite)
                      PositionedDirectional(
                        top: 8,
                        end: 8,
                        child: Semantics(
                          label: 'מועדפת',
                          child: Icon(
                            Icons.favorite,
                            color: scheme.error,
                            size: 22,
                          ),
                        ),
                      ),
                    if (etaMinutes != null)
                      PositionedDirectional(
                        bottom: 8,
                        start: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: DesignTokens.primaryContainerLight,
                            borderRadius:
                                BorderRadius.circular(DesignTokens.radiusXs),
                          ),
                          child: Text(
                            '$etaMinutes דק\'',
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w500,
                                    ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: compact
                    ? const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 10)
                    : const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            restaurant.name,
                            style:
                                Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: compact ? 14 : null,
                                    ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (!compact &&
                              restaurant.address != null &&
                              restaurant.address!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              restaurant.address!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!compact)
                      Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left
                            : Icons.chevron_right,
                        color: scheme.onSurfaceVariant,
                        semanticLabel: 'לפרטי המסעדה',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Icon(
        Icons.restaurant,
        size: 48,
        color: scheme.onSurfaceVariant,
        semanticLabel: 'תמונה',
      ),
    );
  }
}
