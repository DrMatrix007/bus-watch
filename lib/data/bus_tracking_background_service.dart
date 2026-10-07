import 'dart:async';
import 'dart:ui';

import 'package:bus_watch/data/app_database.dart';
import 'package:bus_watch/data/bus_tracking_coordinator.dart';
import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/data/flutter_local_notification_service.dart';
import 'package:bus_watch/data/sqflite_bus_watch_repository.dart';
import 'package:bus_watch/data/sqflite_last_known_eta_store.dart';
import 'package:bus_watch/data/sqflite_tracked_watch_store.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

const trackingStatusChannelId = 'bus_tracking_status';
const trackingStatusNotificationId = 778899;

Future<void> configureBusTrackingService() async {
  final service = FlutterBackgroundService();

  const channel = AndroidNotificationChannel(
    trackingStatusChannelId,
    'Bus Tracking Status',
    description: 'Shows while Bus Watch is actively tracking an approaching bus.',
    importance: Importance.low,
  );
  await FlutterLocalNotificationsPlugin()
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  await service.configure(
    iosConfiguration: IosConfiguration(),
    androidConfiguration: AndroidConfiguration(
      onStart: busTrackingServiceOnStart,
      autoStart: false,
      autoStartOnBoot: false,
      isForegroundMode: true,
      notificationChannelId: trackingStatusChannelId,
      initialNotificationTitle: 'Bus Watch',
      initialNotificationContent: 'Tracking your bus',
      foregroundServiceNotificationId: trackingStatusNotificationId,
      foregroundServiceTypes: const [AndroidForegroundType.dataSync],
    ),
  );
}

@pragma('vm:entry-point')
void busTrackingServiceOnStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  final db = await openAppDatabase();
  final trackedWatchStore = SqfliteTrackedWatchStore(db);
  final busWatchRepository = SqfliteBusWatchRepository(db);
  final etaStore = SqfliteLastKnownEtaStore(db);
  final notificationService = FlutterLocalNotificationService();
  await notificationService.initialize();

  final coordinator = BusTrackingCoordinator(
    curlbusApiClient: CurlbusApiClient(http.Client()),
    etaStore: etaStore,
    notificationService: notificationService,
  );

  final pollTimers = <String, Timer>{};

  Future<void> stopWatchTracking(String watchId) async {
    pollTimers.remove(watchId)?.cancel();
    await trackedWatchStore.removeTrackedWatchId(watchId);
    if ((await trackedWatchStore.getTrackedWatchIds()).isEmpty) {
      service.stopSelf();
    }
  }

  Future<void> pollWatch(String watchId) async {
    if (!(await trackedWatchStore.getTrackedWatchIds()).contains(watchId)) return;

    final watches = await busWatchRepository.getAll();
    BusWatch? watch;
    for (final candidate in watches) {
      if (candidate.id == watchId) {
        watch = candidate;
        break;
      }
    }

    if (watch == null || !watch.enabled) {
      await stopWatchTracking(watchId);
      return;
    }

    final result = await coordinator.pollOnce(watch);
    if (result == TrackingResult.stop) {
      await stopWatchTracking(watchId);
      return;
    }

    pollTimers[watchId]?.cancel();
    pollTimers[watchId] = Timer(Duration(seconds: watch.reminderIntervalSeconds), () => pollWatch(watchId));
  }

  void startWatchIfNeeded(String watchId) {
    if (pollTimers.containsKey(watchId)) return;
    pollWatch(watchId);
  }

  for (final watchId in await trackedWatchStore.getTrackedWatchIds()) {
    startWatchIfNeeded(watchId);
  }

  service.on('trackWatch').listen((event) {
    final watchId = event?['watchId'] as String?;
    if (watchId != null) startWatchIfNeeded(watchId);
  });
  service.on('stopWatch').listen((event) {
    final watchId = event?['watchId'] as String?;
    if (watchId != null) stopWatchTracking(watchId);
  });
}
