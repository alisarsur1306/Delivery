import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// Single timeline entry: title, optional subtitle, optional timestamp.
class TimelineEntry {
  const TimelineEntry({
    required this.title,
    this.subtitle,
    this.timestamp,
  });
  final String title;
  final String? subtitle;
  final String? timestamp;
}

/// Vertical timeline for order history, dispute log. RTL-aware.
class TimelineWidget extends StatelessWidget {
  const TimelineWidget({
    super.key,
    required this.entries,
  });

  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  if (i < entries.length - 1)
                    Container(
                      width: 2,
                      height: 40,
                      color: theme.colorScheme.outlineVariant,
                    ),
                ],
              ),
              SizedBox(width: DesignTokens.spacingMd),
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    bottom: DesignTokens.spacingMd,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entries[i].title,
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (entries[i].subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          entries[i].subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (entries[i].timestamp != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          entries[i].timestamp!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
