import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class VaultConfig {
  static const _kVaultPath = 'vault_path';
  static const _kSidebarWidth = 'sidebar_width';
  static const _kThemeMode = 'theme_mode'; // system|light|dark
  static const _kGitAutoCommit = 'git_auto_commit';

  static String get defaultPath {
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return p.join(home, 'SecondBrain');
    }
    return p.join(Directory.current.path, 'vault');
  }

  /// Resolve vault path with fallbacks for dev:
  /// 1. Stored preference
  /// 2. ~/SecondBrain if exists or can be created
  /// 3. Repo vault (dev fallback)
  static Future<String> resolve() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_kVaultPath);
    if (stored != null && stored.isNotEmpty) return stored;

    final homeVault = defaultPath;
    const devVault = '/home/bob2142/dev/second-brain/vault';
    if (await Directory(devVault).exists()) {
      // Seed home vault from dev if home missing but dev exists — copy? No, just use dev for now
      // To avoid surprise, prefer dev when home empty to keep data visible during dev
      return devVault;
    }
    // ensure home vault exists
    try {
      await Directory(p.join(homeVault, 'notes', '_inbox'))
          .create(recursive: true);
      await Directory(p.join(homeVault, 'assets')).create(recursive: true);
    } catch (_) {}
    return homeVault;
  }

  static Future<void> setPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kVaultPath, path);
  }

  static Future<double> getSidebarWidth() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_kSidebarWidth) ?? 300;
  }

  static Future<void> setSidebarWidth(double w) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kSidebarWidth, w.clamp(220, 480));
  }

  static Future<String> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kThemeMode) ?? 'dark';
  }
  static Future<void> setThemeMode(String v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeMode, v);
  }

  static Future<bool> getGitAutoCommit() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kGitAutoCommit) ?? true;
  }

  static Future<void> setGitAutoCommit(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kGitAutoCommit, v);
  }
}
