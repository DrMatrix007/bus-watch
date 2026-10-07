import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoPoint', () {
    test('equality is based on latitude and longitude', () {
      const a = GeoPoint(latitude: 32.0853, longitude: 34.7818);
      const b = GeoPoint(latitude: 32.0853, longitude: 34.7818);
      const c = GeoPoint(latitude: 31.7683, longitude: 35.2137);

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('distanceInMetersTo is zero for the same point', () {
      const point = GeoPoint(latitude: 32.0853, longitude: 34.7818);

      expect(point.distanceInMetersTo(point), 0);
    });

    test('distanceInMetersTo matches the known Tel Aviv to Jerusalem distance', () {
      const telAviv = GeoPoint(latitude: 32.0853, longitude: 34.7818);
      const jerusalem = GeoPoint(latitude: 31.7683, longitude: 35.2137);

      final distance = telAviv.distanceInMetersTo(jerusalem);

      expect(distance, closeTo(54000, 3000));
    });

    test('distanceInMetersTo matches a one-thousandth of a degree of latitude', () {
      const a = GeoPoint(latitude: 32, longitude: 34.7818);
      const b = GeoPoint(latitude: 32.001, longitude: 34.7818);

      final distance = a.distanceInMetersTo(b);

      expect(distance, closeTo(111.32, 1));
    });

    test('distanceInMetersTo is symmetric', () {
      const telAviv = GeoPoint(latitude: 32.0853, longitude: 34.7818);
      const jerusalem = GeoPoint(latitude: 31.7683, longitude: 35.2137);

      expect(
        telAviv.distanceInMetersTo(jerusalem),
        closeTo(jerusalem.distanceInMetersTo(telAviv), 0.001),
      );
    });
  });
}
