import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

/// Single app-wide [AppDatabase]. Override with an in-memory instance in
/// widget tests.
final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});
