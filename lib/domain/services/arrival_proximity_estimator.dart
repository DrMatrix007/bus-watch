import 'package:bus_watch/domain/models/geo_point.dart';

class ArrivalProximityEstimator {
  bool isVehicleApproaching({
    required GeoPoint vehicleLocation,
    required GeoPoint stopLocation,
    required double triggerDistanceMeters,
  }) {
    return vehicleLocation.distanceInMetersTo(stopLocation) <= triggerDistanceMeters;
  }
}
