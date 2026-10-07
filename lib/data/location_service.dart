import 'package:bus_watch/domain/models/geo_point.dart';

abstract class LocationService {
  Future<bool> requestPermission();
  Future<GeoPoint?> getCurrentLocation();
  Stream<GeoPoint> watchPosition();
}
