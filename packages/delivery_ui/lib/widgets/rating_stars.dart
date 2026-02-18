import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// 5-star display: filled, half, or empty. Optional interactive variant.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    this.rating = 0,
    this.size,
    this.color,
    this.interactive = false,
    this.onRatingChanged,
    this.semanticLabel,
  });

  final double rating;
  final double? size;
  final Color? color;
  final bool interactive;
  final ValueChanged<double>? onRatingChanged;
  final String? semanticLabel;

  double get _size => size ?? DesignTokens.iconSizeMedium;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return Semantics(
      label: semanticLabel ?? globalTranslationService.tr('ui.ratingOutOf5', args: {'rating': rating.toStringAsFixed(1)}),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++) ...[
            if (i > 1) SizedBox(width: _size * 0.2),
            GestureDetector(
              onTap: interactive && onRatingChanged != null
                  ? () => onRatingChanged!(i.toDouble())
                  : null,
              behavior: HitTestBehavior.opaque,
              child: _starWidget(i, c),
            ),
          ],
        ],
      ),
    );
  }

  Widget _starWidget(int index, Color c) {
    final value = rating - (index - 1);
    if (value >= 1) {
      return Icon(Icons.star, size: _size, color: c);
    }
    if (value >= 0.5) {
      return Icon(Icons.star_half, size: _size, color: c);
    }
    return Icon(Icons.star_border, size: _size, color: c);
  }
}
