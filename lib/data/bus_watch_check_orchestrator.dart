import 'package:bus_watch/data/bus_tracking_service.dart';
import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/domain/models/arrival_prediction.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:flutter/foundation.dart';

class BusWatchCheckOrchestrator {
  BusWatchCheckOrchestrator({
    required this.repository,
    required this.curlbusApiClient,
    required this.trackingService,
    this.now = DateTime.now,
    this.trackingLookaheadHorizon = const Duration(minutes: 30),
  });

  final BusWatchRepository repository;
  final CurlbusApiClient curlbusApiClient;
  final BusTrackingService trackingService;
  final DateTime Function() now;
  final Duration trackingLookaheadHorizon;

  Future<void> runCheckCycle() async {
    final watches = await repository.getAll();
    for (final watch in watches) {
      try {
        await _checkWatch(watch);
      } catch (e) {
        debugPrint('BusWatchCheckOrchestrator: skipping watch ${watch.id} after error: $e');
      }
    }
  }

  Future<void> _checkWatch(BusWatch watch) async {
    if (!watch.enabled) return;

    final checkTime = now();
    final stopCode = watch.stop.stopCode;
    if (stopCode == null) return;

    final alreadyTracking = await trackingService.isTracking(watch.id);
    if (alreadyTracking) return;

    final arrivals = await curlbusApiClient.fetchStopArrivals(stopCode.toString());
    final matchingArrivals = arrivals.where(
      (arrival) =>
          arrival.lineName == watch.line.routeShortName &&
          (watch.line.operatorRef == null ||
              arrival.operatorId == watch.line.operatorRef.toString()),
    );

    if (_hasArrivalWithin(matchingArrivals, checkTime, trackingLookaheadHorizon)) {
      await trackingService.startTracking(watch);
    }
  }

  bool _hasArrivalWithin(
    Iterable<ArrivalPrediction> arrivals,
    DateTime checkTime,
    Duration horizon,
  ) {
    return arrivals.any((arrival) {
      final etaIn = arrival.eta.difference(checkTime);
      return etaIn >= Duration.zero && etaIn <= horizon;
    });
  }
}
