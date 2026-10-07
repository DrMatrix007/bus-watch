import 'package:bus_watch/data/tracked_watch_store.dart';
import 'package:sqflite/sqflite.dart';

class SqfliteTrackedWatchStore implements TrackedWatchStore {
  SqfliteTrackedWatchStore(this._db);

  final Database _db;

  static const tableName = 'tracked_watch';

  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE $tableName (
        watch_id TEXT PRIMARY KEY
      )
    ''');
  }

  @override
  Future<Set<String>> getTrackedWatchIds() async {
    final rows = await _db.query(tableName);
    return rows.map((row) => row['watch_id'] as String).toSet();
  }

  @override
  Future<void> addTrackedWatchId(String watchId) async {
    await _db.insert(tableName, {
      'watch_id': watchId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> removeTrackedWatchId(String watchId) async {
    await _db.delete(tableName, where: 'watch_id = ?', whereArgs: [watchId]);
  }
}
