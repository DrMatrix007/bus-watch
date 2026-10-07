import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BusStop', () {
    const location = GeoPoint(latitude: 32.0853, longitude: 34.7818);

    test('equality is based on all fields', () {
      const a = BusStop(
        id: '1',
        stopCode: 12345,
        name: 'Rabin Square',
        city: 'Tel Aviv-Yafo',
        location: location,
      );
      const b = BusStop(
        id: '1',
        stopCode: 12345,
        name: 'Rabin Square',
        city: 'Tel Aviv-Yafo',
        location: location,
      );
      const c = BusStop(
        id: '2',
        stopCode: 12345,
        name: 'Rabin Square',
        city: 'Tel Aviv-Yafo',
        location: location,
      );

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('supports a null stopCode and city', () {
      const stop = BusStop(
        id: '1',
        stopCode: null,
        name: 'Rabin Square',
        city: null,
        location: location,
      );

      expect(stop.stopCode, isNull);
      expect(stop.city, isNull);
    });
  });
}
