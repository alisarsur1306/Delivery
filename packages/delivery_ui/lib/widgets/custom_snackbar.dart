import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// Snackbar variant: success, error, info, warning. RTL-aware; optional icon.
class CustomSnackBar extends StatelessWidget {
  const CustomSnackBar({
    super.key,
    required this.message,
    this.variant = SnackBarVariant.info,
    this.icon,
    this.actionLabel,
    this.onActionPressed,
    this.duration = DesignTokens.snackBarDuration,
  });

  final String message;
  final SnackBarVariant variant;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onActionPressed;
  final Duration duration;

  Color _backgroundColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (variant) {
      case SnackBarVariant.success:
        return scheme.primaryContainer;
      case SnackBarVariant.error:
        return scheme.errorContainer;
      case SnackBarVariant.warning:
        return scheme.tertiaryContainer;
      case SnackBarVariant.info:
        return scheme.surfaceContainerHighest;
    }
  }

  Color _foregroundColor(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (variant) {
      case SnackBarVariant.success:
        return scheme.onPrimaryContainer;
      case SnackBarVariant.error:
        return scheme.onErrorContainer;
      case SnackBarVariant.warning:
      case SnackBarVariant.info:
        return scheme.onSurface;
    }
  }

  IconData _defaultIcon() {
    switch (variant) {
      case SnackBarVariant.success:
        return Icons.check_circle_outline;
      case SnackBarVariant.error:
        return Icons.error_outline;
      case SnackBarVariant.warning:
        return Icons.warning_amber_outlined;
      case SnackBarVariant.info:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = _backgroundColor(context);
    final fg = _foregroundColor(context);
    final effectiveIcon = icon ?? _defaultIcon();

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
        ),
        child: Row(
          children: [
            Icon(effectiveIcon, color: fg, size: DesignTokens.iconSizeMedium),
            SizedBox(width: DesignTokens.spacingSm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: fg),
              ),
            ),
            if (actionLabel != null && onActionPressed != null) ...[
              SizedBox(width: DesignTokens.spacingSm),
              TextButton(
                onPressed: onActionPressed,
                child: Text(
                  actionLabel!,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum SnackBarVariant { success, error, warning, info }

/// Shows a [CustomSnackBar] via [ScaffoldMessenger]. RTL-safe.
void showCustomSnackBar(
  BuildContext context, {
  required String message,
  SnackBarVariant variant = SnackBarVariant.info,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onActionPressed,
  Duration? duration,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: CustomSnackBar(
        message: message,
        variant: variant,
        icon: icon,
        actionLabel: actionLabel,
        onActionPressed: onActionPressed,
        duration: duration ?? DesignTokens.snackBarDuration,
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      duration: duration ?? DesignTokens.snackBarDuration,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
