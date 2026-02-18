import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// Single circular progress ring representing all order steps. The filled arc
/// grows as the order progresses; current status label is shown below.
/// Uses [deliveryStatusFlow] and [pickupStatusFlow] from delivery_common.
class OrderStatusStepper extends StatelessWidget {
  const OrderStatusStepper({
    super.key,
    required this.currentStatus,
    this.rejected = false,
    this.orderType,
  });

  final String currentStatus;
  final bool rejected;
  final String? orderType;

  @override
  Widget build(BuildContext context) {
    final upper = currentStatus.toUpperCase();
    final flow = orderType == 'pickup' ? pickupStatusFlow : deliveryStatusFlow;

    int currentIndex = flow.indexOf(upper);
    if (currentIndex < 0) currentIndex = 0;
    if (rejected) currentIndex = -1;

    return Semantics(
      label: '${globalTranslationService.tr('ui.orderStatus')}: ${orderStatusLabel(currentStatus)}',
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Semantics(
              label: globalTranslationService.tr('ui.stepProgress', args: {'current': '${currentIndex + 1}', 'total': '${flow.length}'}),
              child: _CircleProgress(
                progress: rejected
                    ? 2 / flow.length
                    : (currentIndex + 1) / flow.length,
                isRejected: rejected,
              ),
            ),
            const SizedBox(height: DesignTokens.spacingSm),
            Text(
              orderStatusLabel(currentStatus),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: rejected
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.onSurface,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleProgress extends StatelessWidget {
  const _CircleProgress({
    required this.progress,
    required this.isRejected,
  });

  final double progress;
  final bool isRejected;

  static const double _size = 72;
  static const double _strokeWidth = 6;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeColor = isRejected ? scheme.error : scheme.primary;
    final trackColor = isRejected ? scheme.errorContainer : scheme.surfaceContainerHighest;

    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(_size, _size),
            painter: _CircleProgressPainter(
              progress: progress,
              activeColor: activeColor,
              trackColor: trackColor,
              strokeWidth: _strokeWidth,
              isRejected: isRejected,
            ),
          ),
          if (isRejected)
            Icon(
              Icons.close,
              size: 28,
              color: scheme.onErrorContainer,
              semanticLabel: globalTranslationService.tr('ui.orderRejected'),
            ),
        ],
      ),
    );
  }
}

class _CircleProgressPainter extends CustomPainter {
  _CircleProgressPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    required this.strokeWidth,
    required this.isRejected,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;
  final bool isRejected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Full circle track (background)
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    // Progress arc. Start from top (-π/2), sweep clockwise.
    if (progress > 0) {
      final arcPaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      final sweepAngle = 2 * math.pi * progress;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircleProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.isRejected != isRejected;
}
