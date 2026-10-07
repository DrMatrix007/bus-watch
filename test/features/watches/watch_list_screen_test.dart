import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/data/bus_tracking_service.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/notification_service.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:bus_watch/features/watches/watch_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';

class _FakeBusWatchRepository implements BusWatchRepository {
  _FakeBusWatchRepository(this._watches);

  List<BusWatch> _watches;
  BusWatch? lastUpdated;

  @override
  Future<List<BusWatch>> getAll() async => _watches;

  @override
  Future<void> add(BusWatch watch) async => _watches = [..._watches, watch];

  @override
  Future<void> update(BusWatch watch) async {
    lastUpdated = watch;
    _watches = [
      for (final existing in _watches) existing.id == watch.id ? watch : existing,
    ];
  }

  @override
  Future<void> delete(String id) async {
    _watches = _watches.where((w) => w.id != id).toList();
  }
}

class _MockHttpClient extends Mock implements http.Client {}

class _FakeBusTrackingService implements BusTrackingService {
  final stoppedWatchIds = <String>[];
  final startedWatches = <BusWatch>[];

  @override
  Future<bool> isTracking(String watchId) async => false;

  @override
  Future<void> startTracking(BusWatch watch) async {
    startedWatches.add(watch);
  }

  @override
  Future<void> stopTracking(String watchId) async {
    stoppedWatchIds.add(watchId);
  }
}

class _FakeNotificationService implements NotificationService {
  final watchStartedCalls = <(int, String, String)>[];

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
    watchStartedCalls.add((id, title, body));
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

const _stop = BusStop(
  id: 'stop-1',
  stopCode: 101,
  name: 'Rabin Square',
  city: 'Tel Aviv',
  location: GeoPoint(latitude: 32.0853, longitude: 34.7818),
);

const _line = BusLine(
  lineRef: 'line-1',
  routeShortName: '5',
  routeLongName: 'Central Station - Port',
  agencyName: 'Dan',
  operatorRef: 3,
);

final _watch = BusWatch(
  id: 'watch-1',
  stop: _stop,
  line: _line,
  enabled: true,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  late _MockHttpClient httpClient;
  late _FakeBusTrackingService trackingService;
  late _FakeNotificationService notificationService;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    httpClient = _MockHttpClient();
    trackingService = _FakeBusTrackingService();
    notificationService = _FakeNotificationService();
    when(() => httpClient.get(any(), headers: any(named: 'headers'))).thenAnswer(
      (_) async => http.Response('{"errors": null, "timestamp": "2026-01-01T00:00:00+00:00", "visits": {}}', 200),
    );
  });

  Widget wrap(BusWatchRepository repository) {
    return ProviderScope(
      overrides: [
        busWatchRepositoryProvider.overrideWith((ref) async => repository),
        httpClientProvider.overrideWithValue(httpClient),
        busTrackingServiceProvider.overrideWith(
          (ref) async => trackingService as BusTrackingService,
        ),
        notificationServiceProvider.overrideWithValue(notificationService),
      ],
      child: const MaterialApp(home: WatchListScreen()),
    );
  }

  testWidgets('shows empty state when there are no watches', (tester) async {
    await tester.pumpWidget(wrap(_FakeBusWatchRepository([])));
    await tester.pump();
    await tester.pump();

    expect(find.text('No watches yet'), findsOneWidget);
  });

  testWidgets('renders a watch as a card with its details', (tester) async {
    await tester.pumpWidget(wrap(_FakeBusWatchRepository([_watch])));
    await tester.pump();
    await tester.pump();

    expect(find.text('5'), findsOneWidget);
    expect(find.text('Central Station - Port'), findsOneWidget);
    expect(find.textContaining('Rabin Square'), findsOneWidget);
  });

  testWidgets('shows upcoming arrival times fetched for the watch', (tester) async {
    when(() => httpClient.get(any(), headers: any(named: 'headers'))).thenAnswer(
      (_) async => http.Response('''
{
  "errors": null,
  "timestamp": "2026-01-01T07:00:00+00:00",
  "visits": {
    "101": [
      {"line_name": "5", "operator_id": "3", "eta": "2026-01-01 07:05:00+00:00", "location": null},
      {"line_name": "5", "operator_id": "3", "eta": "2026-01-01 07:20:00+00:00", "location": null}
    ]
  }
}
''', 200),
    );

    await tester.pumpWidget(wrap(_FakeBusWatchRepository([_watch])));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Next:'), findsOneWidget);
  });

  testWidgets('shows a message when there are no upcoming arrivals', (tester) async {
    await tester.pumpWidget(wrap(_FakeBusWatchRepository([_watch])));
    await tester.pump();
    await tester.pump();

    expect(find.text('No upcoming arrivals right now'), findsOneWidget);
  });

  testWidgets('toggling the switch calls repository.update', (tester) async {
    final repository = _FakeBusWatchRepository([_watch]);
    await tester.pumpWidget(wrap(repository));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();

    expect(repository.lastUpdated?.id, 'watch-1');
    expect(repository.lastUpdated?.enabled, isFalse);
    expect(trackingService.stoppedWatchIds, ['watch-1']);
  });

  testWidgets('tapping delete removes the watch and stops tracking it', (tester) async {
    final repository = _FakeBusWatchRepository([_watch]);
    await tester.pumpWidget(wrap(repository));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump();

    final watches = await repository.getAll();
    expect(watches, isEmpty);
    expect(trackingService.stoppedWatchIds, ['watch-1']);
  });

  testWidgets('turning a watch back on notifies and restarts tracking', (tester) async {
    final disabledWatch = BusWatch(
      id: _watch.id,
      stop: _watch.stop,
      line: _watch.line,
      enabled: false,
      createdAt: _watch.createdAt,
    );
    final repository = _FakeBusWatchRepository([disabledWatch]);
    await tester.pumpWidget(wrap(repository));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();

    expect(repository.lastUpdated?.enabled, isTrue);
    expect(trackingService.startedWatches.single.id, 'watch-1');
    expect(notificationService.watchStartedCalls, hasLength(1));
    final (_, title, body) = notificationService.watchStartedCalls.single;
    expect(title, contains('5'));
    expect(body, contains('Rabin Square'));
  });

  testWidgets('dragging the reminder interval slider updates the stored interval', (tester) async {
    final repository = _FakeBusWatchRepository([_watch]);
    await tester.pumpWidget(wrap(repository));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Reminder every 5m'), findsOneWidget);

    await tester.drag(find.byType(Slider), const Offset(-1000, 0));
    await tester.pump();
    await tester.pump();

    expect(repository.lastUpdated?.reminderIntervalSeconds, BusWatch.minReminderIntervalSeconds);
    expect(find.textContaining('Reminder every 10s'), findsOneWidget);
  });
}
