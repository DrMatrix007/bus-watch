import 'package:bus_watch/data/app_database.dart';
import 'package:bus_watch/data/bus_tracking_service.dart';
import 'package:bus_watch/data/bus_watch_check_orchestrator.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/data/favorites_store.dart';
import 'package:bus_watch/data/flutter_background_tracking_service.dart';
import 'package:bus_watch/data/flutter_local_notification_service.dart';
import 'package:bus_watch/data/geolocator_location_service.dart';
import 'package:bus_watch/data/in_memory_bus_watch_repository.dart';
import 'package:bus_watch/data/in_memory_last_known_eta_store.dart';
import 'package:bus_watch/data/in_memory_tracked_watch_store.dart';
import 'package:bus_watch/data/last_known_eta_store.dart';
import 'package:bus_watch/data/location_service.dart';
import 'package:bus_watch/data/notification_service.dart';
import 'package:bus_watch/data/sqflite_bus_watch_repository.dart';
import 'package:bus_watch/data/sqflite_last_known_eta_store.dart';
import 'package:bus_watch/data/sqflite_tracked_watch_store.dart';
import 'package:bus_watch/data/stride_api_client.dart';
import 'package:bus_watch/data/tracked_watch_store.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

final httpClientProvider = Provider<http.Client>((ref) => http.Client());

final strideApiClientProvider = Provider<StrideApiClient>((ref) {
  return StrideApiClient(ref.watch(httpClientProvider));
});

final curlbusApiClientProvider = Provider<CurlbusApiClient>((ref) {
  return CurlbusApiClient(ref.watch(httpClientProvider));
});

final favoritesStoreProvider = Provider<FavoritesStore>((ref) => throw UnimplementedError());

final appDatabaseProvider = FutureProvider<Database>((ref) => openAppDatabase());

final busWatchRepositoryProvider = FutureProvider<BusWatchRepository>((ref) async {
  if (kIsWeb) return InMemoryBusWatchRepository();
  final db = await ref.watch(appDatabaseProvider.future);
  return SqfliteBusWatchRepository(db);
});

final busWatchListProvider = FutureProvider<List<BusWatch>>((ref) async {
  final repository = await ref.watch(busWatchRepositoryProvider.future);
  return repository.getAll();
});

final upcomingArrivalsProvider = FutureProvider.family<List<DateTime>, BusWatch>((ref, watch) async {
  final stopCode = watch.stop.stopCode;
  if (stopCode == null) return [];

  final arrivals = await ref.watch(curlbusApiClientProvider).fetchStopArrivals(stopCode.toString());
  final etas = arrivals
      .where((arrival) => arrival.lineName == watch.line.routeShortName)
      .map((arrival) => arrival.eta)
      .toList()
    ..sort();
  return etas;
});

final lastKnownEtaStoreProvider = FutureProvider<LastKnownEtaStore>((ref) async {
  if (kIsWeb) return InMemoryLastKnownEtaStore();
  final db = await ref.watch(appDatabaseProvider.future);
  return SqfliteLastKnownEtaStore(db);
});

final trackedWatchStoreProvider = FutureProvider<TrackedWatchStore>((ref) async {
  if (kIsWeb) return InMemoryTrackedWatchStore();
  final db = await ref.watch(appDatabaseProvider.future);
  return SqfliteTrackedWatchStore(db);
});

final busTrackingServiceProvider = FutureProvider<BusTrackingService>((ref) async {
  return FlutterBackgroundTrackingService(await ref.watch(trackedWatchStoreProvider.future));
});

final locationServiceProvider = Provider<LocationService>((ref) => GeolocatorLocationService());

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => FlutterLocalNotificationService(),
);

final busWatchCheckOrchestratorProvider = FutureProvider<BusWatchCheckOrchestrator>((ref) async {
  return BusWatchCheckOrchestrator(
    repository: await ref.watch(busWatchRepositoryProvider.future),
    curlbusApiClient: ref.watch(curlbusApiClientProvider),
    trackingService: await ref.watch(busTrackingServiceProvider.future),
  );
});
