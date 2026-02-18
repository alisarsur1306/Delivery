import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// Date and time picker for scheduled orders. Hebrew locale; RTL-aware.
class DateTimePickerField extends StatelessWidget {
  const DateTimePickerField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.minDate,
    this.maxDate,
    this.semanticLabel,
  });

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final String? label;
  final DateTime? minDate;
  final DateTime? maxDate;
  final String? semanticLabel;

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime.now().add(const Duration(hours: 1)),
      firstDate: minDate ?? DateTime.now(),
      lastDate: maxDate ?? DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      final t = value ?? DateTime.now();
      onChanged(DateTime(picked.year, picked.month, picked.day, t.hour, t.minute));
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final initial = value ?? DateTime.now().add(const Duration(hours: 1));
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (picked != null) {
      final d = value ?? DateTime.now();
      onChanged(DateTime(
        d.year,
        d.month,
        d.day,
        picked.hour,
        picked.minute,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticLabel ?? label ?? globalTranslationService.tr('ui.dateTimePicker'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) ...[
            Text(
              label!,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectDate(context),
                  icon: const Icon(Icons.calendar_today, size: 20),
                  label: Text(
                    value != null
                        ? '${value!.day}/${value!.month}/${value!.year}'
                        : globalTranslationService.tr('ui.date'),
                  ),
                ),
              ),
              const SizedBox(width: DesignTokens.spacingSm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _selectTime(context),
                  icon: const Icon(Icons.access_time, size: 20),
                  label: Text(
                    value != null
                        ? '${value!.hour.toString().padLeft(2, '0')}:${value!.minute.toString().padLeft(2, '0')}'
                        : globalTranslationService.tr('ui.time'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
