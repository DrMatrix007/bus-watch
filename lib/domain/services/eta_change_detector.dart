class EtaChangeDetector {
  bool hasChangedSignificantly({
    required DateTime? lastNotifiedEta,
    required DateTime currentEta,
    Duration tolerance = const Duration(minutes: 1),
  }) {
    if (lastNotifiedEta == null) return false;
    return currentEta.difference(lastNotifiedEta).abs() > tolerance;
  }
}
