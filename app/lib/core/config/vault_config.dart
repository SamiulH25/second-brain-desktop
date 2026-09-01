import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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

  static Future<String> _androidVaultPath() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return p.join(dir.path, 'SecondBrain');
    } catch (_) {
      // Fallback for very early init before path_provider ready
      return p.join(Directory.current.path, 'vault');
    }
  }

  /// Resolve vault path with fallbacks for dev:
  /// 1. Stored preference
  /// 2. ~/SecondBrain on desktop, app documents/SecondBrain on Android/iOS (created if missing)
  /// 3. Repo vault only if HOME unavailable and dev exists (dev mode)
  static Future<String> resolve() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_kVaultPath);
    if (stored != null && stored.isNotEmpty) {
      // stored path wins — allows user to switch vaults via Settings
      // Validate stored path is still writable on Android
      try {
        final testDir = Directory(stored);
        if (await testDir.exists() || await _canCreate(stored)) {
          return stored;
        }
      } catch (_) {}
      // If stored path is now invalid (e.g., old HOME path on Android), fall through to proper default
    }
    // Android / iOS: use app documents directory (internal storage, no permission needed)
    if (Platform.isAndroid || Platform.isIOS) {
      final androidVault = await _androidVaultPath();
      await _ensureVault(androidVault);
      return androidVault;
    }
    final homeVault = defaultPath;
    // Prefer home vault — create it if missing so UX is consistent across devices
    final homeExists = await Directory(homeVault).exists();
    if (!homeExists) {
      await _ensureVault(homeVault);
      // seed from repo vault if present (copy sample notes once)
      try {
        final candidates = [
          p.join(Directory.current.path, 'vault'),
          p.join(p.dirname(Platform.resolvedExecutable), 'vault'),
          '/home/bob2142/dev/second-brain/vault',
        ];
        for (final cand in candidates) {
          final notesDir = Directory(p.join(cand, 'notes'));
          if (await notesDir.exists()) {
            final files = await notesDir.list(recursive: true).where((e) => e is File && e.path.endsWith('.md')).cast<File>().toList();
            for (final f in files.take(5)) {
              final rel = p.relative(f.path, from: cand);
              final dest = File(p.join(homeVault, rel));
              if (!await dest.exists()) {
                await dest.parent.create(recursive: true);
                await f.copy(dest.path);
              }
            }
            break;
          }
        }
      } catch (_) {}
      return homeVault;
    }
    // HOME exists — use it (even if dev also exists). Dev fallback only when HOME path is not writable / missing
    return homeVault;
  }

  static Future<bool> _canCreate(String path) async {
    try {
      final dir = Directory(path);
      await dir.create(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _ensureVault(String vaultPath) async {
    try {
      await Directory(p.join(vaultPath, 'notes', '_inbox')).create(recursive: true);
      await Directory(p.join(vaultPath, 'assets')).create(recursive: true);
      await Directory(p.join(vaultPath, '.secondbrain')).create(recursive: true);
      final readme = File(p.join(vaultPath, 'README.md'));
      if (!await readme.exists()) {
        await readme.writeAsString('# Second Brain\n\nLocal-first vault at `$vaultPath`.\n');
      }
    } catch (_) {}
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
