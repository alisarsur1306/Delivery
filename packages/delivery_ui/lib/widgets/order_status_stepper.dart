import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';

import '../theme/design_tokens.dart';

/// Order status flow per platform rules:
/// CREATED -> CONFIRMED | REJECTED
/// CONFIRMED -> PREPARING -> READY_FOR_PICKUP -> OUT_FOR_DELIVERY -> DELIVERED
const List<String> _kMainStatusFlow = [
  'CREATED',
  'CONFIRMED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
];

/// Single circular progress ring representing all order steps. The filled arc
/// grows as the order progresses; current status label is shown below.
class OrderStatusStepper extends StatelessWidget {
  const OrderStatusStepper({
    super.key,
    required this.currentStatus,
    this.rejected = false,
  });

  final String currentStatus;
  final bool rejected;

  @override
  Widget build(BuildContext context) {
    final upper = currentStatus.toUpperCase();

    int currentIndex = _kMainStatusFlow.indexOf(upper);
    if (currentIndex < 0) currentIndex = 0;
    if (rejected) currentIndex = -1;

    return Semantics(
      label: 'סטטוס ההזמנה: ${orderStatusLabel(currentStatus)}',
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _CircleProgress(
              progress: rejected
                  ? 2 / _kMainStatusFlow.length
                  : (currentIndex + 1) / _kMainStatusFlow.length,
              isRejected: rejected,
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
              semanticLabel: 'הזמנה נדחתה',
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
