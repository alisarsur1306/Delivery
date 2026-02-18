import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

/// Chip displaying translated order status with semantic color.
/// Uses [orderStatusLabel] for Hebrew label and status-based background color.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.status,
  });

  final String status;

  Color _colorForStatus(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (status.toUpperCase()) {
      case 'CREATED':
      case 'CONFIRMED':
        return scheme.primaryContainer;
      case 'REJECTED':
      case 'CANCELLED':
        return scheme.errorContainer;
      case 'PREPARING':
        return scheme.tertiaryContainer;
      case 'READY_FOR_PICKUP':
      case 'OUT_FOR_DELIVERY':
        return scheme.secondaryContainer;
      case 'DELIVERED':
        return scheme.primaryContainer;
      default:
        debugPrint('StatusChip: unknown status "$status"');
        return scheme.surfaceContainerHighest;
    }
  }

  Color _foregroundForStatus(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (status.toUpperCase()) {
      case 'CREATED':
      case 'CONFIRMED':
        return scheme.onPrimaryContainer;
      case 'REJECTED':
      case 'CANCELLED':
        return scheme.onErrorContainer;
      case 'PREPARING':
        return scheme.onTertiaryContainer;
      case 'READY_FOR_PICKUP':
      case 'OUT_FOR_DELIVERY':
        return scheme.onSecondaryContainer;
      case 'DELIVERED':
        return scheme.onPrimaryContainer;
      default:
        return scheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: globalTranslationService.tr('ui.statusLabel', args: {'status': orderStatusLabel(status)}),
      child: Chip(
        label: Text(
          orderStatusLabel(status),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _foregroundForStatus(context),
                fontWeight: FontWeight.w500,
              ),
        ),
        backgroundColor: _colorForStatus(context),
        padding: EdgeInsets.zero,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
