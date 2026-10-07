import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/in_memory_bus_watch_repository.dart';
import 'package:bus_watch/data/location_service.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:bus_watch/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocationService implements LocationService {
  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<GeoPoint?> getCurrentLocation() async => null;

  @override
  Stream<GeoPoint> watchPosition() => const Stream.empty();
}

void main() {
  testWidgets('shows the app shell with Watches and Map tabs', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          busWatchRepositoryProvider.overrideWith(
            (ref) async => InMemoryBusWatchRepository() as BusWatchRepository,
          ),
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
        ],
        child: const BusWatchApp(),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Watches'), findsWidgets);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('No watches yet'), findsOneWidget);
  });
}
