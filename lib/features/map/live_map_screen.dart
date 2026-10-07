import 'dart:async';

import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/core/theme/app_theme.dart';
import 'package:bus_watch/core/widgets/app_tile_layer.dart';
import 'package:bus_watch/core/widgets/gradient_button.dart';
import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/domain/models/arrival_prediction.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:bus_watch/domain/models/nearby_stop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

enum _LocationStatus { loading, denied, ready }

class LiveMapScreen extends ConsumerStatefulWidget {
  const LiveMapScreen({super.key});

  @override
  ConsumerState<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends ConsumerState<LiveMapScreen>
    with SingleTickerProviderStateMixin {
  static const _nearbyRadiusMeters = 450.0;
  static const _nearbyRefetchThresholdMeters = 150.0;
  static const _maxNearbyStops = 10;

  late final AnimationController _pulseController;
  StreamSubscription<GeoPoint>? _positionSubscription;
  GeoPoint? _currentLocation;
  _LocationStatus _status = _LocationStatus.loading;
  List<NearbyStop> _nearbyStops = [];
  GeoPoint? _lastNearbyFetchLocation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat();
    _initLocation();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _positionSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initLocation() async {
    setState(() => _status = _LocationStatus.loading);

    final locationService = ref.read(locationServiceProvider);
    final granted = await locationService.requestPermission();
    if (!mounted) return;
    if (!granted) {
      setState(() => _status = _LocationStatus.denied);
      return;
    }

    final initial = await locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _currentLocation = initial;
      _status = _LocationStatus.ready;
    });
    if (initial != null) unawaited(_maybeFetchNearbyStops(initial));

    unawaited(_positionSubscription?.cancel());
    _positionSubscription = locationService.watchPosition().listen((point) {
      if (!mounted) return;
      setState(() => _currentLocation = point);
      unawaited(_maybeFetchNearbyStops(point));
    });
  }

  Future<void> _showArrivalsSheet(BusStop stop) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.backgroundColor,
      isScrollControlled: true,
      builder: (context) => _ArrivalsSheet(stop: stop),
    );
  }

  Future<void> _maybeFetchNearbyStops(GeoPoint location) async {
    final lastFetchLocation = _lastNearbyFetchLocation;
    if (lastFetchLocation != null &&
        lastFetchLocation.distanceInMetersTo(location) < _nearbyRefetchThresholdMeters) {
      return;
    }
    _lastNearbyFetchLocation = location;

    try {
      final stops = await ref.read(curlbusApiClientProvider).fetchNearbyStops(
        location: location,
        radiusMeters: _nearbyRadiusMeters,
      );
      if (!mounted) return;
      setState(() => _nearbyStops = stops.take(_maxNearbyStops).toList());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live map')),
      body: switch (_status) {
        _LocationStatus.loading => const Center(child: CircularProgressIndicator()),
        _LocationStatus.denied => _PermissionDenied(onRetry: _initLocation),
        _LocationStatus.ready => _buildMap(),
      },
    );
  }

  Widget _buildMap() {
    final watchesAsync = ref.watch(busWatchListProvider);
    final center = _currentLocation ?? const GeoPoint(latitude: 32.0853, longitude: 34.7818);
    final stopMarkers = watchesAsync.maybeWhen(
      data: (watches) => watches.map((watch) {
        return Marker(
          point: LatLng(watch.stop.location.latitude, watch.stop.location.longitude),
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _showArrivalsSheet(watch.stop),
            child: const Icon(Icons.directions_bus, color: AppTheme.secondaryColor, size: 30),
          ),
        );
      }),
      orElse: () => const Iterable<Marker>.empty(),
    );

    final nearbyMarkers = _nearbyStops.map((stop) {
      return Marker(
        point: LatLng(stop.location.latitude, stop.location.longitude),
        width: 32,
        height: 32,
        child: GestureDetector(
          onTap: () => _showArrivalsSheet(
            BusStop(
              id: stop.code,
              stopCode: int.tryParse(stop.code),
              name: stop.displayName,
              city: null,
              location: stop.location,
            ),
          ),
          child: Icon(
            Icons.location_on_outlined,
            color: AppTheme.primaryColor.withValues(alpha: 0.6),
            size: 24,
          ),
        ),
      );
    });

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(center.latitude, center.longitude),
            initialZoom: 14,
          ),
          children: [
            appTileLayer(),
            MarkerLayer(
              markers: [
                ...nearbyMarkers,
                ...stopMarkers,
                if (_currentLocation != null)
                  Marker(
                    point: LatLng(_currentLocation!.latitude, _currentLocation!.longitude),
                    width: 80,
                    height: 80,
                    child: _PulsingDot(animation: _pulseController),
                  ),
              ],
            ),
          ],
        ),
        const MapAttribution(),
      ],
    );
  }
}

