import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// Horizontal scrollable chips: multi-select or single-select. RTL-aware.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.multiSelect = false,
    this.labelBuilder,
    this.semanticLabel,
  });

  final List<T> options;
  final List<T> selected;
  final ValueChanged<List<T>> onChanged;
  final bool multiSelect;
  final String Function(T)? labelBuilder;
  final String? semanticLabel;

  String _label(T value) =>
      labelBuilder != null ? labelBuilder!(value) : value.toString();

  void _onTap(T value) {
    if (multiSelect) {
      final next = List<T>.from(selected);
      if (next.contains(value)) {
        next.remove(value);
      } else {
        next.add(value);
      }
      onChanged(next);
    } else {
      onChanged(selected.contains(value) ? [] : [value]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel ?? globalTranslationService.tr('ui.filters'),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
        ),
        child: Row(
          children: [
            for (final option in options) ...[
              Padding(
                padding: EdgeInsetsDirectional.only(
                  end: option != options.last ? DesignTokens.spacingSm : 0,
                ),
                child: FilterChip(
                  label: Text(_label(option)),
                  selected: selected.contains(option),
                  onSelected: (_) => _onTap(option),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
