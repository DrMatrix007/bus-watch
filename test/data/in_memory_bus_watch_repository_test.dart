import 'package:bus_watch/data/in_memory_bus_watch_repository.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late InMemoryBusWatchRepository repository;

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

  BusWatch makeWatch(String id, {bool enabled = true}) {
    return BusWatch(
      id: id,
      stop: stop,
      line: line,
      enabled: enabled,
      createdAt: createdAt,
    );
  }

  setUp(() {
    repository = InMemoryBusWatchRepository();
  });

  test('getAll on an empty repository returns an empty list', () async {
    expect(await repository.getAll(), isEmpty);
  });

  test('add then getAll returns the added watch', () async {
    final watch = makeWatch('watch-1');

    await repository.add(watch);

    expect(await repository.getAll(), equals([watch]));
  });

  test('update changes a field and getAll reflects it', () async {
    final watch = makeWatch('watch-1', enabled: true);
    await repository.add(watch);

    final updated = makeWatch('watch-1', enabled: false);
    await repository.update(updated);

    expect(await repository.getAll(), equals([updated]));
  });

  test('delete removes a watch', () async {
    final watch = makeWatch('watch-1');
    await repository.add(watch);

    await repository.delete(watch.id);

    expect(await repository.getAll(), isEmpty);
  });
}
