import 'package:bus_watch/data/last_known_eta_store.dart';

class InMemoryLastKnownEtaStore implements LastKnownEtaStore {
  final Map<String, DateTime> _lastKnownEta = {};

  @override
  Future<DateTime?> getLastKnownEta(String watchId) async => _lastKnownEta[watchId];

  @override
  Future<void> recordEta(String watchId, DateTime eta) async {
    _lastKnownEta[watchId] = eta;
  }
}
