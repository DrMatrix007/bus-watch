import 'package:bus_watch/domain/models/bus_watch.dart';

abstract class BusTrackingService {
  Future<bool> isTracking(String watchId);
  Future<void> startTracking(BusWatch watch);
  Future<void> stopTracking(String watchId);
}
