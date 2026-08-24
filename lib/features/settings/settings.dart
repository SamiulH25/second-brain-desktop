import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// UI preference keys and defaults. Values are loaded synchronously in main()
/// before runApp (no theme flash on restart) and exposed through these
/// providers; setters persist on every change.

const String _kThemeMode = 'ui.themeMode';
const String _kAccentSeed = 'ui.accentSeed';

/// Accent seed choices shown in Settings (ARGB values).
const Map<String, int> accentChoices = {
  'Indigo': 0xFF6750A4,
  'Teal': 0xFF00696E,
  'Green': 0xFF2E6B34,
  'Blue': 0xFF335FA8,
  'Orange': 0xFF9A4C1C,
  'Rose': 0xFF9C4358,
};

const int defaultAccentSeed = 0xFF6750A4;

final themeModeProvider = StateProvider<ThemeMode>((_) => ThemeMode.system);
final accentSeedProvider = StateProvider<int>((_) => defaultAccentSeed);

/// Reads persisted preferences; called once from main() before runApp so the
/// correct theme renders from the first frame (no flash).
Future<(ThemeMode, int)> loadUiPrefs() async {
  final prefs = await SharedPreferences.getInstance();
  final modeName = prefs.getString(_kThemeMode);
  var mode = ThemeMode.system;
  for (final candidate in ThemeMode.values) {
    if (candidate.name == modeName) mode = candidate;
  }
  final seed = prefs.getInt(_kAccentSeed) ?? defaultAccentSeed;
  return (mode, seed);
}

Future<void> setThemeMode(WidgetRef ref, ThemeMode mode) async {
  ref.read(themeModeProvider.notifier).state = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kThemeMode, mode.name);
}

Future<void> setAccentSeed(WidgetRef ref, int argb) async {
  ref.read(accentSeedProvider.notifier).state = argb;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(_kAccentSeed, argb);
}
