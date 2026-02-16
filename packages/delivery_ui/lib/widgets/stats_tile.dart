import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// Title + value + optional trend (↑↓) for analytics.
class StatsTile extends StatelessWidget {
  const StatsTile({
    super.key,
    required this.title,
    required this.value,
    this.trend,
    this.subtitle,
    this.semanticLabel,
  });

  final String title;
  final String value;
  final double? trend;
  final String? subtitle;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticLabel ?? '$title: $value',
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleMedium,
                ),
                if (trend != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    trend! >= 0 ? Icons.trending_up : Icons.trending_down,
                    size: DesignTokens.iconSizeSmall,
                    color: trend! >= 0
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                  ),
                ],
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
