import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as p;

class VaultGit {
  final String vaultPath;
  Timer? _debounce;
  String _pendingMsg = '';

  VaultGit(this.vaultPath);

  Future<void> ensureInit() async {
    final gitDir = Directory(p.join(vaultPath, '.git'));
    if (await gitDir.exists()) return;
    try {
      await Process.run('git', ['init'], workingDirectory: vaultPath);
      await Process.run('git', ['config', 'user.email', 'secondbrain@localhost'], workingDirectory: vaultPath);
      await Process.run('git', ['config', 'user.name', 'Second Brain'], workingDirectory: vaultPath);
      final gi = File(p.join(vaultPath, '.gitignore'));
      if (!await gi.exists()) {
        await gi.writeAsString('.secondbrain/\n.DS_Store\n');
      }
    } catch (_) {}
  }

  void scheduleCommit(String msg) {
    _pendingMsg = msg;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () async {
      final m = _pendingMsg;
      _pendingMsg = '';
      await _doCommit(m);
    });
  }

  Future<void> _doCommit(String msg) async {
    try {
      await Process.run('git', ['add', '-A'], workingDirectory: vaultPath);
      final res = await Process.run('git', ['diff', '--cached', '--quiet'], workingDirectory: vaultPath);
      if (res.exitCode == 0) return; // nothing to commit
      await Process.run('git', ['commit', '-m', msg.isEmpty ? 'update' : msg], workingDirectory: vaultPath);
    } catch (_) {}
  }

  Future<String> logShort({int n = 20}) async {
    try {
      final r = await Process.run('git', ['log', '--oneline', '-n', '$n'], workingDirectory: vaultPath);
      return r.stdout.toString();
    } catch (_) {
      return '';
    }
  }

  void dispose() => _debounce?.cancel();
}
