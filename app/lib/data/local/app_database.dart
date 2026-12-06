import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Local Drift mirror + outbox for 1:1 messages (`STRICT` table).
@DataClassName('LocalMessageRow')
class LocalMessages extends Table {
  TextColumn get clientId => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get spaceId => text()();
  TextColumn get senderId => text()();
  IntColumn get seq => integer().nullable()();
  TextColumn get body => text().withLength(min: 1, max: 8000)();
  TextColumn get replyToId => text().nullable()();
  TextColumn get replyPreview => text().nullable()();
  IntColumn get createdAtUtcMs => integer()();
  IntColumn get deliveredAtUtcMs => integer().nullable()();
  IntColumn get readAtUtcMs => integer().nullable()();
  IntColumn get deletedForEveryoneAtUtcMs => integer().nullable()();
  TextColumn get deliveryStatus => text().check(
    // ignore: recursive_getters, Drift reads the getter AST to generate SQL CHECK.
    deliveryStatus.isIn(
      const <String>['sending', 'sent', 'delivered', 'read', 'failed'],
    ),
  )();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{clientId};

  @override
  bool get isStrict => true;
}

/// Local cache of call history + measured bytes for Diagnostics (`STRICT` table).
@DataClassName('LocalCallRow')
class LocalCalls extends Table {
  TextColumn get callId => text()();
  TextColumn get spaceId => text()();
  TextColumn get callType => text().check(
    // ignore: recursive_getters, Drift reads the getter AST to generate SQL CHECK.
    callType.isIn(const <String>['voice', 'video']),
  )();
  BoolColumn get isOutgoing => boolean()();
  TextColumn get outcome => text()();
  IntColumn get startedAtUtcMs => integer()();
  IntColumn get connectedAtUtcMs => integer().nullable()();
  IntColumn get endedAtUtcMs => integer().nullable()();
  IntColumn get bytesUsed => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{callId};

  @override
  List<String> get customConstraints => const <String>[
    'CHECK (bytes_used >= 0)',
  ];

  @override
  bool get isStrict => true;
}

@DriftDatabase(tables: <Type>[LocalMessages, LocalCalls])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  factory AppDatabase.persistent() {
    return AppDatabase(
      LazyDatabase(() async {
        final dir = await getApplicationSupportDirectory();
        final file = File(p.join(dir.path, 'duolink_local.sqlite'));
        return NativeDatabase.createInBackground(
          file,
          setup: (raw) {
            raw
              ..execute('PRAGMA journal_mode = WAL;')
              ..execute('PRAGMA synchronous = FULL;')
              ..execute('PRAGMA foreign_keys = ON;')
              ..execute('PRAGMA busy_timeout = 5000;');
          },
        );
      }),
    );
  }

  factory AppDatabase.memory() {
    return AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw
            ..execute('PRAGMA foreign_keys = ON;')
            ..execute('PRAGMA busy_timeout = 5000;');
        },
      ),
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_local_messages_space_seq '
        'ON local_messages (space_id, seq DESC, created_at_utc_ms DESC)',
      );
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_local_messages_server_id '
        'ON local_messages (server_id) WHERE server_id IS NOT NULL',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );
}
