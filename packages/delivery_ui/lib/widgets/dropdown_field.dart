import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// DropdownButtonFormField with theme styling and RTL chevron.
class DropdownField<T> extends StatelessWidget {
  const DropdownField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.hint,
    this.validator,
    this.semanticLabel,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? label;
  final String? hint;
  final String? Function(T?)? validator;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel ?? label ?? hint,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        items: items,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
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
        ),
        validator: validator,
        isExpanded: true,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
      ),
    );
  }
}
