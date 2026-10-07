import 'package:bus_watch/domain/services/eta_change_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final detector = EtaChangeDetector();

  test('is false when there is no previously notified eta', () {
    final changed = detector.hasChangedSignificantly(
      lastNotifiedEta: null,
      currentEta: DateTime.utc(2026, 1, 1, 12, 0),
    );

    expect(changed, isFalse);
  });

  test('is false when the eta shifted by exactly the tolerance', () {
    final changed = detector.hasChangedSignificantly(
      lastNotifiedEta: DateTime.utc(2026, 1, 1, 12, 0),
      currentEta: DateTime.utc(2026, 1, 1, 12, 1),
      tolerance: const Duration(minutes: 1),
    );

    expect(changed, isFalse);
  });

  test('is true when the eta shifted later by more than the tolerance', () {
    final changed = detector.hasChangedSignificantly(
      lastNotifiedEta: DateTime.utc(2026, 1, 1, 12, 0),
      currentEta: DateTime.utc(2026, 1, 1, 12, 3),
      tolerance: const Duration(minutes: 1),
    );

    expect(changed, isTrue);
  });

  test('is true when the eta shifted earlier by more than the tolerance', () {
    final changed = detector.hasChangedSignificantly(
      lastNotifiedEta: DateTime.utc(2026, 1, 1, 12, 5),
      currentEta: DateTime.utc(2026, 1, 1, 12, 1),
      tolerance: const Duration(minutes: 1),
    );

    expect(changed, isTrue);
  });

  test('uses a one minute tolerance by default', () {
    final changed = detector.hasChangedSignificantly(
      lastNotifiedEta: DateTime.utc(2026, 1, 1, 12, 0),
      currentEta: DateTime.utc(2026, 1, 1, 12, 1, 30),
    );

    expect(changed, isTrue);
  });
}