class _PulsingDot extends StatelessWidget {
  const _PulsingDot({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final ringScale = 0.3 + animation.value * 1.2;
        final ringOpacity = 1 - animation.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: ringOpacity,
              child: Transform.scale(
                scale: ringScale,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryColor,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.6),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PermissionDenied extends StatelessWidget {
  const _PermissionDenied({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_off, size: 56, color: Colors.white54),
            const SizedBox(height: 16),
            const Text(
              'Location permission is needed to show your position on the map.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            GradientButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _ArrivalsSheet extends ConsumerStatefulWidget {
  const _ArrivalsSheet({required this.stop});

  final BusStop stop;

  @override
  ConsumerState<_ArrivalsSheet> createState() => _ArrivalsSheetState();
}

class _ArrivalsSheetState extends ConsumerState<_ArrivalsSheet> {
  List<ArrivalPrediction>? _arrivals;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final arrivals = await ref
          .read(curlbusApiClientProvider)
          .fetchStopArrivals(widget.stop.stopCode.toString());
      arrivals.sort((a, b) => a.eta.compareTo(b.eta));
      if (!mounted) return;
      setState(() => _arrivals = arrivals);
    } on CurlbusApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _watchArrival(ArrivalPrediction arrival) async {
    final line = BusLine(
      lineRef: '${arrival.lineName}-${arrival.operatorId ?? "unknown"}',
      routeShortName: arrival.lineName,
      routeLongName: arrival.destinationName,
      agencyName: arrival.operatorId,
      operatorRef: int.tryParse(arrival.operatorId ?? ''),
    );
    final watch = BusWatch(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      stop: widget.stop,
      line: line,
      enabled: true,
      createdAt: DateTime.now(),
    );

    final repository = await ref.read(busWatchRepositoryProvider.future);
    await repository.add(watch);
    ref.invalidate(busWatchListProvider);

    await ref.read(notificationServiceProvider).showWatchStartedNotification(
      id: watch.id.hashCode,
      title: 'Watching line ${line.routeShortName}',
      body: "We'll notify you about line ${line.routeShortName} at ${widget.stop.name}.",
    );
    final trackingService = await ref.read(busTrackingServiceProvider.future);
    await trackingService.startTracking(watch);

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(content: Text('Watching line ${line.routeShortName} at ${widget.stop.name}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.stop.name, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            _buildBody(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final error = _error;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(error, style: const TextStyle(color: Colors.redAccent)),
      );
    }

    final arrivals = _arrivals;
    if (arrivals == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (arrivals.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text('No upcoming arrivals', style: TextStyle(color: Colors.white54)),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      itemCount: arrivals.length,
      itemBuilder: (context, index) {
        final arrival = arrivals[index];
        return ListTile(
          leading: _LineNumberBadge(routeShortName: arrival.lineName),
          title: Text(arrival.destinationName ?? ''),
          subtitle: Text(_etaLabel(arrival)),
          trailing: TextButton(
            onPressed: () => _watchArrival(arrival),
            child: const Text('Watch this'),
          ),
          onTap: () => _watchArrival(arrival),
        );
      },
    );
  }

  String _etaLabel(ArrivalPrediction arrival) {
    final diff = arrival.eta.difference(DateTime.now());
    if (diff.inSeconds <= 60) return 'arriving now';
    return 'in ${diff.inMinutes} min';
  }
}

class _LineNumberBadge extends StatelessWidget {
  const _LineNumberBadge({required this.routeShortName});

  final String routeShortName;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: AppTheme.glowDecoration(borderRadius: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(
          routeShortName,
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
