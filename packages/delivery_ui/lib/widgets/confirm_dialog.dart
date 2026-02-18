import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

/// Shows a confirmation dialog. Returns `true` if confirmed, `false` if cancelled.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool isDestructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancelLabel ?? globalTranslationService.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: isDestructive
                ? FilledButton.styleFrom(backgroundColor: scheme.error)
                : null,
            child: Text(confirmLabel ?? globalTranslationService.tr('common.confirm')),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
