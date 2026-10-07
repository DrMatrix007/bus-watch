import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:bus_watch/domain/services/arrival_proximity_estimator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArrivalProximityEstimator.isVehicleApproaching', () {
    const stopLocation = GeoPoint(latitude: 32.0853, longitude: 34.7818);
    final estimator = ArrivalProximityEstimator();

    test('is true when the vehicle is well inside the trigger distance', () {
      const vehicleLocation = GeoPoint(latitude: 32.086, longitude: 34.7818);

      expect(
        estimator.isVehicleApproaching(
          vehicleLocation: vehicleLocation,
          stopLocation: stopLocation,
          triggerDistanceMeters: 500,
        ),
        isTrue,
      );
    });

    test('is true when the vehicle is exactly at the trigger distance', () {
      const vehicleLocation = GeoPoint(latitude: 32.09, longitude: 34.7818);
      final triggerDistanceMeters = stopLocation.distanceInMetersTo(vehicleLocation);

      expect(
        estimator.isVehicleApproaching(
          vehicleLocation: vehicleLocation,
          stopLocation: stopLocation,
          triggerDistanceMeters: triggerDistanceMeters,
        ),
        isTrue,
      );
    });

    test('is false when the vehicle is just outside the trigger distance', () {
      const vehicleLocation = GeoPoint(latitude: 31.7683, longitude: 35.2137);

      expect(
        estimator.isVehicleApproaching(
          vehicleLocation: vehicleLocation,
          stopLocation: stopLocation,
          triggerDistanceMeters: 500,
        ),
        isFalse,
      );
    });
  });
}
