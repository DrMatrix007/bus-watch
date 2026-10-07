import 'package:bus_watch/data/bus_tracking_service.dart';
import 'package:bus_watch/data/bus_watch_check_orchestrator.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/domain/models/arrival_prediction.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockBusWatchRepository extends Mock implements BusWatchRepository {}

class _MockCurlbusApiClient extends Mock implements CurlbusApiClient {}

class _MockBusTrackingService extends Mock implements BusTrackingService {}

class _FakeBusWatch extends Fake implements BusWatch {}

void main() {
  late _MockBusWatchRepository repository;
  late _MockCurlbusApiClient curlbusApiClient;
  late _MockBusTrackingService trackingService;
  late BusWatchCheckOrchestrator orchestrator;
  late DateTime now;

  const stopLocation = GeoPoint(latitude: 32.0853, longitude: 34.7818);
  const stop = BusStop(
    id: 'stop-1',
    stopCode: 12345,
    name: 'Rabin Square',
    city: 'Tel Aviv-Yafo',
    location: stopLocation,
  );
  const line = BusLine(
    lineRef: '17320',
    routeShortName: '5',
    routeLongName: 'Central Station - Port',
    agencyName: 'Dan',
    operatorRef: 5,
  );
  final createdAt = DateTime.utc(2026, 1, 1);

  BusWatch makeWatch({
    String id = 'watch-1',
    bool enabled = true,
    BusStop watchStop = stop,
  }) {
    return BusWatch(
      id: id,
      stop: watchStop,
      line: line,
      enabled: enabled,
      createdAt: createdAt,
    );
  }

  ArrivalPrediction makeArrival({
    String lineName = '5',
    String? operatorId = '5',
    required Duration etaIn,
  }) {
    return ArrivalPrediction(
      lineName: lineName,
      operatorId: operatorId,
      destinationName: 'Port',
      eta: now.add(etaIn),
      vehicleLocation: null,
    );
  }

  setUpAll(() {
    registerFallbackValue(_FakeBusWatch());
  });

  setUp(() {
    repository = _MockBusWatchRepository();
    curlbusApiClient = _MockCurlbusApiClient();
    trackingService = _MockBusTrackingService();
    now = DateTime.utc(2026, 1, 1, 12, 0, 0);

    orchestrator = BusWatchCheckOrchestrator(
      repository: repository,
      curlbusApiClient: curlbusApiClient,
      trackingService: trackingService,
      now: () => now,
    );

    when(() => trackingService.isTracking(any())).thenAnswer((_) async => false);
    when(() => trackingService.startTracking(any())).thenAnswer((_) async {});
  });

  test('does nothing when there are no watches', () async {
    when(() => repository.getAll()).thenAnswer((_) async => []);

    await orchestrator.runCheckCycle();

    verifyNever(() => curlbusApiClient.fetchStopArrivals(any()));
  });

  test('does not fetch arrivals for a watch whose stop has no stop code', () async {
    final watch = makeWatch(
      watchStop: const BusStop(
        id: 'stop-2',
        stopCode: null,
        name: 'Unknown Stop',
        city: null,
        location: stopLocation,
      ),
    );
    when(() => repository.getAll()).thenAnswer((_) async => [watch]);

    await orchestrator.runCheckCycle();

    verifyNever(() => curlbusApiClient.fetchStopArrivals(any()));
  });

  test('does nothing when no matching arrival is within the tracking lookahead horizon', () async {
    final watch = makeWatch();
    when(() => repository.getAll()).thenAnswer((_) async => [watch]);
    when(() => curlbusApiClient.fetchStopArrivals('12345'))
        .thenAnswer((_) async => [makeArrival(etaIn: const Duration(minutes: 40))]);

    await orchestrator.runCheckCycle();

    verifyNever(() => trackingService.startTracking(any()));
  });

  test('starts tracking once a matching arrival enters the tracking horizon', () async {
    final watch = makeWatch();
    when(() => repository.getAll()).thenAnswer((_) async => [watch]);
    when(() => curlbusApiClient.fetchStopArrivals('12345'))
        .thenAnswer((_) async => [makeArrival(etaIn: const Duration(minutes: 20))]);

    await orchestrator.runCheckCycle();

    verify(() => trackingService.startTracking(watch)).called(1);
  });

  test('does not start tracking when the matching line belongs to a different operator', () async {
    final watch = makeWatch();
    when(() => repository.getAll()).thenAnswer((_) async => [watch]);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenAnswer(
      (_) async => [makeArrival(operatorId: '3', etaIn: const Duration(minutes: 2))],
    );

    await orchestrator.runCheckCycle();

    verifyNever(() => trackingService.startTracking(any()));
  });

  test('does not restart tracking once already tracking', () async {
    final watch = makeWatch();
    when(() => repository.getAll()).thenAnswer((_) async => [watch]);
    when(() => trackingService.isTracking(watch.id)).thenAnswer((_) async => true);

    await orchestrator.runCheckCycle();

    verifyNever(() => trackingService.startTracking(any()));
  });

  test('one watch failing to fetch arrivals does not block another watch', () async {
    const otherStop = BusStop(
      id: 'stop-2',
      stopCode: 54321,
      name: 'Dizengoff Center',
      city: 'Tel Aviv-Yafo',
      location: stopLocation,
    );
    final failingWatch = makeWatch(id: 'watch-failing');
    final succeedingWatch = makeWatch(id: 'watch-succeeding', watchStop: otherStop);

    when(() => repository.getAll()).thenAnswer((_) async => [failingWatch, succeedingWatch]);
    when(() => curlbusApiClient.fetchStopArrivals('12345')).thenThrow(CurlbusApiException('boom'));
    when(() => curlbusApiClient.fetchStopArrivals('54321'))
        .thenAnswer((_) async => [makeArrival(etaIn: const Duration(minutes: 3))]);

    await orchestrator.runCheckCycle();

    verify(() => trackingService.startTracking(succeedingWatch)).called(1);
    verifyNever(() => trackingService.startTracking(failingWatch));
  });
}
