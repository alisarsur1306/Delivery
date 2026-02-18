import 'dart:async';

import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import 'text_input_field.dart';

/// Elevated search field: debounce 300ms, clear button, RTL.
class SearchBarCustom extends StatefulWidget {
  const SearchBarCustom({
    super.key,
    this.controller,
    this.hint,
    this.onChanged,
    this.onSubmitted,
    this.debounceMs = 300,
    this.semanticLabel,
  });

  final TextEditingController? controller;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int debounceMs;
  final String? semanticLabel;

  @override
  State<SearchBarCustom> createState() => _SearchBarCustomState();
}

class _SearchBarCustomState extends State<SearchBarCustom> {
  Timer? _debounce;
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _debounce?.cancel();
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: widget.debounceMs), () {
      widget.onChanged?.call(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel ?? globalTranslationService.tr('ui.searchField'),
      child: TextInputField(
        controller: _controller,
        hint: widget.hint ?? globalTranslationService.tr('ui.searchHint'),
        variant: TextInputVariant.search,
      onChanged: _onChanged,
      onSubmitted: widget.onSubmitted,
      suffixIcon: _controller.text.isNotEmpty
          ? IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _controller.clear();
                _debounce?.cancel();
                widget.onChanged?.call('');
              },
              tooltip: globalTranslationService.tr('ui.clear'),
            )
          : null,
      ),
    );
  }
}
