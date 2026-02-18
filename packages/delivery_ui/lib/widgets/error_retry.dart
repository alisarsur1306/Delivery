import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

/// Error state with optional retry – for failed loads or no connection.
class ErrorRetryState extends StatelessWidget {
  const ErrorRetryState({
    super.key,
    this.message,
    this.onRetry,
  });

  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message ?? globalTranslationService.tr('ui.errorOccurred'),
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              FilledButton.tonal(
                onPressed: onRetry,
                child: Text(globalTranslationService.tr('common.retry')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
