import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// TextFormField wrapper: RTL, validation states, variants (default, password, search).
/// Min height 48dp; semantic labels for accessibility.
class TextInputField extends StatelessWidget {
  const TextInputField({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.helperText,
    this.errorText,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.readOnly = false,
    this.maxLines = 1,
    this.semanticLabel,
    this.variant = TextInputVariant.default_,
    this.prefixIcon,
    this.suffixIcon,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final String? label;
  final String? hint;
  final String? helperText;
  final String? errorText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final bool readOnly;
  final int maxLines;
  final String? semanticLabel;
  final TextInputVariant variant;
  final Widget? prefixIcon;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectivePrefix = prefixIcon ??
        (variant == TextInputVariant.search
            ? Icon(
                Icons.search,
                size: DesignTokens.iconSizeMedium,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : null);
    final decoration = InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helperText,
      errorText: errorText,
      prefixIcon: effectivePrefix,
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
      ),
      contentPadding: EdgeInsetsDirectional.fromSTEB(
        DesignTokens.spacingMd,
        0,
        DesignTokens.spacingMd,
        0,
      ),
      constraints: BoxConstraints(minHeight: DesignTokens.inputFieldHeight),
    );

    return Semantics(
      label: semanticLabel ?? label ?? hint,
      textField: true,
      child: TextFormField(
        controller: controller,
        initialValue: initialValue,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        autofillHints: autofillHints,
        validator: validator,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted != null ? (_) => onSubmitted!(_) : null,
        readOnly: readOnly,
        maxLines: maxLines,
        decoration: decoration,
      ),
    );
  }
}

enum TextInputVariant { default_, password, search }
