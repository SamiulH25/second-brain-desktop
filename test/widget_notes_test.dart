import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_productivity_app/core/db/database.dart';
import 'package:mobile_productivity_app/core/db/db_provider.dart';
import 'package:mobile_productivity_app/features/notes/notes_screen.dart';

/// Pump [n] frames of 100 ms. Unlike pumpAndSettle this terminates even when
/// a widget (e.g. a loading spinner caught mid-state) animates forever.
Future<void> frames(WidgetTester tester, int n) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _titleField = find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.hintText == 'Title',
);
final _bodyField = find.byWidgetPredicate(
  (w) =>
      w is TextField &&
      w.decoration?.hintText?.startsWith('Write in markdown') == true,
);

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dbProvider.overrideWithValue(db)],
        child: const MaterialApp(home: NotesScreen()),
      ),
    );
    await frames(tester, 5);
  }

  /// Unmount explicitly before returning from a test: drift's stream-cancel
  /// path schedules a zero-duration timer while Riverpod disposes providers,
  /// and it must be flushed by another pump or flutter_test's pending-timer
  /// invariant fails.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await frames(tester, 2);
  }

  testWidgets(
    'creating a note through the editor makes it appear in the list',
    (tester) async {
      await pumpList(tester);
      expect(find.text('No notes yet.'), findsOneWidget);

      // FAB opens the editor.
      await tester.tap(find.byType(FloatingActionButton));
      await frames(tester, 6);

      // Scope to the EDITOR's fields — the list screen underneath also has a
      // search TextField that unscoped finders may match.
      await tester.enterText(_titleField, 'Groceries');
      await tester.enterText(_bodyField, '#errands buy [[Meal prep]]');

      // Leave via the editor's back button; PopScope flushes the debounced
      // autosave on the way out. Extra frames let the write and drift stream
      // emission land.
      await tester.tap(find.byType(BackButton));
      await frames(tester, 10);

      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('No notes yet.'), findsNothing);

      final rows = await db.select(db.notes).get();
      expect(rows.length, 1, reason: 'rows=${rows.map((r) => r.title)}');
      expect(find.text('Groceries'), findsOneWidget);

      await unmount(tester);
    },
  );

  testWidgets('FTS search box finds notes by body content', (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            title: Value('Meal prep'),
            body: const Value('chop vegetables on sunday'),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await pumpList(tester);

    // Baseline: the unfiltered list shows the seeded note.
    expect(find.text('Meal prep'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, '').first,
      'vegetables',
    );
    await frames(tester, 6);

    expect(find.text('Meal prep'), findsOneWidget);

    await unmount(tester);
  });
}
