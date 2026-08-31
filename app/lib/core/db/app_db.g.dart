// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_db.dart';

// ignore_for_file: type=lint
class $NotesTable extends Notes with TableInfo<$NotesTable, Note> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
      'path', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'UNIQUE NOT NULL');
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
      'body', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _frontmatterMeta =
      const VerificationMeta('frontmatter');
  @override
  late final GeneratedColumn<String> frontmatter = GeneratedColumn<String>(
      'frontmatter', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
      'hash', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdMeta =
      const VerificationMeta('created');
  @override
  late final GeneratedColumn<String> created = GeneratedColumn<String>(
      'created', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedMeta =
      const VerificationMeta('updated');
  @override
  late final GeneratedColumn<String> updated = GeneratedColumn<String>(
      'updated', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _deletedAtMeta =
      const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<String> deletedAt = GeneratedColumn<String>(
      'deleted_at', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, path, title, body, frontmatter, hash, created, updated, deletedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(Insertable<Note> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
          _pathMeta, path.isAcceptableOrUnknown(data['path']!, _pathMeta));
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
          _bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('frontmatter')) {
      context.handle(
          _frontmatterMeta,
          frontmatter.isAcceptableOrUnknown(
              data['frontmatter']!, _frontmatterMeta));
    } else if (isInserting) {
      context.missing(_frontmatterMeta);
    }
    if (data.containsKey('hash')) {
      context.handle(
          _hashMeta, hash.isAcceptableOrUnknown(data['hash']!, _hashMeta));
    } else if (isInserting) {
      context.missing(_hashMeta);
    }
    if (data.containsKey('created')) {
      context.handle(_createdMeta,
          created.isAcceptableOrUnknown(data['created']!, _createdMeta));
    } else if (isInserting) {
      context.missing(_createdMeta);
    }
    if (data.containsKey('updated')) {
      context.handle(_updatedMeta,
          updated.isAcceptableOrUnknown(data['updated']!, _updatedMeta));
    } else if (isInserting) {
      context.missing(_updatedMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta,
          deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Note map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Note(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      path: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}path'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      body: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      frontmatter: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}frontmatter'])!,
      hash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hash'])!,
      created: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created'])!,
      updated: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}updated'])!,
      deletedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}deleted_at']),
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class Note extends DataClass implements Insertable<Note> {
  final String id;
  final String path;
  final String title;
  final String body;
  final String frontmatter;
  final String hash;
  final String created;
  final String updated;
  final String? deletedAt;
  const Note(
      {required this.id,
      required this.path,
      required this.title,
      required this.body,
      required this.frontmatter,
      required this.hash,
      required this.created,
      required this.updated,
      this.deletedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['path'] = Variable<String>(path);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['frontmatter'] = Variable<String>(frontmatter);
    map['hash'] = Variable<String>(hash);
    map['created'] = Variable<String>(created);
    map['updated'] = Variable<String>(updated);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<String>(deletedAt);
    }
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      path: Value(path),
      title: Value(title),
      body: Value(body),
      frontmatter: Value(frontmatter),
      hash: Value(hash),
      created: Value(created),
      updated: Value(updated),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Note.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Note(
      id: serializer.fromJson<String>(json['id']),
      path: serializer.fromJson<String>(json['path']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      frontmatter: serializer.fromJson<String>(json['frontmatter']),
      hash: serializer.fromJson<String>(json['hash']),
      created: serializer.fromJson<String>(json['created']),
      updated: serializer.fromJson<String>(json['updated']),
      deletedAt: serializer.fromJson<String?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'path': serializer.toJson<String>(path),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'frontmatter': serializer.toJson<String>(frontmatter),
      'hash': serializer.toJson<String>(hash),
      'created': serializer.toJson<String>(created),
      'updated': serializer.toJson<String>(updated),
      'deletedAt': serializer.toJson<String?>(deletedAt),
    };
  }

  Note copyWith(
          {String? id,
          String? path,
          String? title,
          String? body,
          String? frontmatter,
          String? hash,
          String? created,
          String? updated,
          Value<String?> deletedAt = const Value.absent()}) =>
      Note(
        id: id ?? this.id,
        path: path ?? this.path,
        title: title ?? this.title,
        body: body ?? this.body,
        frontmatter: frontmatter ?? this.frontmatter,
        hash: hash ?? this.hash,
        created: created ?? this.created,
        updated: updated ?? this.updated,
        deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
      );
  Note copyWithCompanion(NotesCompanion data) {
    return Note(
      id: data.id.present ? data.id.value : this.id,
      path: data.path.present ? data.path.value : this.path,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      frontmatter:
          data.frontmatter.present ? data.frontmatter.value : this.frontmatter,
      hash: data.hash.present ? data.hash.value : this.hash,
      created: data.created.present ? data.created.value : this.created,
      updated: data.updated.present ? data.updated.value : this.updated,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Note(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('frontmatter: $frontmatter, ')
          ..write('hash: $hash, ')
          ..write('created: $created, ')
          ..write('updated: $updated, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, path, title, body, frontmatter, hash, created, updated, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Note &&
          other.id == this.id &&
          other.path == this.path &&
          other.title == this.title &&
          other.body == this.body &&
          other.frontmatter == this.frontmatter &&
          other.hash == this.hash &&
          other.created == this.created &&
          other.updated == this.updated &&
          other.deletedAt == this.deletedAt);
}

class NotesCompanion extends UpdateCompanion<Note> {
  final Value<String> id;
  final Value<String> path;
  final Value<String> title;
  final Value<String> body;
  final Value<String> frontmatter;
  final Value<String> hash;
  final Value<String> created;
  final Value<String> updated;
  final Value<String?> deletedAt;
  final Value<int> rowid;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.path = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.frontmatter = const Value.absent(),
    this.hash = const Value.absent(),
    this.created = const Value.absent(),
    this.updated = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesCompanion.insert({
    required String id,
    required String path,
    required String title,
    required String body,
    required String frontmatter,
    required String hash,
    required String created,
    required String updated,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        path = Value(path),
        title = Value(title),
        body = Value(body),
        frontmatter = Value(frontmatter),
        hash = Value(hash),
        created = Value(created),
        updated = Value(updated);
  static Insertable<Note> custom({
    Expression<String>? id,
    Expression<String>? path,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? frontmatter,
    Expression<String>? hash,
    Expression<String>? created,
    Expression<String>? updated,
    Expression<String>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (path != null) 'path': path,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (frontmatter != null) 'frontmatter': frontmatter,
      if (hash != null) 'hash': hash,
      if (created != null) 'created': created,
      if (updated != null) 'updated': updated,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesCompanion copyWith(
      {Value<String>? id,
      Value<String>? path,
      Value<String>? title,
      Value<String>? body,
      Value<String>? frontmatter,
      Value<String>? hash,
      Value<String>? created,
      Value<String>? updated,
      Value<String?>? deletedAt,
      Value<int>? rowid}) {
    return NotesCompanion(
      id: id ?? this.id,
      path: path ?? this.path,
      title: title ?? this.title,
      body: body ?? this.body,
      frontmatter: frontmatter ?? this.frontmatter,
      hash: hash ?? this.hash,
      created: created ?? this.created,
      updated: updated ?? this.updated,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (frontmatter.present) {
      map['frontmatter'] = Variable<String>(frontmatter.value);
    }
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (created.present) {
      map['created'] = Variable<String>(created.value);
    }
    if (updated.present) {
      map['updated'] = Variable<String>(updated.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<String>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('frontmatter: $frontmatter, ')
          ..write('hash: $hash, ')
          ..write('created: $created, ')
          ..write('updated: $updated, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AssetsTable extends Assets with TableInfo<$AssetsTable, Asset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
      'path', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'UNIQUE NOT NULL');
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
      'hash', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _mimeMeta = const VerificationMeta('mime');
  @override
  late final GeneratedColumn<String> mime = GeneratedColumn<String>(
      'mime', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
      'width', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
      'height', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
      'bytes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<String> noteId = GeneratedColumn<String>(
      'note_id', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      $customConstraints: 'REFERENCES notes(id)');
  static const VerificationMeta _modifiedMeta =
      const VerificationMeta('modified');
  @override
  late final GeneratedColumn<String> modified = GeneratedColumn<String>(
      'modified', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, path, hash, mime, width, height, bytes, noteId, modified];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'assets';
  @override
  VerificationContext validateIntegrity(Insertable<Asset> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
          _pathMeta, path.isAcceptableOrUnknown(data['path']!, _pathMeta));
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('hash')) {
      context.handle(
          _hashMeta, hash.isAcceptableOrUnknown(data['hash']!, _hashMeta));
    } else if (isInserting) {
      context.missing(_hashMeta);
    }
    if (data.containsKey('mime')) {
      context.handle(
          _mimeMeta, mime.isAcceptableOrUnknown(data['mime']!, _mimeMeta));
    }
    if (data.containsKey('width')) {
      context.handle(
          _widthMeta, width.isAcceptableOrUnknown(data['width']!, _widthMeta));
    }
    if (data.containsKey('height')) {
      context.handle(_heightMeta,
          height.isAcceptableOrUnknown(data['height']!, _heightMeta));
    }
    if (data.containsKey('bytes')) {
      context.handle(
          _bytesMeta, bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta));
    }
    if (data.containsKey('note_id')) {
      context.handle(_noteIdMeta,
          noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta));
    }
    if (data.containsKey('modified')) {
      context.handle(_modifiedMeta,
          modified.isAcceptableOrUnknown(data['modified']!, _modifiedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Asset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Asset(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      path: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}path'])!,
      hash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hash'])!,
      mime: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mime']),
      width: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}width']),
      height: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}height']),
      bytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}bytes']),
      noteId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note_id']),
      modified: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}modified']),
    );
  }

  @override
  $AssetsTable createAlias(String alias) {
    return $AssetsTable(attachedDatabase, alias);
  }
}

class Asset extends DataClass implements Insertable<Asset> {
  final String id;
  final String path;
  final String hash;
  final String? mime;
  final int? width;
  final int? height;
  final int? bytes;
  final String? noteId;
  final String? modified;
  const Asset(
      {required this.id,
      required this.path,
      required this.hash,
      this.mime,
      this.width,
      this.height,
      this.bytes,
      this.noteId,
      this.modified});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['path'] = Variable<String>(path);
    map['hash'] = Variable<String>(hash);
    if (!nullToAbsent || mime != null) {
      map['mime'] = Variable<String>(mime);
    }
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    if (!nullToAbsent || bytes != null) {
      map['bytes'] = Variable<int>(bytes);
    }
    if (!nullToAbsent || noteId != null) {
      map['note_id'] = Variable<String>(noteId);
    }
    if (!nullToAbsent || modified != null) {
      map['modified'] = Variable<String>(modified);
    }
    return map;
  }

  AssetsCompanion toCompanion(bool nullToAbsent) {
    return AssetsCompanion(
      id: Value(id),
      path: Value(path),
      hash: Value(hash),
      mime: mime == null && nullToAbsent ? const Value.absent() : Value(mime),
      width:
          width == null && nullToAbsent ? const Value.absent() : Value(width),
      height:
          height == null && nullToAbsent ? const Value.absent() : Value(height),
      bytes:
          bytes == null && nullToAbsent ? const Value.absent() : Value(bytes),
      noteId:
          noteId == null && nullToAbsent ? const Value.absent() : Value(noteId),
      modified: modified == null && nullToAbsent
          ? const Value.absent()
          : Value(modified),
    );
  }

  factory Asset.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Asset(
      id: serializer.fromJson<String>(json['id']),
      path: serializer.fromJson<String>(json['path']),
      hash: serializer.fromJson<String>(json['hash']),
      mime: serializer.fromJson<String?>(json['mime']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      bytes: serializer.fromJson<int?>(json['bytes']),
      noteId: serializer.fromJson<String?>(json['noteId']),
      modified: serializer.fromJson<String?>(json['modified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'path': serializer.toJson<String>(path),
      'hash': serializer.toJson<String>(hash),
      'mime': serializer.toJson<String?>(mime),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'bytes': serializer.toJson<int?>(bytes),
      'noteId': serializer.toJson<String?>(noteId),
      'modified': serializer.toJson<String?>(modified),
    };
  }

  Asset copyWith(
          {String? id,
          String? path,
          String? hash,
          Value<String?> mime = const Value.absent(),
          Value<int?> width = const Value.absent(),
          Value<int?> height = const Value.absent(),
          Value<int?> bytes = const Value.absent(),
          Value<String?> noteId = const Value.absent(),
          Value<String?> modified = const Value.absent()}) =>
      Asset(
        id: id ?? this.id,
        path: path ?? this.path,
        hash: hash ?? this.hash,
        mime: mime.present ? mime.value : this.mime,
        width: width.present ? width.value : this.width,
        height: height.present ? height.value : this.height,
        bytes: bytes.present ? bytes.value : this.bytes,
        noteId: noteId.present ? noteId.value : this.noteId,
        modified: modified.present ? modified.value : this.modified,
      );
  Asset copyWithCompanion(AssetsCompanion data) {
    return Asset(
      id: data.id.present ? data.id.value : this.id,
      path: data.path.present ? data.path.value : this.path,
      hash: data.hash.present ? data.hash.value : this.hash,
      mime: data.mime.present ? data.mime.value : this.mime,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      modified: data.modified.present ? data.modified.value : this.modified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Asset(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('hash: $hash, ')
          ..write('mime: $mime, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('bytes: $bytes, ')
          ..write('noteId: $noteId, ')
          ..write('modified: $modified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, path, hash, mime, width, height, bytes, noteId, modified);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Asset &&
          other.id == this.id &&
          other.path == this.path &&
          other.hash == this.hash &&
          other.mime == this.mime &&
          other.width == this.width &&
          other.height == this.height &&
          other.bytes == this.bytes &&
          other.noteId == this.noteId &&
          other.modified == this.modified);
}

class AssetsCompanion extends UpdateCompanion<Asset> {
  final Value<String> id;
  final Value<String> path;
  final Value<String> hash;
  final Value<String?> mime;
  final Value<int?> width;
  final Value<int?> height;
  final Value<int?> bytes;
  final Value<String?> noteId;
  final Value<String?> modified;
  final Value<int> rowid;
  const AssetsCompanion({
    this.id = const Value.absent(),
    this.path = const Value.absent(),
    this.hash = const Value.absent(),
    this.mime = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.bytes = const Value.absent(),
    this.noteId = const Value.absent(),
    this.modified = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AssetsCompanion.insert({
    required String id,
    required String path,
    required String hash,
    this.mime = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.bytes = const Value.absent(),
    this.noteId = const Value.absent(),
    this.modified = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        path = Value(path),
        hash = Value(hash);
  static Insertable<Asset> custom({
    Expression<String>? id,
    Expression<String>? path,
    Expression<String>? hash,
    Expression<String>? mime,
    Expression<int>? width,
    Expression<int>? height,
    Expression<int>? bytes,
    Expression<String>? noteId,
    Expression<String>? modified,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (path != null) 'path': path,
      if (hash != null) 'hash': hash,
      if (mime != null) 'mime': mime,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (bytes != null) 'bytes': bytes,
      if (noteId != null) 'note_id': noteId,
      if (modified != null) 'modified': modified,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AssetsCompanion copyWith(
      {Value<String>? id,
      Value<String>? path,
      Value<String>? hash,
      Value<String?>? mime,
      Value<int?>? width,
      Value<int?>? height,
      Value<int?>? bytes,
      Value<String?>? noteId,
      Value<String?>? modified,
      Value<int>? rowid}) {
    return AssetsCompanion(
      id: id ?? this.id,
      path: path ?? this.path,
      hash: hash ?? this.hash,
      mime: mime ?? this.mime,
      width: width ?? this.width,
      height: height ?? this.height,
      bytes: bytes ?? this.bytes,
      noteId: noteId ?? this.noteId,
      modified: modified ?? this.modified,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (mime.present) {
      map['mime'] = Variable<String>(mime.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<String>(noteId.value);
    }
    if (modified.present) {
      map['modified'] = Variable<String>(modified.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AssetsCompanion(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('hash: $hash, ')
          ..write('mime: $mime, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('bytes: $bytes, ')
          ..write('noteId: $noteId, ')
          ..write('modified: $modified, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EdgesTable extends Edges with TableInfo<$EdgesTable, Edge> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EdgesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _fromIdMeta = const VerificationMeta('fromId');
  @override
  late final GeneratedColumn<String> fromId = GeneratedColumn<String>(
      'from_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'REFERENCES notes(id) ON DELETE CASCADE NOT NULL');
  static const VerificationMeta _toIdMeta = const VerificationMeta('toId');
  @override
  late final GeneratedColumn<String> toId = GeneratedColumn<String>(
      'to_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'REFERENCES notes(id) ON DELETE CASCADE NOT NULL');
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
      'label', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [fromId, toId, kind, label];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'edges';
  @override
  VerificationContext validateIntegrity(Insertable<Edge> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('from_id')) {
      context.handle(_fromIdMeta,
          fromId.isAcceptableOrUnknown(data['from_id']!, _fromIdMeta));
    } else if (isInserting) {
      context.missing(_fromIdMeta);
    }
    if (data.containsKey('to_id')) {
      context.handle(
          _toIdMeta, toId.isAcceptableOrUnknown(data['to_id']!, _toIdMeta));
    } else if (isInserting) {
      context.missing(_toIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
          _labelMeta, label.isAcceptableOrUnknown(data['label']!, _labelMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {fromId, toId, kind};
  @override
  Edge map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Edge(
      fromId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}from_id'])!,
      toId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}to_id'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      label: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}label']),
    );
  }

  @override
  $EdgesTable createAlias(String alias) {
    return $EdgesTable(attachedDatabase, alias);
  }
}

class Edge extends DataClass implements Insertable<Edge> {
  final String fromId;
  final String toId;
  final String kind;
  final String? label;
  const Edge(
      {required this.fromId,
      required this.toId,
      required this.kind,
      this.label});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['from_id'] = Variable<String>(fromId);
    map['to_id'] = Variable<String>(toId);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    return map;
  }

  EdgesCompanion toCompanion(bool nullToAbsent) {
    return EdgesCompanion(
      fromId: Value(fromId),
      toId: Value(toId),
      kind: Value(kind),
      label:
          label == null && nullToAbsent ? const Value.absent() : Value(label),
    );
  }

  factory Edge.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Edge(
      fromId: serializer.fromJson<String>(json['fromId']),
      toId: serializer.fromJson<String>(json['toId']),
      kind: serializer.fromJson<String>(json['kind']),
      label: serializer.fromJson<String?>(json['label']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'fromId': serializer.toJson<String>(fromId),
      'toId': serializer.toJson<String>(toId),
      'kind': serializer.toJson<String>(kind),
      'label': serializer.toJson<String?>(label),
    };
  }

  Edge copyWith(
          {String? fromId,
          String? toId,
          String? kind,
          Value<String?> label = const Value.absent()}) =>
      Edge(
        fromId: fromId ?? this.fromId,
        toId: toId ?? this.toId,
        kind: kind ?? this.kind,
        label: label.present ? label.value : this.label,
      );
  Edge copyWithCompanion(EdgesCompanion data) {
    return Edge(
      fromId: data.fromId.present ? data.fromId.value : this.fromId,
      toId: data.toId.present ? data.toId.value : this.toId,
      kind: data.kind.present ? data.kind.value : this.kind,
      label: data.label.present ? data.label.value : this.label,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Edge(')
          ..write('fromId: $fromId, ')
          ..write('toId: $toId, ')
          ..write('kind: $kind, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(fromId, toId, kind, label);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Edge &&
          other.fromId == this.fromId &&
          other.toId == this.toId &&
          other.kind == this.kind &&
          other.label == this.label);
}

class EdgesCompanion extends UpdateCompanion<Edge> {
  final Value<String> fromId;
  final Value<String> toId;
  final Value<String> kind;
  final Value<String?> label;
  final Value<int> rowid;
  const EdgesCompanion({
    this.fromId = const Value.absent(),
    this.toId = const Value.absent(),
    this.kind = const Value.absent(),
    this.label = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EdgesCompanion.insert({
    required String fromId,
    required String toId,
    required String kind,
    this.label = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : fromId = Value(fromId),
        toId = Value(toId),
        kind = Value(kind);
  static Insertable<Edge> custom({
    Expression<String>? fromId,
    Expression<String>? toId,
    Expression<String>? kind,
    Expression<String>? label,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (fromId != null) 'from_id': fromId,
      if (toId != null) 'to_id': toId,
      if (kind != null) 'kind': kind,
      if (label != null) 'label': label,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EdgesCompanion copyWith(
      {Value<String>? fromId,
      Value<String>? toId,
      Value<String>? kind,
      Value<String?>? label,
      Value<int>? rowid}) {
    return EdgesCompanion(
      fromId: fromId ?? this.fromId,
      toId: toId ?? this.toId,
      kind: kind ?? this.kind,
      label: label ?? this.label,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (fromId.present) {
      map['from_id'] = Variable<String>(fromId.value);
    }
    if (toId.present) {
      map['to_id'] = Variable<String>(toId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EdgesCompanion(')
          ..write('fromId: $fromId, ')
          ..write('toId: $toId, ')
          ..write('kind: $kind, ')
          ..write('label: $label, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HandwritingsTable extends Handwritings
    with TableInfo<$HandwritingsTable, Handwriting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HandwritingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assetPathMeta =
      const VerificationMeta('assetPath');
  @override
  late final GeneratedColumn<String> assetPath = GeneratedColumn<String>(
      'asset_path', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      $customConstraints: 'UNIQUE NOT NULL');
  static const VerificationMeta _ocrTextMeta =
      const VerificationMeta('ocrText');
  @override
  late final GeneratedColumn<String> ocrText = GeneratedColumn<String>(
      'ocr_text', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _boxesJsonMeta =
      const VerificationMeta('boxesJson');
  @override
  late final GeneratedColumn<String> boxesJson = GeneratedColumn<String>(
      'boxes_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _confidenceMeta =
      const VerificationMeta('confidence');
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
      'confidence', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [assetPath, ocrText, boxesJson, status, model, confidence];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'handwritings';
  @override
  VerificationContext validateIntegrity(Insertable<Handwriting> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('asset_path')) {
      context.handle(_assetPathMeta,
          assetPath.isAcceptableOrUnknown(data['asset_path']!, _assetPathMeta));
    } else if (isInserting) {
      context.missing(_assetPathMeta);
    }
    if (data.containsKey('ocr_text')) {
      context.handle(_ocrTextMeta,
          ocrText.isAcceptableOrUnknown(data['ocr_text']!, _ocrTextMeta));
    } else if (isInserting) {
      context.missing(_ocrTextMeta);
    }
    if (data.containsKey('boxes_json')) {
      context.handle(_boxesJsonMeta,
          boxesJson.isAcceptableOrUnknown(data['boxes_json']!, _boxesJsonMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    }
    if (data.containsKey('confidence')) {
      context.handle(
          _confidenceMeta,
          confidence.isAcceptableOrUnknown(
              data['confidence']!, _confidenceMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assetPath};
  @override
  Handwriting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Handwriting(
      assetPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}asset_path'])!,
      ocrText: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ocr_text'])!,
      boxesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}boxes_json']),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model']),
      confidence: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}confidence']),
    );
  }

  @override
  $HandwritingsTable createAlias(String alias) {
    return $HandwritingsTable(attachedDatabase, alias);
  }
}

class Handwriting extends DataClass implements Insertable<Handwriting> {
  final String assetPath;
  final String ocrText;
  final String? boxesJson;
  final String status;
  final String? model;
  final double? confidence;
  const Handwriting(
      {required this.assetPath,
      required this.ocrText,
      this.boxesJson,
      required this.status,
      this.model,
      this.confidence});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['asset_path'] = Variable<String>(assetPath);
    map['ocr_text'] = Variable<String>(ocrText);
    if (!nullToAbsent || boxesJson != null) {
      map['boxes_json'] = Variable<String>(boxesJson);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || model != null) {
      map['model'] = Variable<String>(model);
    }
    if (!nullToAbsent || confidence != null) {
      map['confidence'] = Variable<double>(confidence);
    }
    return map;
  }

  HandwritingsCompanion toCompanion(bool nullToAbsent) {
    return HandwritingsCompanion(
      assetPath: Value(assetPath),
      ocrText: Value(ocrText),
      boxesJson: boxesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(boxesJson),
      status: Value(status),
      model:
          model == null && nullToAbsent ? const Value.absent() : Value(model),
      confidence: confidence == null && nullToAbsent
          ? const Value.absent()
          : Value(confidence),
    );
  }

  factory Handwriting.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Handwriting(
      assetPath: serializer.fromJson<String>(json['assetPath']),
      ocrText: serializer.fromJson<String>(json['ocrText']),
      boxesJson: serializer.fromJson<String?>(json['boxesJson']),
      status: serializer.fromJson<String>(json['status']),
      model: serializer.fromJson<String?>(json['model']),
      confidence: serializer.fromJson<double?>(json['confidence']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assetPath': serializer.toJson<String>(assetPath),
      'ocrText': serializer.toJson<String>(ocrText),
      'boxesJson': serializer.toJson<String?>(boxesJson),
      'status': serializer.toJson<String>(status),
      'model': serializer.toJson<String?>(model),
      'confidence': serializer.toJson<double?>(confidence),
    };
  }

  Handwriting copyWith(
          {String? assetPath,
          String? ocrText,
          Value<String?> boxesJson = const Value.absent(),
          String? status,
          Value<String?> model = const Value.absent(),
          Value<double?> confidence = const Value.absent()}) =>
      Handwriting(
        assetPath: assetPath ?? this.assetPath,
        ocrText: ocrText ?? this.ocrText,
        boxesJson: boxesJson.present ? boxesJson.value : this.boxesJson,
        status: status ?? this.status,
        model: model.present ? model.value : this.model,
        confidence: confidence.present ? confidence.value : this.confidence,
      );
  Handwriting copyWithCompanion(HandwritingsCompanion data) {
    return Handwriting(
      assetPath: data.assetPath.present ? data.assetPath.value : this.assetPath,
      ocrText: data.ocrText.present ? data.ocrText.value : this.ocrText,
      boxesJson: data.boxesJson.present ? data.boxesJson.value : this.boxesJson,
      status: data.status.present ? data.status.value : this.status,
      model: data.model.present ? data.model.value : this.model,
      confidence:
          data.confidence.present ? data.confidence.value : this.confidence,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Handwriting(')
          ..write('assetPath: $assetPath, ')
          ..write('ocrText: $ocrText, ')
          ..write('boxesJson: $boxesJson, ')
          ..write('status: $status, ')
          ..write('model: $model, ')
          ..write('confidence: $confidence')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(assetPath, ocrText, boxesJson, status, model, confidence);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Handwriting &&
          other.assetPath == this.assetPath &&
          other.ocrText == this.ocrText &&
          other.boxesJson == this.boxesJson &&
          other.status == this.status &&
          other.model == this.model &&
          other.confidence == this.confidence);
}

class HandwritingsCompanion extends UpdateCompanion<Handwriting> {
  final Value<String> assetPath;
  final Value<String> ocrText;
  final Value<String?> boxesJson;
  final Value<String> status;
  final Value<String?> model;
  final Value<double?> confidence;
  final Value<int> rowid;
  const HandwritingsCompanion({
    this.assetPath = const Value.absent(),
    this.ocrText = const Value.absent(),
    this.boxesJson = const Value.absent(),
    this.status = const Value.absent(),
    this.model = const Value.absent(),
    this.confidence = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HandwritingsCompanion.insert({
    required String assetPath,
    required String ocrText,
    this.boxesJson = const Value.absent(),
    required String status,
    this.model = const Value.absent(),
    this.confidence = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : assetPath = Value(assetPath),
        ocrText = Value(ocrText),
        status = Value(status);
  static Insertable<Handwriting> custom({
    Expression<String>? assetPath,
    Expression<String>? ocrText,
    Expression<String>? boxesJson,
    Expression<String>? status,
    Expression<String>? model,
    Expression<double>? confidence,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assetPath != null) 'asset_path': assetPath,
      if (ocrText != null) 'ocr_text': ocrText,
      if (boxesJson != null) 'boxes_json': boxesJson,
      if (status != null) 'status': status,
      if (model != null) 'model': model,
      if (confidence != null) 'confidence': confidence,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HandwritingsCompanion copyWith(
      {Value<String>? assetPath,
      Value<String>? ocrText,
      Value<String?>? boxesJson,
      Value<String>? status,
      Value<String?>? model,
      Value<double?>? confidence,
      Value<int>? rowid}) {
    return HandwritingsCompanion(
      assetPath: assetPath ?? this.assetPath,
      ocrText: ocrText ?? this.ocrText,
      boxesJson: boxesJson ?? this.boxesJson,
      status: status ?? this.status,
      model: model ?? this.model,
      confidence: confidence ?? this.confidence,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assetPath.present) {
      map['asset_path'] = Variable<String>(assetPath.value);
    }
    if (ocrText.present) {
      map['ocr_text'] = Variable<String>(ocrText.value);
    }
    if (boxesJson.present) {
      map['boxes_json'] = Variable<String>(boxesJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HandwritingsCompanion(')
          ..write('assetPath: $assetPath, ')
          ..write('ocrText: $ocrText, ')
          ..write('boxesJson: $boxesJson, ')
          ..write('status: $status, ')
          ..write('model: $model, ')
          ..write('confidence: $confidence, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncLogsTable extends SyncLogs with TableInfo<$SyncLogsTable, SyncLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
      'seq', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _deviceIdMeta =
      const VerificationMeta('deviceId');
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
      'device_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _entityMeta = const VerificationMeta('entity');
  @override
  late final GeneratedColumn<String> entity = GeneratedColumn<String>(
      'entity', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityIdMeta =
      const VerificationMeta('entityId');
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
      'entity_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
      'op', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
      'hash', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _tsMeta = const VerificationMeta('ts');
  @override
  late final GeneratedColumn<String> ts = GeneratedColumn<String>(
      'ts', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
      'body', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [seq, deviceId, entity, entityId, op, hash, ts, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_logs';
  @override
  VerificationContext validateIntegrity(Insertable<SyncLog> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
          _seqMeta, seq.isAcceptableOrUnknown(data['seq']!, _seqMeta));
    }
    if (data.containsKey('device_id')) {
      context.handle(_deviceIdMeta,
          deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta));
    }
    if (data.containsKey('entity')) {
      context.handle(_entityMeta,
          entity.isAcceptableOrUnknown(data['entity']!, _entityMeta));
    } else if (isInserting) {
      context.missing(_entityMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(_entityIdMeta,
          entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta));
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
    }
    if (data.containsKey('hash')) {
      context.handle(
          _hashMeta, hash.isAcceptableOrUnknown(data['hash']!, _hashMeta));
    }
    if (data.containsKey('ts')) {
      context.handle(_tsMeta, ts.isAcceptableOrUnknown(data['ts']!, _tsMeta));
    } else if (isInserting) {
      context.missing(_tsMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
          _bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  SyncLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncLog(
      seq: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}seq'])!,
      deviceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_id']),
      entity: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity'])!,
      entityId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_id'])!,
      op: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}op'])!,
      hash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hash']),
      ts: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ts'])!,
      body: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}body']),
    );
  }

  @override
  $SyncLogsTable createAlias(String alias) {
    return $SyncLogsTable(attachedDatabase, alias);
  }
}

class SyncLog extends DataClass implements Insertable<SyncLog> {
  final int seq;
  final String? deviceId;
  final String entity;
  final String entityId;
  final String op;
  final String? hash;
  final String ts;
  final String? body;
  const SyncLog(
      {required this.seq,
      this.deviceId,
      required this.entity,
      required this.entityId,
      required this.op,
      this.hash,
      required this.ts,
      this.body});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    map['entity'] = Variable<String>(entity);
    map['entity_id'] = Variable<String>(entityId);
    map['op'] = Variable<String>(op);
    if (!nullToAbsent || hash != null) {
      map['hash'] = Variable<String>(hash);
    }
    map['ts'] = Variable<String>(ts);
    if (!nullToAbsent || body != null) {
      map['body'] = Variable<String>(body);
    }
    return map;
  }

  SyncLogsCompanion toCompanion(bool nullToAbsent) {
    return SyncLogsCompanion(
      seq: Value(seq),
      deviceId: deviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceId),
      entity: Value(entity),
      entityId: Value(entityId),
      op: Value(op),
      hash: hash == null && nullToAbsent ? const Value.absent() : Value(hash),
      ts: Value(ts),
      body: body == null && nullToAbsent ? const Value.absent() : Value(body),
    );
  }

  factory SyncLog.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncLog(
      seq: serializer.fromJson<int>(json['seq']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
      entity: serializer.fromJson<String>(json['entity']),
      entityId: serializer.fromJson<String>(json['entityId']),
      op: serializer.fromJson<String>(json['op']),
      hash: serializer.fromJson<String?>(json['hash']),
      ts: serializer.fromJson<String>(json['ts']),
      body: serializer.fromJson<String?>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'deviceId': serializer.toJson<String?>(deviceId),
      'entity': serializer.toJson<String>(entity),
      'entityId': serializer.toJson<String>(entityId),
      'op': serializer.toJson<String>(op),
      'hash': serializer.toJson<String?>(hash),
      'ts': serializer.toJson<String>(ts),
      'body': serializer.toJson<String?>(body),
    };
  }

  SyncLog copyWith(
          {int? seq,
          Value<String?> deviceId = const Value.absent(),
          String? entity,
          String? entityId,
          String? op,
          Value<String?> hash = const Value.absent(),
          String? ts,
          Value<String?> body = const Value.absent()}) =>
      SyncLog(
        seq: seq ?? this.seq,
        deviceId: deviceId.present ? deviceId.value : this.deviceId,
        entity: entity ?? this.entity,
        entityId: entityId ?? this.entityId,
        op: op ?? this.op,
        hash: hash.present ? hash.value : this.hash,
        ts: ts ?? this.ts,
        body: body.present ? body.value : this.body,
      );
  SyncLog copyWithCompanion(SyncLogsCompanion data) {
    return SyncLog(
      seq: data.seq.present ? data.seq.value : this.seq,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      entity: data.entity.present ? data.entity.value : this.entity,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      op: data.op.present ? data.op.value : this.op,
      hash: data.hash.present ? data.hash.value : this.hash,
      ts: data.ts.present ? data.ts.value : this.ts,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncLog(')
          ..write('seq: $seq, ')
          ..write('deviceId: $deviceId, ')
          ..write('entity: $entity, ')
          ..write('entityId: $entityId, ')
          ..write('op: $op, ')
          ..write('hash: $hash, ')
          ..write('ts: $ts, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(seq, deviceId, entity, entityId, op, hash, ts, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncLog &&
          other.seq == this.seq &&
          other.deviceId == this.deviceId &&
          other.entity == this.entity &&
          other.entityId == this.entityId &&
          other.op == this.op &&
          other.hash == this.hash &&
          other.ts == this.ts &&
          other.body == this.body);
}

class SyncLogsCompanion extends UpdateCompanion<SyncLog> {
  final Value<int> seq;
  final Value<String?> deviceId;
  final Value<String> entity;
  final Value<String> entityId;
  final Value<String> op;
  final Value<String?> hash;
  final Value<String> ts;
  final Value<String?> body;
  const SyncLogsCompanion({
    this.seq = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.entity = const Value.absent(),
    this.entityId = const Value.absent(),
    this.op = const Value.absent(),
    this.hash = const Value.absent(),
    this.ts = const Value.absent(),
    this.body = const Value.absent(),
  });
  SyncLogsCompanion.insert({
    this.seq = const Value.absent(),
    this.deviceId = const Value.absent(),
    required String entity,
    required String entityId,
    required String op,
    this.hash = const Value.absent(),
    required String ts,
    this.body = const Value.absent(),
  })  : entity = Value(entity),
        entityId = Value(entityId),
        op = Value(op),
        ts = Value(ts);
  static Insertable<SyncLog> custom({
    Expression<int>? seq,
    Expression<String>? deviceId,
    Expression<String>? entity,
    Expression<String>? entityId,
    Expression<String>? op,
    Expression<String>? hash,
    Expression<String>? ts,
    Expression<String>? body,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (deviceId != null) 'device_id': deviceId,
      if (entity != null) 'entity': entity,
      if (entityId != null) 'entity_id': entityId,
      if (op != null) 'op': op,
      if (hash != null) 'hash': hash,
      if (ts != null) 'ts': ts,
      if (body != null) 'body': body,
    });
  }

  SyncLogsCompanion copyWith(
      {Value<int>? seq,
      Value<String?>? deviceId,
      Value<String>? entity,
      Value<String>? entityId,
      Value<String>? op,
      Value<String?>? hash,
      Value<String>? ts,
      Value<String?>? body}) {
    return SyncLogsCompanion(
      seq: seq ?? this.seq,
      deviceId: deviceId ?? this.deviceId,
      entity: entity ?? this.entity,
      entityId: entityId ?? this.entityId,
      op: op ?? this.op,
      hash: hash ?? this.hash,
      ts: ts ?? this.ts,
      body: body ?? this.body,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (entity.present) {
      map['entity'] = Variable<String>(entity.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (ts.present) {
      map['ts'] = Variable<String>(ts.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncLogsCompanion(')
          ..write('seq: $seq, ')
          ..write('deviceId: $deviceId, ')
          ..write('entity: $entity, ')
          ..write('entityId: $entityId, ')
          ..write('op: $op, ')
          ..write('hash: $hash, ')
          ..write('ts: $ts, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }
}

class $FtsNotesTable extends FtsNotes with TableInfo<$FtsNotesTable, FtsNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FtsNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
      'body', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
      'tags', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _ocrMeta = const VerificationMeta('ocr');
  @override
  late final GeneratedColumn<String> ocr = GeneratedColumn<String>(
      'ocr', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
      'path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [title, body, tags, ocr, path];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fts_notes';
  @override
  VerificationContext validateIntegrity(Insertable<FtsNote> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
          _bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('tags')) {
      context.handle(
          _tagsMeta, tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta));
    } else if (isInserting) {
      context.missing(_tagsMeta);
    }
    if (data.containsKey('ocr')) {
      context.handle(
          _ocrMeta, ocr.isAcceptableOrUnknown(data['ocr']!, _ocrMeta));
    } else if (isInserting) {
      context.missing(_ocrMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
          _pathMeta, path.isAcceptableOrUnknown(data['path']!, _pathMeta));
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => const {};
  @override
  FtsNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FtsNote(
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      body: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      tags: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tags'])!,
      ocr: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ocr'])!,
      path: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}path'])!,
    );
  }

  @override
  $FtsNotesTable createAlias(String alias) {
    return $FtsNotesTable(attachedDatabase, alias);
  }
}

class FtsNote extends DataClass implements Insertable<FtsNote> {
  final String title;
  final String body;
  final String tags;
  final String ocr;
  final String path;
  const FtsNote(
      {required this.title,
      required this.body,
      required this.tags,
      required this.ocr,
      required this.path});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['tags'] = Variable<String>(tags);
    map['ocr'] = Variable<String>(ocr);
    map['path'] = Variable<String>(path);
    return map;
  }

  FtsNotesCompanion toCompanion(bool nullToAbsent) {
    return FtsNotesCompanion(
      title: Value(title),
      body: Value(body),
      tags: Value(tags),
      ocr: Value(ocr),
      path: Value(path),
    );
  }

  factory FtsNote.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FtsNote(
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      tags: serializer.fromJson<String>(json['tags']),
      ocr: serializer.fromJson<String>(json['ocr']),
      path: serializer.fromJson<String>(json['path']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'tags': serializer.toJson<String>(tags),
      'ocr': serializer.toJson<String>(ocr),
      'path': serializer.toJson<String>(path),
    };
  }

  FtsNote copyWith(
          {String? title,
          String? body,
          String? tags,
          String? ocr,
          String? path}) =>
      FtsNote(
        title: title ?? this.title,
        body: body ?? this.body,
        tags: tags ?? this.tags,
        ocr: ocr ?? this.ocr,
        path: path ?? this.path,
      );
  FtsNote copyWithCompanion(FtsNotesCompanion data) {
    return FtsNote(
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      tags: data.tags.present ? data.tags.value : this.tags,
      ocr: data.ocr.present ? data.ocr.value : this.ocr,
      path: data.path.present ? data.path.value : this.path,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FtsNote(')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('tags: $tags, ')
          ..write('ocr: $ocr, ')
          ..write('path: $path')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(title, body, tags, ocr, path);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FtsNote &&
          other.title == this.title &&
          other.body == this.body &&
          other.tags == this.tags &&
          other.ocr == this.ocr &&
          other.path == this.path);
}

class FtsNotesCompanion extends UpdateCompanion<FtsNote> {
  final Value<String> title;
  final Value<String> body;
  final Value<String> tags;
  final Value<String> ocr;
  final Value<String> path;
  final Value<int> rowid;
  const FtsNotesCompanion({
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.tags = const Value.absent(),
    this.ocr = const Value.absent(),
    this.path = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FtsNotesCompanion.insert({
    required String title,
    required String body,
    required String tags,
    required String ocr,
    required String path,
    this.rowid = const Value.absent(),
  })  : title = Value(title),
        body = Value(body),
        tags = Value(tags),
        ocr = Value(ocr),
        path = Value(path);
  static Insertable<FtsNote> custom({
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? tags,
    Expression<String>? ocr,
    Expression<String>? path,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (tags != null) 'tags': tags,
      if (ocr != null) 'ocr': ocr,
      if (path != null) 'path': path,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FtsNotesCompanion copyWith(
      {Value<String>? title,
      Value<String>? body,
      Value<String>? tags,
      Value<String>? ocr,
      Value<String>? path,
      Value<int>? rowid}) {
    return FtsNotesCompanion(
      title: title ?? this.title,
      body: body ?? this.body,
      tags: tags ?? this.tags,
      ocr: ocr ?? this.ocr,
      path: path ?? this.path,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (ocr.present) {
      map['ocr'] = Variable<String>(ocr.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FtsNotesCompanion(')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('tags: $tags, ')
          ..write('ocr: $ocr, ')
          ..write('path: $path, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDb extends GeneratedDatabase {
  _$AppDb(QueryExecutor e) : super(e);
  $AppDbManager get managers => $AppDbManager(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $AssetsTable assets = $AssetsTable(this);
  late final $EdgesTable edges = $EdgesTable(this);
  late final $HandwritingsTable handwritings = $HandwritingsTable(this);
  late final $SyncLogsTable syncLogs = $SyncLogsTable(this);
  late final $FtsNotesTable ftsNotes = $FtsNotesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [notes, assets, edges, handwritings, syncLogs, ftsNotes];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('notes',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('edges', kind: UpdateKind.delete),
            ],
          ),
          WritePropagation(
            on: TableUpdateQuery.onTableName('notes',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('edges', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
}

typedef $$NotesTableCreateCompanionBuilder = NotesCompanion Function({
  required String id,
  required String path,
  required String title,
  required String body,
  required String frontmatter,
  required String hash,
  required String created,
  required String updated,
  Value<String?> deletedAt,
  Value<int> rowid,
});
typedef $$NotesTableUpdateCompanionBuilder = NotesCompanion Function({
  Value<String> id,
  Value<String> path,
  Value<String> title,
  Value<String> body,
  Value<String> frontmatter,
  Value<String> hash,
  Value<String> created,
  Value<String> updated,
  Value<String?> deletedAt,
  Value<int> rowid,
});

final class $$NotesTableReferences
    extends BaseReferences<_$AppDb, $NotesTable, Note> {
  $$NotesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AssetsTable, List<Asset>> _assetsRefsTable(
          _$AppDb db) =>
      MultiTypedResultKey.fromTable(db.assets,
          aliasName: 'notes__id__assets__note_id');

  $$AssetsTableProcessedTableManager get assetsRefs {
    final manager = $$AssetsTableTableManager($_db, $_db.assets)
        .filter((f) => f.noteId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_assetsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$EdgesTable, List<Edge>> _outgoingEdgesTable(
          _$AppDb db) =>
      MultiTypedResultKey.fromTable(db.edges,
          aliasName: 'notes__id__edges__from_id');

  $$EdgesTableProcessedTableManager get outgoingEdges {
    final manager = $$EdgesTableTableManager($_db, $_db.edges)
        .filter((f) => f.fromId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_outgoingEdgesTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$EdgesTable, List<Edge>> _incomingEdgesTable(
          _$AppDb db) =>
      MultiTypedResultKey.fromTable(db.edges,
          aliasName: 'notes__id__edges__to_id');

  $$EdgesTableProcessedTableManager get incomingEdges {
    final manager = $$EdgesTableTableManager($_db, $_db.edges)
        .filter((f) => f.toId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_incomingEdgesTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$NotesTableFilterComposer extends Composer<_$AppDb, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(
      column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get frontmatter => $composableBuilder(
      column: $table.frontmatter, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hash => $composableBuilder(
      column: $table.hash, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get created => $composableBuilder(
      column: $table.created, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get updated => $composableBuilder(
      column: $table.updated, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deletedAt => $composableBuilder(
      column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> assetsRefs(
      Expression<bool> Function($$AssetsTableFilterComposer f) f) {
    final $$AssetsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.assets,
        getReferencedColumn: (t) => t.noteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AssetsTableFilterComposer(
              $db: $db,
              $table: $db.assets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> outgoingEdges(
      Expression<bool> Function($$EdgesTableFilterComposer f) f) {
    final $$EdgesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.edges,
        getReferencedColumn: (t) => t.fromId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EdgesTableFilterComposer(
              $db: $db,
              $table: $db.edges,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> incomingEdges(
      Expression<bool> Function($$EdgesTableFilterComposer f) f) {
    final $$EdgesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.edges,
        getReferencedColumn: (t) => t.toId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EdgesTableFilterComposer(
              $db: $db,
              $table: $db.edges,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$NotesTableOrderingComposer extends Composer<_$AppDb, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body => $composableBuilder(
      column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get frontmatter => $composableBuilder(
      column: $table.frontmatter, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hash => $composableBuilder(
      column: $table.hash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get created => $composableBuilder(
      column: $table.created, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get updated => $composableBuilder(
      column: $table.updated, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deletedAt => $composableBuilder(
      column: $table.deletedAt, builder: (column) => ColumnOrderings(column));
}

class $$NotesTableAnnotationComposer extends Composer<_$AppDb, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get frontmatter => $composableBuilder(
      column: $table.frontmatter, builder: (column) => column);

  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);

  GeneratedColumn<String> get created =>
      $composableBuilder(column: $table.created, builder: (column) => column);

  GeneratedColumn<String> get updated =>
      $composableBuilder(column: $table.updated, builder: (column) => column);

  GeneratedColumn<String> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  Expression<T> assetsRefs<T extends Object>(
      Expression<T> Function($$AssetsTableAnnotationComposer a) f) {
    final $$AssetsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.assets,
        getReferencedColumn: (t) => t.noteId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AssetsTableAnnotationComposer(
              $db: $db,
              $table: $db.assets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> outgoingEdges<T extends Object>(
      Expression<T> Function($$EdgesTableAnnotationComposer a) f) {
    final $$EdgesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.edges,
        getReferencedColumn: (t) => t.fromId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EdgesTableAnnotationComposer(
              $db: $db,
              $table: $db.edges,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> incomingEdges<T extends Object>(
      Expression<T> Function($$EdgesTableAnnotationComposer a) f) {
    final $$EdgesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.edges,
        getReferencedColumn: (t) => t.toId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EdgesTableAnnotationComposer(
              $db: $db,
              $table: $db.edges,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$NotesTableTableManager extends RootTableManager<
    _$AppDb,
    $NotesTable,
    Note,
    $$NotesTableFilterComposer,
    $$NotesTableOrderingComposer,
    $$NotesTableAnnotationComposer,
    $$NotesTableCreateCompanionBuilder,
    $$NotesTableUpdateCompanionBuilder,
    (Note, $$NotesTableReferences),
    Note,
    PrefetchHooks Function(
        {bool assetsRefs, bool outgoingEdges, bool incomingEdges})> {
  $$NotesTableTableManager(_$AppDb db, $NotesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> path = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> body = const Value.absent(),
            Value<String> frontmatter = const Value.absent(),
            Value<String> hash = const Value.absent(),
            Value<String> created = const Value.absent(),
            Value<String> updated = const Value.absent(),
            Value<String?> deletedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NotesCompanion(
            id: id,
            path: path,
            title: title,
            body: body,
            frontmatter: frontmatter,
            hash: hash,
            created: created,
            updated: updated,
            deletedAt: deletedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String path,
            required String title,
            required String body,
            required String frontmatter,
            required String hash,
            required String created,
            required String updated,
            Value<String?> deletedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              NotesCompanion.insert(
            id: id,
            path: path,
            title: title,
            body: body,
            frontmatter: frontmatter,
            hash: hash,
            created: created,
            updated: updated,
            deletedAt: deletedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$NotesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {assetsRefs = false,
              outgoingEdges = false,
              incomingEdges = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (assetsRefs) db.assets,
                if (outgoingEdges) db.edges,
                if (incomingEdges) db.edges
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (assetsRefs)
                    await $_getPrefetchedData<Note, $NotesTable, Asset>(
                        currentTable: table,
                        referencedTable:
                            $$NotesTableReferences._assetsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0).assetsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.noteId == item.id),
                        typedResults: items),
                  if (outgoingEdges)
                    await $_getPrefetchedData<Note, $NotesTable, Edge>(
                        currentTable: table,
                        referencedTable:
                            $$NotesTableReferences._outgoingEdgesTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0).outgoingEdges,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.fromId == item.id),
                        typedResults: items),
                  if (incomingEdges)
                    await $_getPrefetchedData<Note, $NotesTable, Edge>(
                        currentTable: table,
                        referencedTable:
                            $$NotesTableReferences._incomingEdgesTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NotesTableReferences(db, table, p0).incomingEdges,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) =>
                                referencedItems.where((e) => e.toId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$NotesTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $NotesTable,
    Note,
    $$NotesTableFilterComposer,
    $$NotesTableOrderingComposer,
    $$NotesTableAnnotationComposer,
    $$NotesTableCreateCompanionBuilder,
    $$NotesTableUpdateCompanionBuilder,
    (Note, $$NotesTableReferences),
    Note,
    PrefetchHooks Function(
        {bool assetsRefs, bool outgoingEdges, bool incomingEdges})>;
typedef $$AssetsTableCreateCompanionBuilder = AssetsCompanion Function({
  required String id,
  required String path,
  required String hash,
  Value<String?> mime,
  Value<int?> width,
  Value<int?> height,
  Value<int?> bytes,
  Value<String?> noteId,
  Value<String?> modified,
  Value<int> rowid,
});
typedef $$AssetsTableUpdateCompanionBuilder = AssetsCompanion Function({
  Value<String> id,
  Value<String> path,
  Value<String> hash,
  Value<String?> mime,
  Value<int?> width,
  Value<int?> height,
  Value<int?> bytes,
  Value<String?> noteId,
  Value<String?> modified,
  Value<int> rowid,
});

final class $$AssetsTableReferences
    extends BaseReferences<_$AppDb, $AssetsTable, Asset> {
  $$AssetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotesTable _noteIdTable(_$AppDb db) =>
      db.notes.createAlias('assets__note_id__notes__id');

  $$NotesTableProcessedTableManager? get noteId {
    final $_column = $_itemColumn<String>('note_id');
    if ($_column == null) return null;
    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_noteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$AssetsTableFilterComposer extends Composer<_$AppDb, $AssetsTable> {
  $$AssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hash => $composableBuilder(
      column: $table.hash, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mime => $composableBuilder(
      column: $table.mime, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get width => $composableBuilder(
      column: $table.width, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get height => $composableBuilder(
      column: $table.height, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bytes => $composableBuilder(
      column: $table.bytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get modified => $composableBuilder(
      column: $table.modified, builder: (column) => ColumnFilters(column));

  $$NotesTableFilterComposer get noteId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AssetsTableOrderingComposer extends Composer<_$AppDb, $AssetsTable> {
  $$AssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hash => $composableBuilder(
      column: $table.hash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mime => $composableBuilder(
      column: $table.mime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get width => $composableBuilder(
      column: $table.width, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get height => $composableBuilder(
      column: $table.height, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bytes => $composableBuilder(
      column: $table.bytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get modified => $composableBuilder(
      column: $table.modified, builder: (column) => ColumnOrderings(column));

  $$NotesTableOrderingComposer get noteId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AssetsTableAnnotationComposer extends Composer<_$AppDb, $AssetsTable> {
  $$AssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);

  GeneratedColumn<String> get mime =>
      $composableBuilder(column: $table.mime, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get modified =>
      $composableBuilder(column: $table.modified, builder: (column) => column);

  $$NotesTableAnnotationComposer get noteId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.noteId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AssetsTableTableManager extends RootTableManager<
    _$AppDb,
    $AssetsTable,
    Asset,
    $$AssetsTableFilterComposer,
    $$AssetsTableOrderingComposer,
    $$AssetsTableAnnotationComposer,
    $$AssetsTableCreateCompanionBuilder,
    $$AssetsTableUpdateCompanionBuilder,
    (Asset, $$AssetsTableReferences),
    Asset,
    PrefetchHooks Function({bool noteId})> {
  $$AssetsTableTableManager(_$AppDb db, $AssetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AssetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AssetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> path = const Value.absent(),
            Value<String> hash = const Value.absent(),
            Value<String?> mime = const Value.absent(),
            Value<int?> width = const Value.absent(),
            Value<int?> height = const Value.absent(),
            Value<int?> bytes = const Value.absent(),
            Value<String?> noteId = const Value.absent(),
            Value<String?> modified = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AssetsCompanion(
            id: id,
            path: path,
            hash: hash,
            mime: mime,
            width: width,
            height: height,
            bytes: bytes,
            noteId: noteId,
            modified: modified,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String path,
            required String hash,
            Value<String?> mime = const Value.absent(),
            Value<int?> width = const Value.absent(),
            Value<int?> height = const Value.absent(),
            Value<int?> bytes = const Value.absent(),
            Value<String?> noteId = const Value.absent(),
            Value<String?> modified = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AssetsCompanion.insert(
            id: id,
            path: path,
            hash: hash,
            mime: mime,
            width: width,
            height: height,
            bytes: bytes,
            noteId: noteId,
            modified: modified,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$AssetsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({noteId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (noteId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.noteId,
                    referencedTable: $$AssetsTableReferences._noteIdTable(db),
                    referencedColumn:
                        $$AssetsTableReferences._noteIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$AssetsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $AssetsTable,
    Asset,
    $$AssetsTableFilterComposer,
    $$AssetsTableOrderingComposer,
    $$AssetsTableAnnotationComposer,
    $$AssetsTableCreateCompanionBuilder,
    $$AssetsTableUpdateCompanionBuilder,
    (Asset, $$AssetsTableReferences),
    Asset,
    PrefetchHooks Function({bool noteId})>;
typedef $$EdgesTableCreateCompanionBuilder = EdgesCompanion Function({
  required String fromId,
  required String toId,
  required String kind,
  Value<String?> label,
  Value<int> rowid,
});
typedef $$EdgesTableUpdateCompanionBuilder = EdgesCompanion Function({
  Value<String> fromId,
  Value<String> toId,
  Value<String> kind,
  Value<String?> label,
  Value<int> rowid,
});

final class $$EdgesTableReferences
    extends BaseReferences<_$AppDb, $EdgesTable, Edge> {
  $$EdgesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotesTable _fromIdTable(_$AppDb db) =>
      db.notes.createAlias('edges__from_id__notes__id');

  $$NotesTableProcessedTableManager get fromId {
    final $_column = $_itemColumn<String>('from_id')!;

    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_fromIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $NotesTable _toIdTable(_$AppDb db) =>
      db.notes.createAlias('edges__to_id__notes__id');

  $$NotesTableProcessedTableManager get toId {
    final $_column = $_itemColumn<String>('to_id')!;

    final manager = $$NotesTableTableManager($_db, $_db.notes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_toIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$EdgesTableFilterComposer extends Composer<_$AppDb, $EdgesTable> {
  $$EdgesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnFilters(column));

  $$NotesTableFilterComposer get fromId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.fromId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NotesTableFilterComposer get toId {
    final $$NotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.toId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableFilterComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EdgesTableOrderingComposer extends Composer<_$AppDb, $EdgesTable> {
  $$EdgesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get label => $composableBuilder(
      column: $table.label, builder: (column) => ColumnOrderings(column));

  $$NotesTableOrderingComposer get fromId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.fromId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NotesTableOrderingComposer get toId {
    final $$NotesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.toId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableOrderingComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EdgesTableAnnotationComposer extends Composer<_$AppDb, $EdgesTable> {
  $$EdgesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  $$NotesTableAnnotationComposer get fromId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.fromId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NotesTableAnnotationComposer get toId {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.toId,
        referencedTable: $db.notes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NotesTableAnnotationComposer(
              $db: $db,
              $table: $db.notes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EdgesTableTableManager extends RootTableManager<
    _$AppDb,
    $EdgesTable,
    Edge,
    $$EdgesTableFilterComposer,
    $$EdgesTableOrderingComposer,
    $$EdgesTableAnnotationComposer,
    $$EdgesTableCreateCompanionBuilder,
    $$EdgesTableUpdateCompanionBuilder,
    (Edge, $$EdgesTableReferences),
    Edge,
    PrefetchHooks Function({bool fromId, bool toId})> {
  $$EdgesTableTableManager(_$AppDb db, $EdgesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EdgesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EdgesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EdgesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> fromId = const Value.absent(),
            Value<String> toId = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<String?> label = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              EdgesCompanion(
            fromId: fromId,
            toId: toId,
            kind: kind,
            label: label,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String fromId,
            required String toId,
            required String kind,
            Value<String?> label = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              EdgesCompanion.insert(
            fromId: fromId,
            toId: toId,
            kind: kind,
            label: label,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$EdgesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({fromId = false, toId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (fromId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.fromId,
                    referencedTable: $$EdgesTableReferences._fromIdTable(db),
                    referencedColumn:
                        $$EdgesTableReferences._fromIdTable(db).id,
                  ) as T;
                }
                if (toId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.toId,
                    referencedTable: $$EdgesTableReferences._toIdTable(db),
                    referencedColumn: $$EdgesTableReferences._toIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$EdgesTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $EdgesTable,
    Edge,
    $$EdgesTableFilterComposer,
    $$EdgesTableOrderingComposer,
    $$EdgesTableAnnotationComposer,
    $$EdgesTableCreateCompanionBuilder,
    $$EdgesTableUpdateCompanionBuilder,
    (Edge, $$EdgesTableReferences),
    Edge,
    PrefetchHooks Function({bool fromId, bool toId})>;
typedef $$HandwritingsTableCreateCompanionBuilder = HandwritingsCompanion
    Function({
  required String assetPath,
  required String ocrText,
  Value<String?> boxesJson,
  required String status,
  Value<String?> model,
  Value<double?> confidence,
  Value<int> rowid,
});
typedef $$HandwritingsTableUpdateCompanionBuilder = HandwritingsCompanion
    Function({
  Value<String> assetPath,
  Value<String> ocrText,
  Value<String?> boxesJson,
  Value<String> status,
  Value<String?> model,
  Value<double?> confidence,
  Value<int> rowid,
});

class $$HandwritingsTableFilterComposer
    extends Composer<_$AppDb, $HandwritingsTable> {
  $$HandwritingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assetPath => $composableBuilder(
      column: $table.assetPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ocrText => $composableBuilder(
      column: $table.ocrText, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get boxesJson => $composableBuilder(
      column: $table.boxesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => ColumnFilters(column));
}

class $$HandwritingsTableOrderingComposer
    extends Composer<_$AppDb, $HandwritingsTable> {
  $$HandwritingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assetPath => $composableBuilder(
      column: $table.assetPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ocrText => $composableBuilder(
      column: $table.ocrText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get boxesJson => $composableBuilder(
      column: $table.boxesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => ColumnOrderings(column));
}

class $$HandwritingsTableAnnotationComposer
    extends Composer<_$AppDb, $HandwritingsTable> {
  $$HandwritingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assetPath =>
      $composableBuilder(column: $table.assetPath, builder: (column) => column);

  GeneratedColumn<String> get ocrText =>
      $composableBuilder(column: $table.ocrText, builder: (column) => column);

  GeneratedColumn<String> get boxesJson =>
      $composableBuilder(column: $table.boxesJson, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => column);
}

class $$HandwritingsTableTableManager extends RootTableManager<
    _$AppDb,
    $HandwritingsTable,
    Handwriting,
    $$HandwritingsTableFilterComposer,
    $$HandwritingsTableOrderingComposer,
    $$HandwritingsTableAnnotationComposer,
    $$HandwritingsTableCreateCompanionBuilder,
    $$HandwritingsTableUpdateCompanionBuilder,
    (Handwriting, BaseReferences<_$AppDb, $HandwritingsTable, Handwriting>),
    Handwriting,
    PrefetchHooks Function()> {
  $$HandwritingsTableTableManager(_$AppDb db, $HandwritingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HandwritingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HandwritingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HandwritingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> assetPath = const Value.absent(),
            Value<String> ocrText = const Value.absent(),
            Value<String?> boxesJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> model = const Value.absent(),
            Value<double?> confidence = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              HandwritingsCompanion(
            assetPath: assetPath,
            ocrText: ocrText,
            boxesJson: boxesJson,
            status: status,
            model: model,
            confidence: confidence,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String assetPath,
            required String ocrText,
            Value<String?> boxesJson = const Value.absent(),
            required String status,
            Value<String?> model = const Value.absent(),
            Value<double?> confidence = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              HandwritingsCompanion.insert(
            assetPath: assetPath,
            ocrText: ocrText,
            boxesJson: boxesJson,
            status: status,
            model: model,
            confidence: confidence,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$HandwritingsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $HandwritingsTable,
    Handwriting,
    $$HandwritingsTableFilterComposer,
    $$HandwritingsTableOrderingComposer,
    $$HandwritingsTableAnnotationComposer,
    $$HandwritingsTableCreateCompanionBuilder,
    $$HandwritingsTableUpdateCompanionBuilder,
    (Handwriting, BaseReferences<_$AppDb, $HandwritingsTable, Handwriting>),
    Handwriting,
    PrefetchHooks Function()>;
typedef $$SyncLogsTableCreateCompanionBuilder = SyncLogsCompanion Function({
  Value<int> seq,
  Value<String?> deviceId,
  required String entity,
  required String entityId,
  required String op,
  Value<String?> hash,
  required String ts,
  Value<String?> body,
});
typedef $$SyncLogsTableUpdateCompanionBuilder = SyncLogsCompanion Function({
  Value<int> seq,
  Value<String?> deviceId,
  Value<String> entity,
  Value<String> entityId,
  Value<String> op,
  Value<String?> hash,
  Value<String> ts,
  Value<String?> body,
});

class $$SyncLogsTableFilterComposer extends Composer<_$AppDb, $SyncLogsTable> {
  $$SyncLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
      column: $table.seq, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entity => $composableBuilder(
      column: $table.entity, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityId => $composableBuilder(
      column: $table.entityId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get op => $composableBuilder(
      column: $table.op, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hash => $composableBuilder(
      column: $table.hash, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ts => $composableBuilder(
      column: $table.ts, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(
      column: $table.body, builder: (column) => ColumnFilters(column));
}

class $$SyncLogsTableOrderingComposer
    extends Composer<_$AppDb, $SyncLogsTable> {
  $$SyncLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
      column: $table.seq, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entity => $composableBuilder(
      column: $table.entity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityId => $composableBuilder(
      column: $table.entityId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get op => $composableBuilder(
      column: $table.op, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hash => $composableBuilder(
      column: $table.hash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ts => $composableBuilder(
      column: $table.ts, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body => $composableBuilder(
      column: $table.body, builder: (column) => ColumnOrderings(column));
}

class $$SyncLogsTableAnnotationComposer
    extends Composer<_$AppDb, $SyncLogsTable> {
  $$SyncLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get entity =>
      $composableBuilder(column: $table.entity, builder: (column) => column);

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);

  GeneratedColumn<String> get ts =>
      $composableBuilder(column: $table.ts, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$SyncLogsTableTableManager extends RootTableManager<
    _$AppDb,
    $SyncLogsTable,
    SyncLog,
    $$SyncLogsTableFilterComposer,
    $$SyncLogsTableOrderingComposer,
    $$SyncLogsTableAnnotationComposer,
    $$SyncLogsTableCreateCompanionBuilder,
    $$SyncLogsTableUpdateCompanionBuilder,
    (SyncLog, BaseReferences<_$AppDb, $SyncLogsTable, SyncLog>),
    SyncLog,
    PrefetchHooks Function()> {
  $$SyncLogsTableTableManager(_$AppDb db, $SyncLogsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> seq = const Value.absent(),
            Value<String?> deviceId = const Value.absent(),
            Value<String> entity = const Value.absent(),
            Value<String> entityId = const Value.absent(),
            Value<String> op = const Value.absent(),
            Value<String?> hash = const Value.absent(),
            Value<String> ts = const Value.absent(),
            Value<String?> body = const Value.absent(),
          }) =>
              SyncLogsCompanion(
            seq: seq,
            deviceId: deviceId,
            entity: entity,
            entityId: entityId,
            op: op,
            hash: hash,
            ts: ts,
            body: body,
          ),
          createCompanionCallback: ({
            Value<int> seq = const Value.absent(),
            Value<String?> deviceId = const Value.absent(),
            required String entity,
            required String entityId,
            required String op,
            Value<String?> hash = const Value.absent(),
            required String ts,
            Value<String?> body = const Value.absent(),
          }) =>
              SyncLogsCompanion.insert(
            seq: seq,
            deviceId: deviceId,
            entity: entity,
            entityId: entityId,
            op: op,
            hash: hash,
            ts: ts,
            body: body,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncLogsTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $SyncLogsTable,
    SyncLog,
    $$SyncLogsTableFilterComposer,
    $$SyncLogsTableOrderingComposer,
    $$SyncLogsTableAnnotationComposer,
    $$SyncLogsTableCreateCompanionBuilder,
    $$SyncLogsTableUpdateCompanionBuilder,
    (SyncLog, BaseReferences<_$AppDb, $SyncLogsTable, SyncLog>),
    SyncLog,
    PrefetchHooks Function()>;
typedef $$FtsNotesTableCreateCompanionBuilder = FtsNotesCompanion Function({
  required String title,
  required String body,
  required String tags,
  required String ocr,
  required String path,
  Value<int> rowid,
});
typedef $$FtsNotesTableUpdateCompanionBuilder = FtsNotesCompanion Function({
  Value<String> title,
  Value<String> body,
  Value<String> tags,
  Value<String> ocr,
  Value<String> path,
  Value<int> rowid,
});

class $$FtsNotesTableFilterComposer extends Composer<_$AppDb, $FtsNotesTable> {
  $$FtsNotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(
      column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ocr => $composableBuilder(
      column: $table.ocr, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnFilters(column));
}

class $$FtsNotesTableOrderingComposer
    extends Composer<_$AppDb, $FtsNotesTable> {
  $$FtsNotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body => $composableBuilder(
      column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ocr => $composableBuilder(
      column: $table.ocr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnOrderings(column));
}

class $$FtsNotesTableAnnotationComposer
    extends Composer<_$AppDb, $FtsNotesTable> {
  $$FtsNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);

  GeneratedColumn<String> get ocr =>
      $composableBuilder(column: $table.ocr, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);
}

class $$FtsNotesTableTableManager extends RootTableManager<
    _$AppDb,
    $FtsNotesTable,
    FtsNote,
    $$FtsNotesTableFilterComposer,
    $$FtsNotesTableOrderingComposer,
    $$FtsNotesTableAnnotationComposer,
    $$FtsNotesTableCreateCompanionBuilder,
    $$FtsNotesTableUpdateCompanionBuilder,
    (FtsNote, BaseReferences<_$AppDb, $FtsNotesTable, FtsNote>),
    FtsNote,
    PrefetchHooks Function()> {
  $$FtsNotesTableTableManager(_$AppDb db, $FtsNotesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FtsNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FtsNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FtsNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> title = const Value.absent(),
            Value<String> body = const Value.absent(),
            Value<String> tags = const Value.absent(),
            Value<String> ocr = const Value.absent(),
            Value<String> path = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FtsNotesCompanion(
            title: title,
            body: body,
            tags: tags,
            ocr: ocr,
            path: path,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String title,
            required String body,
            required String tags,
            required String ocr,
            required String path,
            Value<int> rowid = const Value.absent(),
          }) =>
              FtsNotesCompanion.insert(
            title: title,
            body: body,
            tags: tags,
            ocr: ocr,
            path: path,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$FtsNotesTableProcessedTableManager = ProcessedTableManager<
    _$AppDb,
    $FtsNotesTable,
    FtsNote,
    $$FtsNotesTableFilterComposer,
    $$FtsNotesTableOrderingComposer,
    $$FtsNotesTableAnnotationComposer,
    $$FtsNotesTableCreateCompanionBuilder,
    $$FtsNotesTableUpdateCompanionBuilder,
    (FtsNote, BaseReferences<_$AppDb, $FtsNotesTable, FtsNote>),
    FtsNote,
    PrefetchHooks Function()>;

class $AppDbManager {
  final _$AppDb _db;
  $AppDbManager(this._db);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$AssetsTableTableManager get assets =>
      $$AssetsTableTableManager(_db, _db.assets);
  $$EdgesTableTableManager get edges =>
      $$EdgesTableTableManager(_db, _db.edges);
  $$HandwritingsTableTableManager get handwritings =>
      $$HandwritingsTableTableManager(_db, _db.handwritings);
  $$SyncLogsTableTableManager get syncLogs =>
      $$SyncLogsTableTableManager(_db, _db.syncLogs);
  $$FtsNotesTableTableManager get ftsNotes =>
      $$FtsNotesTableTableManager(_db, _db.ftsNotes);
}
