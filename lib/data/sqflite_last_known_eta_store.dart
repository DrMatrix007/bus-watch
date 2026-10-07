import 'package:bus_watch/data/last_known_eta_store.dart';
import 'package:sqflite/sqflite.dart';

class SqfliteLastKnownEtaStore implements LastKnownEtaStore {
  SqfliteLastKnownEtaStore(this._db);

  final Database _db;

  static const tableName = 'last_known_etas';

  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE $tableName (
        watch_id TEXT PRIMARY KEY,
        eta TEXT NOT NULL
      )
    ''');
  }

  @override
  Future<DateTime?> getLastKnownEta(String watchId) async {
    final rows = await _db.query(tableName, where: 'watch_id = ?', whereArgs: [watchId]);
    if (rows.isEmpty) return null;
    return DateTime.parse(rows.first['eta'] as String);
  }

  @override
  Future<void> recordEta(String watchId, DateTime eta) async {
    await _db.insert(tableName, {
      'watch_id': watchId,
      'eta': eta.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
