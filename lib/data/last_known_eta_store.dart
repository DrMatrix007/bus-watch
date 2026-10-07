abstract class LastKnownEtaStore {
  Future<DateTime?> getLastKnownEta(String watchId);
  Future<void> recordEta(String watchId, DateTime eta);
}
