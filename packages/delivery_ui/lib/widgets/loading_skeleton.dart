import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

/// Shimmer placeholder for loading states. RTL-aware.
class ShimmerSkeleton extends StatefulWidget {
  const ShimmerSkeleton({
    super.key,
    required this.child,
    this.baseColor,
    this.highlightColor,
  });

  final Widget child;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _animation = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = widget.baseColor ??
        theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);
    final highlight =
        widget.highlightColor ?? theme.colorScheme.surface.withValues(alpha: 0.9);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final dir = isRtl ? -1.0 : 1.0;
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              // Use Alignment (not AlignmentDirectional) — no Directionality in paint
              begin: Alignment((-1 - _animation.value) * dir, 0),
              end: Alignment((1 - _animation.value) * dir, 0),
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds);
          },
          child: widget.child,
        );
      },
    );
  }
}

/// Skeleton box with optional border radius. Use inside [ShimmerSkeleton].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
  });

  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: borderRadius ?? BorderRadius.circular(DesignTokens.radiusSm),
      ),
    );
  }
}

/// Skeleton for [RestaurantCard] – image + title + subtitle lines.
class RestaurantCardSkeleton extends StatelessWidget {
  const RestaurantCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SkeletonBox(height: 120),
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                DesignTokens.spacingMd,
                DesignTokens.spacingMd,
                DesignTokens.spacingMd,
                DesignTokens.spacingSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(
                    height: 18,
                    width: 160,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  SkeletonBox(
                    height: 14,
                    width: 100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton for a menu item row – image + lines.
class MenuItemSkeleton extends StatelessWidget {
  const MenuItemSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
          DesignTokens.spacingMd,
          DesignTokens.spacingSm,
        ),
        child: Row(
          children: [
            const SkeletonBox(width: 64, height: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(
                    height: 16,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 6),
                  SkeletonBox(
                    height: 12,
                    width: 120,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton for the loyalty card – points card + referral row.
class LoyaltyCardSkeleton extends StatelessWidget {
  const LoyaltyCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                DesignTokens.spacingMd,
                DesignTokens.spacingMd,
                DesignTokens.spacingMd,
                DesignTokens.spacingMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(
                    height: 20,
                    width: 180,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 10),
                  SkeletonBox(
                    height: 14,
                    width: 120,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SkeletonBox(
            height: 16,
            width: 140,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 10),
          SkeletonBox(
            height: 40,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      ),
    );
  }
}

/// Skeleton for the profile screen – avatar + name/phone/email rows.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
          DesignTokens.spacingLg,
          DesignTokens.spacing2Xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: SkeletonBox(
                width: 96,
                height: 96,
                borderRadius: BorderRadius.circular(48),
              ),
            ),
            const SizedBox(height: DesignTokens.spacingLg),
            SkeletonBox(
              height: 56,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
            const SizedBox(height: DesignTokens.spacingMd),
            SkeletonBox(
              height: 56,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
            const SizedBox(height: DesignTokens.spacingMd),
            SkeletonBox(
              height: 56,
              borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton for an order card – lines and chip.
class OrderCardSkeleton extends StatelessWidget {
  const OrderCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      child: Card(
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            DesignTokens.spacingMd,
            DesignTokens.spacingMd,
            DesignTokens.spacingMd,
            DesignTokens.spacingMd,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(
                height: 16,
                width: 80,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              SkeletonBox(
                height: 14,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 6),
              SkeletonBox(
                height: 14,
                width: 140,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 12),
              SkeletonBox(
                height: 24,
                width: 70,
                borderRadius: BorderRadius.circular(DesignTokens.radiusXs),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
