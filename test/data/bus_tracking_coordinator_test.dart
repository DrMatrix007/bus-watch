import 'package:bus_watch/data/bus_tracking_coordinator.dart';
import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/data/last_known_eta_store.dart';
import 'package:bus_watch/data/notification_service.dart';
import 'package:bus_watch/domain/models/arrival_prediction.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';

String _formatTime(DateTime time) => DateFormat.Hm().format(time);

class _MockCurlbusApiClient extends Mock implements CurlbusApiClient {}

class _MockLastKnownEtaStore extends Mock implements LastKnownEtaStore {}

class _MockNotificationService extends Mock implements NotificationService {}

void main() {
  late _MockCurlbusApiClient curlbusApiClient;
  late _MockLastKnownEtaStore etaStore;
  late _MockNotificationService notificationService;
  late BusTrackingCoordinator coordinator;
  late DateTime now;

  const stop = BusStop(
    id: 'stop-1',
    stopCode: 12345,
    name: 'Rabin Square',
    city: 'Tel Aviv-Yafo',
    location: GeoPoint(latitude: 32.0853, longitude: 34.7818),
  );
  const line = BusLine(
    lineRef: '17320',
    routeShortName: '5',
    routeLongName: 'Central Station - Port',
    agencyName: 'Dan',
    operatorRef: 5,
  );
  final watch = BusWatch(
    id: 'watch-1',
    stop: stop,
    line: line,
    enabled: true,
    createdAt: DateTime.utc(2026, 1, 1),
  );

  ArrivalPrediction makeArrival({
    String lineName = '5',
    String? operatorId = '5',
    required DateTime eta,
  }) {
    return ArrivalPrediction(
      lineName: lineName,
      operatorId: operatorId,
      destinationName: 'Port',
      eta: eta,
      vehicleLocation: null,
    );
  }

  setUp(() {
    curlbusApiClient = _MockCurlbusApiClient();
    etaStore = _MockLastKnownEtaStore();
    notificationService = _MockNotificationService();
    now = DateTime.utc(2026, 1, 1, 12, 0, 0);

    coordinator = BusTrackingCoordinator(
      curlbusApiClient: curlbusApiClient,
      etaStore: etaStore,
      notificationService: notificationService,
      now: () => now,
    );

    when(() => etaStore.recordEta(any(), any())).thenAnswer((_) async {});
    when(() => notificationService.showCountdownNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        )).thenAnswer((_) async {});
    when(() => notificationService.showEtaChangedNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        )).thenAnswer((_) async {});
  });

  test('stops when the stop has no stop code', () async {
    final noCodeWatch = BusWatch(
      id: 'watch-2',
      stop: const BusStop(
        id: 'stop-2',
        stopCode: null,
        name: 'Unknown Stop',
        city: null,
        location: GeoPoint(latitude: 0, longitude: 0),
      ),
      line: line,
      enabled: true,
      createdAt: watch.createdAt,
    );

    final result = await coordinator.pollOnce(noCodeWatch);

    expect(result, TrackingResult.stop);
    verifyNever(() => curlbusApiClient.fetchStopArrivals(any()));
  });

  test('stops when curlbus reports no matching arrivals', () async {
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer((_) async => []);

    final result = await coordinator.pollOnce(watch);

    expect(result, TrackingResult.stop);
  });

  test('stops when the soonest matching arrival is for a different line', () async {
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(lineName: '9', eta: now.add(const Duration(minutes: 5)))],
    );

    final result = await coordinator.pollOnce(watch);

    expect(result, TrackingResult.stop);
  });

  test('stops when the soonest matching eta has already passed', () async {
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(eta: now.subtract(const Duration(minutes: 1)))],
    );

    final result = await coordinator.pollOnce(watch);

    expect(result, TrackingResult.stop);
  });

  test('continues tracking and sends a countdown notification for an upcoming arrival', () async {
    when(() => etaStore.getLastKnownEta('watch-1')).thenAnswer((_) async => null);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(eta: now.add(const Duration(minutes: 8)))],
    );

    final result = await coordinator.pollOnce(watch);

    expect(result, TrackingResult.continueTracking);
    verify(() => notificationService.showCountdownNotification(
          id: watch.id.hashCode,
          title: any(named: 'title'),
          body: 'Arrives in about 8 min',
        )).called(1);
    verify(() => etaStore.recordEta('watch-1', now.add(const Duration(minutes: 8)))).called(1);
    verifyNever(() => notificationService.showEtaChangedNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ));
  });

  test('picks the soonest among several matching arrivals', () async {
    when(() => etaStore.getLastKnownEta('watch-1')).thenAnswer((_) async => null);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [
        makeArrival(eta: now.add(const Duration(minutes: 20))),
        makeArrival(eta: now.add(const Duration(minutes: 4))),
        makeArrival(eta: now.add(const Duration(minutes: 12))),
      ],
    );

    await coordinator.pollOnce(watch);

    verify(() => etaStore.recordEta('watch-1', now.add(const Duration(minutes: 4)))).called(1);
  });

  test('mentions the other upcoming buses in the countdown notification', () async {
    when(() => etaStore.getLastKnownEta('watch-1')).thenAnswer((_) async => null);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [
        makeArrival(eta: now.add(const Duration(minutes: 8))),
        makeArrival(eta: now.add(const Duration(minutes: 47))),
        makeArrival(eta: now.add(const Duration(minutes: 63))),
      ],
    );

    final result = await coordinator.pollOnce(watch);

    expect(result, TrackingResult.continueTracking);
    verify(() => notificationService.showCountdownNotification(
          id: watch.id.hashCode,
          title: 'Line 5 to Rabin Square (3 buses)',
          body: 'Arrives in about 8 min (also at ${_formatTime(now.add(const Duration(minutes: 47)))}, '
              '${_formatTime(now.add(const Duration(minutes: 63)))})',
        )).called(1);
    verify(() => etaStore.recordEta('watch-1', now.add(const Duration(minutes: 8)))).called(1);
  });

  test('keeps tracking using the soonest future arrival when a stale one is present', () async {
    when(() => etaStore.getLastKnownEta('watch-1')).thenAnswer((_) async => null);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [
        makeArrival(eta: now.subtract(const Duration(minutes: 1))),
        makeArrival(eta: now.add(const Duration(minutes: 8))),
      ],
    );

    final result = await coordinator.pollOnce(watch);

    expect(result, TrackingResult.continueTracking);
    verify(() => notificationService.showCountdownNotification(
          id: watch.id.hashCode,
          title: any(named: 'title'),
          body: 'Arrives in about 8 min',
        )).called(1);
    verify(() => etaStore.recordEta('watch-1', now.add(const Duration(minutes: 8)))).called(1);
  });

  test('does not send an eta-changed notification on the first observed eta', () async {
    when(() => etaStore.getLastKnownEta('watch-1')).thenAnswer((_) async => null);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(eta: now.add(const Duration(minutes: 8)))],
    );

    await coordinator.pollOnce(watch);

    verifyNever(() => notificationService.showEtaChangedNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ));
  });

  test('does not send an eta-changed notification for a small shift within tolerance', () async {
    when(() => etaStore.getLastKnownEta('watch-1'))
        .thenAnswer((_) async => now.add(const Duration(minutes: 8)));
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(eta: now.add(const Duration(minutes: 8, seconds: 30)))],
    );

    await coordinator.pollOnce(watch);

    verifyNever(() => notificationService.showEtaChangedNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ));
  });

  test('sends an eta-changed notification when the eta shifts by more than the tolerance', () async {
    when(() => etaStore.getLastKnownEta('watch-1'))
        .thenAnswer((_) async => now.add(const Duration(minutes: 8)));
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(eta: now.add(const Duration(minutes: 14)))],
    );

    await coordinator.pollOnce(watch);

    verify(() => notificationService.showEtaChangedNotification(
          id: watch.id.hashCode,
          title: any(named: 'title'),
          body: any(named: 'body'),
        )).called(1);
  });
}
