import 'package:flutter/material.dart';

/// Breakpoints matching Material 3 window size classes
/// compact <600, medium 600-840, expanded >840
/// We use 600/900 for simplicity (phone/tablet/desktop).
class Breakpoints {
  static const double phone = 600;
  static const double tablet = 900;
}

extension ResponsiveContext on BuildContext {
  double get width => MediaQuery.sizeOf(this).width;
  bool get isPhone => width < Breakpoints.phone;
  bool get isTablet => width >= Breakpoints.phone && width < Breakpoints.tablet;
  bool get isCompact => width < Breakpoints.phone; // alias
  bool get isMedium => isTablet;
  bool get isExpanded => width >= Breakpoints.tablet;
  bool get isDesktop => width >= Breakpoints.tablet;
}

class ResponsiveBuilder extends StatelessWidget {
  final Widget Function(BuildContext, bool isPhone, bool isTablet, bool isDesktop) builder;
  const ResponsiveBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final isPhone = w < Breakpoints.phone;
    final isTablet = w >= Breakpoints.phone && w < Breakpoints.tablet;
    final isDesktop = w >= Breakpoints.tablet;
    return builder(context, isPhone, isTablet, isDesktop);
  }
}
