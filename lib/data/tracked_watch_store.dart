abstract class TrackedWatchStore {
  Future<Set<String>> getTrackedWatchIds();
  Future<void> addTrackedWatchId(String watchId);
  Future<void> removeTrackedWatchId(String watchId);
}
