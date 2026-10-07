import 'package:bus_watch/data/sqflite_tracked_watch_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late SqfliteTrackedWatchStore store;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await SqfliteTrackedWatchStore.createSchema(db);
    store = SqfliteTrackedWatchStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('getTrackedWatchIds returns an empty set when nothing is tracked', () async {
    expect(await store.getTrackedWatchIds(), isEmpty);
  });

  test('addTrackedWatchId makes the id appear in the set', () async {
    await store.addTrackedWatchId('watch-1');

    expect(await store.getTrackedWatchIds(), {'watch-1'});
  });

  test('addTrackedWatchId with the same id twice does not duplicate it', () async {
    await store.addTrackedWatchId('watch-1');
    await store.addTrackedWatchId('watch-1');

    expect(await store.getTrackedWatchIds(), {'watch-1'});
  });

  test('multiple distinct ids can be tracked at once', () async {
    await store.addTrackedWatchId('watch-1');
    await store.addTrackedWatchId('watch-2');

    expect(await store.getTrackedWatchIds(), {'watch-1', 'watch-2'});
  });

  test('removeTrackedWatchId removes one id and leaves the others', () async {
    await store.addTrackedWatchId('watch-1');
    await store.addTrackedWatchId('watch-2');
    await store.removeTrackedWatchId('watch-1');

    expect(await store.getTrackedWatchIds(), {'watch-2'});
  });

  test('removeTrackedWatchId on a non-existent id is a no-op', () async {
    await store.addTrackedWatchId('watch-1');
    await store.removeTrackedWatchId('watch-missing');

    expect(await store.getTrackedWatchIds(), {'watch-1'});
  });
}
