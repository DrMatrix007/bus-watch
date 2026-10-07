import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/in_memory_bus_watch_repository.dart';
import 'package:bus_watch/data/in_memory_last_known_eta_store.dart';
import 'package:bus_watch/data/in_memory_tracked_watch_store.dart';
import 'package:bus_watch/data/last_known_eta_store.dart';
import 'package:bus_watch/data/tracked_watch_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('provider graph resolves without throwing', () async {
    final container = ProviderContainer(
      overrides: [
        busWatchRepositoryProvider.overrideWith(
          (ref) async => InMemoryBusWatchRepository() as BusWatchRepository,
        ),
        lastKnownEtaStoreProvider.overrideWith(
          (ref) async => InMemoryLastKnownEtaStore() as LastKnownEtaStore,
        ),
        trackedWatchStoreProvider.overrideWith(
          (ref) async => InMemoryTrackedWatchStore() as TrackedWatchStore,
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(httpClientProvider), isNotNull);
    expect(container.read(strideApiClientProvider), isNotNull);
    expect(container.read(curlbusApiClientProvider), isNotNull);
    expect(container.read(locationServiceProvider), isNotNull);
    expect(container.read(notificationServiceProvider), isNotNull);

    final repository = await container.read(busWatchRepositoryProvider.future);
    expect(repository, isA<InMemoryBusWatchRepository>());

    final etaStore = await container.read(lastKnownEtaStoreProvider.future);
    expect(etaStore, isA<InMemoryLastKnownEtaStore>());

    final trackedWatchStore = await container.read(trackedWatchStoreProvider.future);
    expect(trackedWatchStore, isA<InMemoryTrackedWatchStore>());

    final trackingService = await container.read(busTrackingServiceProvider.future);
    expect(trackingService, isNotNull);

    final orchestrator = await container.read(busWatchCheckOrchestratorProvider.future);
    expect(orchestrator, isNotNull);
  });
}
