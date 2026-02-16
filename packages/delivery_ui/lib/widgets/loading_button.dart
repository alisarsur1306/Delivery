import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// FilledButton with built-in loading state. Prevents double-tap while loading.
/// Min touch target 48dp; RTL-aware.
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.semanticLabel,
    this.minHeight,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String? semanticLabel;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = minHeight ?? DesignTokens.inputFieldHeight;

    return Semantics(
      label: semanticLabel ?? label,
      button: true,
      enabled: !isLoading && onPressed != null,
      child: SizedBox(
        height: height,
        child: FilledButton(
          onPressed: isLoading ? null : onPressed,
          child: isLoading
              ? SizedBox(
                  height: DesignTokens.iconSizeMedium,
                  width: DesignTokens.iconSizeMedium,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.onPrimary,
                  ),
                )
              : Text(label),
        ),
      ),
    );
  }
}
