import 'package:bus_watch/data/tracked_watch_store.dart';

class InMemoryTrackedWatchStore implements TrackedWatchStore {
  final Set<String> _trackedWatchIds = {};

  @override
  Future<Set<String>> getTrackedWatchIds() async => Set.of(_trackedWatchIds);

  @override
  Future<void> addTrackedWatchId(String watchId) async {
    _trackedWatchIds.add(watchId);
  }

  @override
  Future<void> removeTrackedWatchId(String watchId) async {
    _trackedWatchIds.remove(watchId);
  }
}
