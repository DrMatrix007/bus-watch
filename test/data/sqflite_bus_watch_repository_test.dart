import 'package:bus_watch/data/sqflite_bus_watch_repository.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late SqfliteBusWatchRepository repository;

  const stop = BusStop(
    id: 'stop-1',
    stopCode: 12345,
    name: 'Rabin Square',
    city: 'Tel Aviv-Yafo',
    location: GeoPoint(latitude: 32.0853, longitude: 34.7818),
  );
  const line = BusLine(
    lineRef: '1',
    routeShortName: '5',
    routeLongName: 'Central Station - Port',
    agencyName: 'Dan',
    operatorRef: 5,
  );
  final createdAt = DateTime.utc(2026, 1, 1, 8, 0, 0);

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await SqfliteBusWatchRepository.createSchema(db);
    repository = SqfliteBusWatchRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('getAll on an empty table returns an empty list', () async {
    expect(await repository.getAll(), isEmpty);
  });

  test('add then getAll round-trips a watch with a custom reminder interval', () async {
    final watch = BusWatch(
      id: 'watch-1',
      stop: stop,
      line: line,
      enabled: true,
      createdAt: createdAt,
      reminderIntervalSeconds: 45,
    );

    await repository.add(watch);

    final stored = await repository.getAll();
    expect(stored, equals([watch]));
    expect(stored.single.reminderIntervalSeconds, 45);
  });

  test('add then getAll round-trips a watch', () async {
    final watch = BusWatch(
      id: 'watch-1',
      stop: stop,
      line: line,
      enabled: false,
      createdAt: createdAt,
    );

    await repository.add(watch);

    expect(await repository.getAll(), equals([watch]));
  });

  test('update changes a field and getAll reflects it', () async {
    final watch = BusWatch(
      id: 'watch-1',
      stop: stop,
      line: line,
      enabled: true,
      createdAt: createdAt,
    );
    await repository.add(watch);

    final updated = BusWatch(
      id: watch.id,
      stop: watch.stop,
      line: watch.line,
      enabled: false,
      createdAt: watch.createdAt,
    );
    await repository.update(updated);

    expect(await repository.getAll(), equals([updated]));
  });

  test('delete removes a row', () async {
    final watch = BusWatch(
      id: 'watch-1',
      stop: stop,
      line: line,
      enabled: true,
      createdAt: createdAt,
    );
    await repository.add(watch);

    await repository.delete(watch.id);

    expect(await repository.getAll(), isEmpty);
  });
}
