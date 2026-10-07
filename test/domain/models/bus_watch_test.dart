import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BusWatch', () {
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
    final createdAt = DateTime(2026, 1, 1);

    test('equality is based on all fields', () {
      final a = BusWatch(
        id: 'watch-1',
        stop: stop,
        line: line,
        enabled: true,
        createdAt: createdAt,
      );
      final b = BusWatch(
        id: 'watch-1',
        stop: stop,
        line: line,
        enabled: true,
        createdAt: createdAt,
      );
      final c = BusWatch(
        id: 'watch-2',
        stop: stop,
        line: line,
        enabled: true,
        createdAt: createdAt,
      );

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });
  });
}
