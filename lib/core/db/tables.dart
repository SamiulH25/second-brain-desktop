import 'package:drift/drift.dart';

/// A markdown note. [body] may contain #hashtags and [[wiki links]].
@DataClassName('Note')
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();

  /// Epoch milliseconds.
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
}

/// Hashtags extracted from note bodies. Names compare case-insensitively.
@DataClassName('Tag')
class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();

  // customConstraint replaces ALL generated constraints, so NOT NULL must be
  // repeated here. COLLATE NOCASE makes UNIQUE case-insensitive and makes
  // `WHERE name = ?` match any casing.
  TextColumn get name =>
      text().customConstraint('NOT NULL UNIQUE COLLATE NOCASE')();
}

/// Join table between [Notes] and [Tags].
@DataClassName('NoteTag')
class NoteTags extends Table {
  IntColumn get noteId =>
      integer().references(Notes, #id, onDelete: KeyAction.cascade)();
  IntColumn get tagId =>
      integer().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {noteId, tagId};
}

@DataClassName('Task')
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Optional link to a note; nulled out when the note is deleted.
  IntColumn get noteId => integer().nullable().references(
    Notes,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get title => text()();

  /// Epoch millis when the task is due, or null for "no due date".
  IntColumn get dueAt => integer().nullable()();

  /// Epoch millis when completed, or null while open.
  IntColumn get completedAt => integer().nullable()();

  /// Id returned by flutter_local_notifications for this task's reminder,
  /// kept so completing/deleting can cancel the pending alarm.
  IntColumn get notificationId => integer().nullable()();

  /// Epoch milliseconds.
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
}

/// Read-through cache of events from the device system calendar provider.
/// The device calendar stays authoritative; this table only feeds the UI.
@DataClassName('CachedEvent')
class EventCache extends Table {
  /// Device calendar event id (string form).
  TextColumn get id => text()();
  TextColumn get calendarId => text()();
  TextColumn get title => text()();

  /// Epoch milliseconds.
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  BoolColumn get allDay => boolean()();
  IntColumn get lastSynced => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
