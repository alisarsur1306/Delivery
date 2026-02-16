import 'package:flutter/material.dart';

/// Breakpoint widths for responsive layouts (Material Design 3).
const double kBreakpointPhone = 600;
const double kBreakpointTablet = 840;

/// Responsive breakpoint helpers. Use MediaQuery.of(context).size.width.
bool isPhone(BuildContext context) {
  return MediaQuery.sizeOf(context).width < kBreakpointPhone;
}

bool isTablet(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return w >= kBreakpointPhone && w < kBreakpointTablet;
}

bool isDesktop(BuildContext context) {
  return MediaQuery.sizeOf(context).width >= kBreakpointTablet;
}

/// Returns different layouts for phone vs tablet/desktop.
/// Use when layout significantly differs (e.g. KDS columns vs tabs).
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.phone,
    this.tablet,
    this.desktop,
  });

  final Widget phone;
  final Widget? tablet;
  final Widget? desktop;

  @override
  Widget build(BuildContext context) {
    if (isPhone(context)) {
      return phone;
    }
    if (isDesktop(context) && desktop != null) {
      return desktop!;
    }
    if (isTablet(context) && tablet != null) {
      return tablet!;
    }
    return tablet ?? desktop ?? phone;
  }
}
