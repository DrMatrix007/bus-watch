import 'package:bus_watch/data/in_memory_last_known_eta_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late InMemoryLastKnownEtaStore store;

  setUp(() {
    store = InMemoryLastKnownEtaStore();
  });

  test('getLastKnownEta returns null when nothing recorded', () async {
    expect(await store.getLastKnownEta('watch-1'), isNull);
  });

  test('recordEta then getLastKnownEta returns the recorded eta', () async {
    final eta = DateTime.utc(2026, 1, 1, 8, 0, 0);

    await store.recordEta('watch-1', eta);

    expect(await store.getLastKnownEta('watch-1'), equals(eta));
  });

  test('tracks separate watches independently', () async {
    final first = DateTime.utc(2026, 1, 1, 8, 0, 0);
    final second = DateTime.utc(2026, 1, 1, 9, 0, 0);

    await store.recordEta('watch-1', first);
    await store.recordEta('watch-2', second);

    expect(await store.getLastKnownEta('watch-1'), equals(first));
    expect(await store.getLastKnownEta('watch-2'), equals(second));
  });
}
