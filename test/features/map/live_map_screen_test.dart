import 'dart:convert';

import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/data/bus_tracking_service.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/favorites_store.dart';
import 'package:bus_watch/data/in_memory_bus_watch_repository.dart';
import 'package:bus_watch/data/location_service.dart';
import 'package:bus_watch/data/notification_service.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:bus_watch/features/map/live_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocationService implements LocationService {
  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<GeoPoint?> getCurrentLocation() async =>
      const GeoPoint(latitude: 32.0853, longitude: 34.7818);

  @override
  Stream<GeoPoint> watchPosition() => const Stream.empty();
}

class _MockHttpClient extends Mock implements http.Client {}

class _FakeNotificationService implements NotificationService {
  final calls = <(int, String, String)>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> showWatchStartedNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    calls.add((id, title, body));
  }

  @override
  Future<void> showCountdownNotification({
    required int id,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> showEtaChangedNotification({
    required int id,
    required String title,
    required String body,
  }) async {}
}

class _FakeBusTrackingService implements BusTrackingService {
  final startedWatches = <BusWatch>[];

  @override
  Future<bool> isTracking(String watchId) async => false;

  @override
  Future<void> startTracking(BusWatch watch) async {
    startedWatches.add(watch);
  }

  @override
  Future<void> stopTracking(String watchId) async {}
}

void main() {
  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
    SharedPreferences.setMockInitialValues({});
  });

  Future<FavoritesStore> favoritesStoreFor(http.Client httpClient) async {
    when(
      () => httpClient.put(any(), headers: any(named: 'headers'), body: any(named: 'body')),
    ).thenAnswer((_) async => http.Response('', 200));
    return FavoritesStore(await SharedPreferences.getInstance(), httpClient);
  }

  testWidgets('caps rendered nearby-stop markers at 10 even when more are returned', (
    tester,
  ) async {
    final httpClient = _MockHttpClient();
    final nearbyStops = List.generate(
      15,
      (index) => {
        'code': 'stop-$index',
        'name': {'EN': 'Stop $index'},
        'distance': 100.0 + index,
        'location': {'lat': 32.08 + index * 0.001, 'lon': 34.78 + index * 0.001},
      },
    );
    when(() => httpClient.get(any(), headers: any(named: 'headers'))).thenAnswer(
      (_) async => http.Response(jsonEncode(nearbyStops), 200),
    );

    final favoritesStore = await favoritesStoreFor(httpClient);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoritesStoreProvider.overrideWithValue(favoritesStore),
          busWatchRepositoryProvider.overrideWith(
            (ref) async => InMemoryBusWatchRepository() as BusWatchRepository,
          ),
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          httpClientProvider.overrideWithValue(httpClient),
        ],
        child: const MaterialApp(home: LiveMapScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.byIcon(Icons.location_on_outlined), findsNWidgets(10));
  });

  testWidgets(
    'shows live arrivals for a tapped nearby stop and saves a watch directly',
    (tester) async {
      final httpClient = _MockHttpClient();
      final repository = InMemoryBusWatchRepository();
      final notificationService = _FakeNotificationService();
      final trackingService = _FakeBusTrackingService();
      final nearbyStops = [
        {
          'code': '12345',
          'name': {'EN': 'Rabin Square'},
          'distance': 120.0,
          'location': {'lat': 32.081, 'lon': 34.781},
        },
      ];
      final arrivalsResponse = {
        'visits': {
          '12345': [
            {
              'line_name': '5',
              'operator_id': '3',
              'eta': '2099-01-01T10:00:00+03:00',
              'static_info': {
                'route': {
                  'destination': {
                    'name': {'EN': 'Port'},
                  },
                },
              },
            },
          ],
        },
      };

      when(() => httpClient.get(any(), headers: any(named: 'headers'))).thenAnswer((invocation) async {
        final uri = invocation.positionalArguments.first as Uri;
        if (uri.path == '/nearby') return http.Response(jsonEncode(nearbyStops), 200);
        return http.Response(jsonEncode(arrivalsResponse), 200);
      });

      final favoritesStore = await favoritesStoreFor(httpClient);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            favoritesStoreProvider.overrideWithValue(favoritesStore),
            busWatchRepositoryProvider.overrideWith(
              (ref) async => repository as BusWatchRepository,
            ),
            locationServiceProvider.overrideWithValue(_FakeLocationService()),
            httpClientProvider.overrideWithValue(httpClient),
            notificationServiceProvider.overrideWithValue(notificationService),
            busTrackingServiceProvider.overrideWith(
              (ref) async => trackingService as BusTrackingService,
            ),
          ],
          child: const MaterialApp(home: LiveMapScreen()),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byIcon(Icons.location_on_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text('5'), findsOneWidget);
      expect(find.text('Port'), findsOneWidget);

      await tester.tap(find.text('Watch this'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final watches = await repository.getAll();
      expect(watches, hasLength(1));
      expect(watches.single.stop.name, 'Rabin Square');
      expect(watches.single.line.routeShortName, '5');

      expect(notificationService.calls, hasLength(1));
      final (_, title, body) = notificationService.calls.single;
      expect(title, contains('5'));
      expect(body, contains('Rabin Square'));

      expect(trackingService.startedWatches, hasLength(1));
      expect(trackingService.startedWatches.single.line.routeShortName, '5');
    },
  );

  Future<void> pumpMap(
    WidgetTester tester, {
    required http.Client httpClient,
    required FavoritesStore favoritesStore,
    required Object stopCode,
  }) async {
    when(() => httpClient.get(any(), headers: any(named: 'headers'))).thenAnswer((invocation) async {
      final uri = invocation.positionalArguments.first as Uri;
      if (uri.path == '/nearby') {
        return http.Response(
          jsonEncode([
            {
              'code': stopCode,
              'name': {'EN': 'Rabin Square'},
              'distance': 120.0,
              'location': {'lat': 32.081, 'lon': 34.781},
            },
          ]),
          200,
        );
      }
      return http.Response(jsonEncode({'visits': {}}), 200);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoritesStoreProvider.overrideWithValue(favoritesStore),
          busWatchRepositoryProvider.overrideWith(
            (ref) async => InMemoryBusWatchRepository() as BusWatchRepository,
          ),
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          httpClientProvider.overrideWithValue(httpClient),
        ],
        child: const MaterialApp(home: LiveMapScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.location_on_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  }

  Future<FavoritesStore> freshFavoritesStore(http.Client httpClient) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    return favoritesStoreFor(httpClient);
  }

  testWidgets('favorite star toggles the stop in the favorites store', (tester) async {
    final httpClient = _MockHttpClient();
    final favoritesStore = await freshFavoritesStore(httpClient);
    await pumpMap(tester, httpClient: httpClient, favoritesStore: favoritesStore, stopCode: '12345');
    await openSheet(tester);

    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(favoritesStore.contains('12345'), isFalse);

    await tester.tap(find.byKey(const Key('favorite-button')));
    await tester.pump();
    await tester.pump();

    expect(favoritesStore.contains('12345'), isTrue);
    expect(find.byIcon(Icons.star), findsOneWidget);

    await tester.tap(find.byKey(const Key('favorite-button')));
    await tester.pump();
    await tester.pump();

    expect(favoritesStore.contains('12345'), isFalse);
    expect(find.byIcon(Icons.star_border), findsOneWidget);
  });

  testWidgets('hides the favorite star when the stop has no numeric stop code', (tester) async {
    final httpClient = _MockHttpClient();
    final favoritesStore = await freshFavoritesStore(httpClient);
    await pumpMap(tester, httpClient: httpClient, favoritesStore: favoritesStore, stopCode: 'abc');
    await openSheet(tester);

    expect(find.text('Rabin Square'), findsOneWidget);
    expect(find.byKey(const Key('favorite-button')), findsNothing);
  });

  testWidgets('shows a snackbar and keeps 10 favorites when the list is full', (tester) async {
    final httpClient = _MockHttpClient();
    final favoritesStore = await freshFavoritesStore(httpClient);
    for (var i = 0; i < 10; i++) {
      await favoritesStore.toggle((id: 'fav-$i', name: 'Fav $i'));
    }
    await pumpMap(tester, httpClient: httpClient, favoritesStore: favoritesStore, stopCode: '12345');
    await openSheet(tester);

    await tester.tap(find.byKey(const Key('favorite-button')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Favorites list is full (10)'), findsOneWidget);
    expect(favoritesStore.contains('12345'), isFalse);
    for (var i = 0; i < 10; i++) {
      expect(favoritesStore.contains('fav-$i'), isTrue);
    }
  });

  testWidgets('pair dialog rejects an invalid code, sends nothing, and stays open', (tester) async {
    final httpClient = _MockHttpClient();
    final favoritesStore = await freshFavoritesStore(httpClient);
    await pumpMap(tester, httpClient: httpClient, favoritesStore: favoritesStore, stopCode: '12345');

    await tester.tap(find.byKey(const Key('pair-watch-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byKey(const Key('pair-code-field')), 'nope');
    await tester.tap(find.byKey(const Key('pair-save-button')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Invalid code'), findsOneWidget);
    expect(find.byKey(const Key('pair-code-field')), findsOneWidget);
    expect(favoritesStore.pairCode, isNull);
    verifyNever(() => httpClient.put(any(), headers: any(named: 'headers'), body: any(named: 'body')));
  });

  testWidgets('pair dialog accepts a dashed code, closes, saves it, pushes, and shows Watch paired', (
    tester,
  ) async {
    final httpClient = _MockHttpClient();
    final favoritesStore = await freshFavoritesStore(httpClient);
    await pumpMap(tester, httpClient: httpClient, favoritesStore: favoritesStore, stopCode: '12345');

    await tester.tap(find.byKey(const Key('pair-watch-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byKey(const Key('pair-code-field')), 'K7M2P-9X4QR');
    await tester.tap(find.byKey(const Key('pair-save-button')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('pair-code-field')), findsNothing);
    expect(find.text('Watch paired'), findsOneWidget);
    expect(favoritesStore.pairCode, 'k7m2p9x4qr');
    verify(
      () => httpClient.put(any(), headers: any(named: 'headers'), body: any(named: 'body')),
    ).called(1);
  });
}
