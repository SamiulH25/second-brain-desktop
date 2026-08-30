import 'package:flutter/material.dart';

/// Centralized design tokens — single source for colors, radii, and spacing.
/// Keeps UI consistent and avoids magic values scattered across features.
abstract final class AppColors {
  // Brand
  static const violet = Color(0xFF8B7FF5);
  static const violetDeep = Color(0xFF6C5CE7);
  static const violetMuted = Color(0xFF9B8BF5);

  // Surfaces — warm dark
  static const paper = Color(0xFF0E0D12);
  static const bg = Color(0xFF14131A);
  static const surface = Color(0xFF1E1D26);
  static const surfaceHover = Color(0xFF252433);
  static const ink = Color(0xFF1A1820);

  // Borders
  static const line = Color(0xFF2A2835);
  static const lineStrong = Color(0xFF3A3848);

  // Semantic
  static const success = Color(0xFF6BCB77);
  static const successSurface = Color(0xFF1A2E1F);
  static const successBorder = Color(0xFF2A4A2E);
  static const warning = Color(0xFFE8B84A);
  static const warningSurface = Color(0xFF2A2210);

  // Graph
  static const graphBlue = Color(0xFF5B9CF5);
  static const grid = Color(0xFF1E1D26);
}

abstract final class AppRadii {
  static const sm = 8.0;
  static const md = 10.0;
  static const lg = 12.0;
  static const xl = 16.0;
  static const pill = 20.0;
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
}
