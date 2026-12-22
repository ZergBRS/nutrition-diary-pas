import 'dart:convert';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'models.dart';

/// Authoritative local data plus a durable transactional FIFO outbox.
class LocalStore {
  final Database db;
  LocalStore(this.db);
  static Future<LocalStore> open({
    DatabaseFactory? factory,
    String? databasePath,
    bool privateConnection = false,
  }) async {
    final f = factory ?? databaseFactory;
    final location =
        databasePath ??
        path.join(await f.getDatabasesPath(), 'calorie_diary_flutter.db');
    final db = await f.openDatabase(
      location,
      options: OpenDatabaseOptions(
        singleInstance: !privateConnection,
        version: 1,
        onConfigure: (db) async {
          await db.rawQuery('PRAGMA journal_mode=WAL');
          await db.execute('PRAGMA busy_timeout=5000');
        },
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE entries(owner TEXT NOT NULL,id TEXT NOT NULL,payload TEXT NOT NULL,deleted INTEGER NOT NULL DEFAULT 0,PRIMARY KEY(owner,id))',
          );
          await db.execute(
            'CREATE TABLE goals(owner TEXT PRIMARY KEY,payload TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE outbox(seq INTEGER PRIMARY KEY AUTOINCREMENT,owner TEXT NOT NULL,opId TEXT NOT NULL UNIQUE,kind TEXT NOT NULL,entity TEXT NOT NULL,body TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE settings(key TEXT PRIMARY KEY,value TEXT NOT NULL)',
          );
        },
      ),
    );
    return LocalStore(db);
  }

  Future<String?> setting(String key) async {
    final rows = await db.query('settings', where: 'key=?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.single['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<DiarySnapshot> read(String owner) async {
    return db.transaction((tx) async {
      final e = await tx.query(
        'entries',
        where: 'owner=? AND deleted=0',
        whereArgs: [owner],
      );
      final g = await tx.query('goals', where: 'owner=?', whereArgs: [owner]);
      return DiarySnapshot(
        e
            .map(
              (row) => FoodEntry.fromJson(
                jsonDecode(row['payload'] as String) as Map<String, dynamic>,
              ),
            )
            .toList(),
        g.isEmpty
            ? const Goals()
            : Goals.fromJson(
                jsonDecode(g.single['payload'] as String)
                    as Map<String, dynamic>,
              ),
      );
    });
  }

  Future<void> _queue(
    Transaction tx,
    String owner,
    String kind,
    String id,
    String body,
  ) async {
    if (owner == Session.guest.owner) return;
    await tx.insert('outbox', {
      'owner': owner,
      'opId': const Uuid().v4(),
      'kind': kind,
      'entity': id,
      'body': body,
    });
  }

  Future<void> save(String owner, FoodEntry entry) =>
      db.transaction((tx) async {
        final body = jsonEncode(entry.toJson());
        await tx.insert('entries', {
          'owner': owner,
          'id': entry.id,
          'payload': body,
          'deleted': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await _queue(tx, owner, 'upsert', entry.id, body);
      });
  Future<void> delete(String owner, String id) => db.transaction((tx) async {
    if (owner == Session.guest.owner) {
      await tx.delete(
        'entries',
        where: 'owner=? AND id=?',
        whereArgs: [owner, id],
      );
      return;
    }
    await tx.update(
      'entries',
      {'deleted': 1},
      where: 'owner=? AND id=?',
      whereArgs: [owner, id],
    );
    await _queue(tx, owner, 'delete', id, '{}');
  });
  Future<void> saveGoals(String owner, Goals goals) =>
      db.transaction((tx) async {
        final body = jsonEncode(goals.toJson());
        await tx.insert('goals', {
          'owner': owner,
          'payload': body,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await _queue(tx, owner, 'goals', 'goals', body);
      });
  Future<List<PendingOperation>> pending(String owner) async {
    final rows = await db.query(
      'outbox',
      where: 'owner=?',
      whereArgs: [owner],
      orderBy: 'seq',
    );
    return rows
        .map(
          (r) => PendingOperation(
            r['seq'] as int,
            r['opId'] as String,
            r['kind'] as String,
            r['entity'] as String,
            r['body'] as String,
          ),
        )
        .toList();
  }

  Future<void> acknowledge(String owner, int seq) async {
    await db.delete(
      'outbox',
      where: 'owner=? AND seq=?',
      whereArgs: [owner, seq],
    );
  }

  /// Preserve edits made locally while the remote GET was in flight.
  Future<void> merge(String owner, DiarySnapshot remote) => db.transaction((
    tx,
  ) async {
    final dirty = await tx.query(
      'outbox',
      where: 'owner=?',
      whereArgs: [owner],
    );
    final ids = dirty
        .where((r) => r['kind'] != 'goals')
        .map((r) => r['entity'] as String)
        .toSet();
    // Compare against the current transaction, not a prior in-memory snapshot:
    // the background worker or a local edit may have changed the store.
    final rows = await tx.query(
      'entries',
      columns: ['id', 'payload', 'deleted'],
      where: 'owner=?',
      whereArgs: [owner],
    );
    final remaining = {for (final row in rows) row['id'] as String: row};
    final batch = tx.batch();
    for (final entry in remote.entries) {
      if (ids.contains(entry.id)) continue;
      final existing = remaining.remove(entry.id);
      final payload = jsonEncode(entry.toJson());
      if (existing?['deleted'] == 0 && existing?['payload'] == payload) {
        continue;
      }
      batch.insert('entries', {
        'owner': owner,
        'id': entry.id,
        'payload': payload,
        'deleted': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final id in remaining.keys) {
      if (!ids.contains(id)) {
        batch.delete(
          'entries',
          where: 'owner=? AND id=?',
          whereArgs: [owner, id],
        );
      }
    }
    if (!dirty.any((r) => r['kind'] == 'goals')) {
      final goals = await tx.query(
        'goals',
        columns: ['payload'],
        where: 'owner=?',
        whereArgs: [owner],
      );
      final payload = jsonEncode(remote.goals.toJson());
      if (goals.isEmpty || goals.single['payload'] != payload) {
        batch.insert('goals', {
          'owner': owner,
          'payload': payload,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    if (batch.length > 0) await batch.commit(noResult: true);
  });
  Future<void> close() => db.close();
}
