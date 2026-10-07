import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/data/last_known_eta_store.dart';
import 'package:bus_watch/data/notification_service.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/services/eta_change_detector.dart';
import 'package:intl/intl.dart';

enum TrackingResult { continueTracking, stop }

class BusTrackingCoordinator {
  BusTrackingCoordinator({
    required this.curlbusApiClient,
    required this.etaStore,
    required this.notificationService,
    EtaChangeDetector? etaChangeDetector,
    this.now = DateTime.now,
    this.etaChangeTolerance = const Duration(minutes: 1),
  }) : etaChangeDetector = etaChangeDetector ?? EtaChangeDetector();

  final CurlbusApiClient curlbusApiClient;
  final LastKnownEtaStore etaStore;
  final NotificationService notificationService;
  final EtaChangeDetector etaChangeDetector;
  final DateTime Function() now;
  final Duration etaChangeTolerance;

  Future<TrackingResult> pollOnce(BusWatch watch) async {
    final stopCode = watch.stop.stopCode;
    if (stopCode == null) return TrackingResult.stop;

    final arrivals = await curlbusApiClient.fetchStopArrivals(stopCode.toString());
    final matchingArrivals = arrivals.where(
      (arrival) =>
          arrival.lineName == watch.line.routeShortName &&
          (watch.line.operatorRef == null ||
              arrival.operatorId == watch.line.operatorRef.toString()),
    ).toList();
    if (matchingArrivals.isEmpty) return TrackingResult.stop;

    final checkTime = now();
    final upcoming = matchingArrivals.where((arrival) => !arrival.eta.isBefore(checkTime)).toList()
      ..sort((a, b) => a.eta.compareTo(b.eta));
    if (upcoming.isEmpty) return TrackingResult.stop;

    final soonest = upcoming.first;

    final lastNotifiedEta = await etaStore.getLastKnownEta(watch.id);
    if (etaChangeDetector.hasChangedSignificantly(
      lastNotifiedEta: lastNotifiedEta,
      currentEta: soonest.eta,
      tolerance: etaChangeTolerance,
    )) {
      await notificationService.showEtaChangedNotification(
        id: watch.id.hashCode,
        title: 'Line ${watch.line.routeShortName} arrival time changed',
        body:
            'Now arriving ${_formatTime(soonest.eta)} (was ${_formatTime(lastNotifiedEta!)})',
      );
    }

    final minutesLeft = soonest.eta.difference(checkTime).inMinutes;
    final countdownBody = minutesLeft <= 0 ? 'Arriving now' : 'Arrives in about $minutesLeft min';
    final countdownTitle = 'Line ${watch.line.routeShortName} to ${watch.stop.name}';
    await notificationService.showCountdownNotification(
      id: watch.id.hashCode,
      title: upcoming.length > 1 ? '$countdownTitle (${upcoming.length} buses)' : countdownTitle,
      body: upcoming.length > 1
          ? '$countdownBody (also at ${upcoming.skip(1).take(2).map((arrival) => _formatTime(arrival.eta)).join(', ')})'
          : countdownBody,
    );

    await etaStore.recordEta(watch.id, soonest.eta);
    return TrackingResult.continueTracking;
  }

  String _formatTime(DateTime time) => DateFormat.Hm().format(time);
}
