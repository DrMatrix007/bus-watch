import 'package:bus_watch/data/in_memory_tracked_watch_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late InMemoryTrackedWatchStore store;

  setUp(() {
    store = InMemoryTrackedWatchStore();
  });

  test('getTrackedWatchIds returns an empty set when nothing is tracked', () async {
    expect(await store.getTrackedWatchIds(), isEmpty);
  });

  test('addTrackedWatchId makes the id appear in the set', () async {
    await store.addTrackedWatchId('watch-1');

    expect(await store.getTrackedWatchIds(), {'watch-1'});
  });

  test('addTrackedWatchId with the same id twice does not duplicate it', () async {
    await store.addTrackedWatchId('watch-1');
    await store.addTrackedWatchId('watch-1');

    expect(await store.getTrackedWatchIds(), {'watch-1'});
  });

  test('multiple distinct ids can be tracked at once', () async {
    await store.addTrackedWatchId('watch-1');
    await store.addTrackedWatchId('watch-2');

    expect(await store.getTrackedWatchIds(), {'watch-1', 'watch-2'});
  });

  test('removeTrackedWatchId removes one id and leaves the others', () async {
    await store.addTrackedWatchId('watch-1');
    await store.addTrackedWatchId('watch-2');
    await store.removeTrackedWatchId('watch-1');

    expect(await store.getTrackedWatchIds(), {'watch-2'});
  });

  test('removeTrackedWatchId on a non-existent id is a no-op', () async {
    await store.addTrackedWatchId('watch-1');
    await store.removeTrackedWatchId('watch-missing');

    expect(await store.getTrackedWatchIds(), {'watch-1'});
  });
}
