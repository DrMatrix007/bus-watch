import 'package:bus_watch/data/sqflite_bus_watch_repository.dart';
import 'package:bus_watch/data/sqflite_last_known_eta_store.dart';
import 'package:bus_watch/data/sqflite_tracked_watch_store.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

Future<Database> openAppDatabase() async {
  final directory = await getApplicationDocumentsDirectory();
  final dbPath = p.join(directory.path, 'bus_watch.db');
  return openDatabase(
    dbPath,
    version: 5,
    onCreate: (db, version) async {
      await SqfliteBusWatchRepository.createSchema(db);
      await SqfliteLastKnownEtaStore.createSchema(db);
      await SqfliteTrackedWatchStore.createSchema(db);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute(
          'ALTER TABLE ${SqfliteBusWatchRepository.tableName} '
          'ADD COLUMN reminder_interval_minutes INTEGER NOT NULL DEFAULT 5',
        );
        await SqfliteLastKnownEtaStore.createSchema(db);
        await SqfliteTrackedWatchStore.createSchema(db);
      }
      if (oldVersion < 3) {
        await db.execute('DROP TABLE IF EXISTS ${SqfliteTrackedWatchStore.tableName}');
        await SqfliteTrackedWatchStore.createSchema(db);
        await db.execute('DROP TABLE IF EXISTS notification_cooldowns');
      }
      if (oldVersion < 4) {
        await db.execute(
          'ALTER TABLE ${SqfliteBusWatchRepository.tableName} RENAME TO bus_watches_old',
        );
        await SqfliteBusWatchRepository.createSchema(db);
        await db.execute('''
          INSERT INTO ${SqfliteBusWatchRepository.tableName}
            (id, stop, line, enabled, created_at, reminder_interval_minutes)
          SELECT id, stop, line, enabled, created_at, reminder_interval_minutes
          FROM bus_watches_old
        ''');
        await db.execute('DROP TABLE bus_watches_old');
      }
      if (oldVersion < 5) {
        await db.execute(
          'ALTER TABLE ${SqfliteBusWatchRepository.tableName} RENAME TO bus_watches_old',
        );
        await SqfliteBusWatchRepository.createSchema(db);
        await db.execute('''
          INSERT INTO ${SqfliteBusWatchRepository.tableName}
            (id, stop, line, enabled, created_at, reminder_interval_seconds)
          SELECT id, stop, line, enabled, created_at, reminder_interval_minutes * 60
          FROM bus_watches_old
        ''');
        await db.execute('DROP TABLE bus_watches_old');
      }
    },
  );
}
