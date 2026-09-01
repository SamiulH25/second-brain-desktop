import 'package:flutter/material.dart';

/// Breakpoints matching Material 3 window size classes
/// compact <600, medium 600-840, expanded >840
/// We use 600/900 for simplicity (phone/tablet/desktop).
/// Also handles foldables + Samsung DeX via shortestSide.
class Breakpoints {
  static const double phone = 600;
  static const double tablet = 900;
  static const double largeTablet = 1240;
}

extension ResponsiveContext on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get width => screenSize.width;
  double get height => screenSize.height;
  double get shortestSide => MediaQuery.sizeOf(this).shortestSide;
  EdgeInsets get viewPadding => MediaQuery.viewPaddingOf(this);
  EdgeInsets get viewInsets => MediaQuery.viewInsetsOf(this);

  bool get isPhone => width < Breakpoints.phone;
  bool get isTablet => width >= Breakpoints.phone && width < Breakpoints.tablet;
  bool get isLargeTablet => width >= Breakpoints.tablet && width < Breakpoints.largeTablet;
  bool get isCompact => width < Breakpoints.phone; // alias
  bool get isMedium => isTablet || isLargeTablet;
  bool get isExpanded => width >= Breakpoints.tablet;
  bool get isDesktop => width >= Breakpoints.tablet;

  // Orientation-aware helpers — Samsung Notes distinguishes portrait vs landscape
  bool get isPortrait => height >= width;
  bool get isLandscape => width > height;
  bool get isTabletPortrait => isTablet && isPortrait;
  bool get isTabletLandscape => isTablet && isLandscape;
  bool get isPhoneLandscape => isPhone && isLandscape;

  // Samsung foldable inner display ~ 7.6" = ~ 840-900 dp wide when unfolded
  bool get isFoldableInner => shortestSide >= 600 && width >= 840;

  // Effective content insets (notch / gesture bar)
  double get bottomInset => viewPadding.bottom;
  double get topInset => viewPadding.top;

  // Adaptive spacing tuned for S Pen vs finger
  double get gridGap => isPhone ? 8 : 12;
  double get contentPadding => isPhone ? 12 : 16;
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

/// Adaptive scaffold helper — returns which scaffold variant Samsung Notes would use
enum AdaptiveLayout { phone, tabletPortrait, tabletLandscape, desktop }

AdaptiveLayout adaptiveLayout(BuildContext context) {
  final w = context.width;
  final isPortrait = context.isPortrait;
  if (w < Breakpoints.phone) return AdaptiveLayout.phone;
  if (w < Breakpoints.tablet) {
    return isPortrait ? AdaptiveLayout.tabletPortrait : AdaptiveLayout.tabletLandscape;
  }
  return AdaptiveLayout.desktop;
}
