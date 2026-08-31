import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/vault_config.dart';
import '../vault/vault.dart';
import 'app_db.dart';
import 'vault_indexer.dart';

final appDbProvider = Provider<AppDb>((ref) {
  // Singleton — opened lazily; tests use AppDb.forTesting
  final db = AppDb();
  ref.onDispose(() => db.close());
  return db;
});

final vaultProvider = FutureProvider<Vault>((ref) async {
  final path = await VaultConfig.resolve();
  return Vault(path: path);
});

final vaultIndexerProvider = FutureProvider<VaultIndexer>((ref) async {
  final vault = await ref.watch(vaultProvider.future);
  final db = ref.watch(appDbProvider);
  final idx = VaultIndexer(db: db, vault: vault);
  // kick initial sync fire-and-forget
  // ignore: unawaited_futures
  idx.syncFromVault();
  // ignore: unawaited_futures
  idx.startWatching();
  ref.onDispose(() => idx.stop());
  return idx;
});
