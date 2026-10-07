import 'package:bus_watch/data/bus_tracking_service.dart';
import 'package:bus_watch/data/tracked_watch_store.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class FlutterBackgroundTrackingService implements BusTrackingService {
  FlutterBackgroundTrackingService(this._trackedWatchStore);

  final TrackedWatchStore _trackedWatchStore;

  @override
  Future<bool> isTracking(String watchId) async {
    return (await _trackedWatchStore.getTrackedWatchIds()).contains(watchId);
  }

  @override
  Future<void> startTracking(BusWatch watch) async {
    await _trackedWatchStore.addTrackedWatchId(watch.id);

    final service = FlutterBackgroundService();
    if (!await service.isRunning()) {
      await service.startService();
    }
    service.invoke('trackWatch', {'watchId': watch.id});
  }

  @override
  Future<void> stopTracking(String watchId) async {
    await _trackedWatchStore.removeTrackedWatchId(watchId);

    final service = FlutterBackgroundService();
    if (await service.isRunning()) {
      service.invoke('stopWatch', {'watchId': watchId});
    }
  }
}
