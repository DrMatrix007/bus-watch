import 'package:bus_watch/data/sqflite_last_known_eta_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late SqfliteLastKnownEtaStore store;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await SqfliteLastKnownEtaStore.createSchema(db);
    store = SqfliteLastKnownEtaStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('getLastKnownEta returns null when nothing recorded', () async {
    expect(await store.getLastKnownEta('watch-1'), isNull);
  });

  test('recordEta then getLastKnownEta returns the recorded eta', () async {
    final eta = DateTime.utc(2026, 1, 1, 8, 0, 0);

    await store.recordEta('watch-1', eta);

    expect(await store.getLastKnownEta('watch-1'), equals(eta));
  });

  test('recordEta again for the same watch overwrites the previous eta', () async {
    await store.recordEta('watch-1', DateTime.utc(2026, 1, 1, 8, 0, 0));
    final latest = DateTime.utc(2026, 1, 1, 9, 0, 0);

    await store.recordEta('watch-1', latest);

    expect(await store.getLastKnownEta('watch-1'), equals(latest));
  });

  test('tracks separate watches independently', () async {
    final first = DateTime.utc(2026, 1, 1, 8, 0, 0);
    final second = DateTime.utc(2026, 1, 1, 9, 0, 0);

    await store.recordEta('watch-1', first);
    await store.recordEta('watch-2', second);

    expect(await store.getLastKnownEta('watch-1'), equals(first));
    expect(await store.getLastKnownEta('watch-2'), equals(second));
  });
}
