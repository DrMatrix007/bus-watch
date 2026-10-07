import 'dart:math';

import 'package:bus_watch/core/formatting.dart';
import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/core/theme/app_theme.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WatchListScreen extends ConsumerWidget {
  const WatchListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watchesAsync = ref.watch(busWatchListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Watches')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _LiveDataCaption(),
          ),
          Expanded(
            child: watchesAsync.when(
              data: (watches) =>
                  watches.isEmpty ? const _EmptyState() : _WatchList(watches: watches),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Center(child: Text('Failed to load watches: $error')),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveDataCaption extends StatelessWidget {
  const _LiveDataCaption();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.info_outline, size: 14, color: Colors.white38),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Arrival predictions are based on live GPS and can lag a few minutes behind reality.',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white38),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.directions_bus_filled, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('No watches yet', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Tap a station on the map and pick a bus to get notified when it\'s approaching.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _WatchList extends ConsumerWidget {
  const _WatchList({required this.watches});

  final List<BusWatch> watches;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: watches.length,
      itemBuilder: (context, index) => _WatchCard(watch: watches[index]),
    );
  }
}

class _WatchCard extends ConsumerWidget {
  const _WatchCard({required this.watch});

  final BusWatch watch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stopLabel = watch.stop.city == null
        ? watch.stop.name
        : '${watch.stop.name} · ${watch.stop.city}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _LineBadge(routeShortName: watch.line.routeShortName),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        watch.line.routeLongName ?? 'Line ${watch.line.routeShortName}',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(stopLabel, style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
                Switch(
                  value: watch.enabled,
                  onChanged: (value) => _setEnabled(ref, value),
                ),
              ],
            ),
            const Divider(height: 24),
            _UpcomingArrivalsRow(watch: watch),
            const SizedBox(height: 6),
            _ReminderIntervalRow(watch: watch),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _delete(ref),
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                label: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setEnabled(WidgetRef ref, bool enabled) async {
    final updatedWatch = BusWatch(
      id: watch.id,
      stop: watch.stop,
      line: watch.line,
      enabled: enabled,
      createdAt: watch.createdAt,
      reminderIntervalSeconds: watch.reminderIntervalSeconds,
    );
    final repository = await ref.read(busWatchRepositoryProvider.future);
    await repository.update(updatedWatch);

    final trackingService = await ref.read(busTrackingServiceProvider.future);
    if (enabled) {
      await ref.read(notificationServiceProvider).showWatchStartedNotification(
        id: watch.id.hashCode,
        title: 'Watching line ${watch.line.routeShortName}',
        body: "We'll notify you about line ${watch.line.routeShortName} at ${watch.stop.name}.",
      );
      await trackingService.startTracking(updatedWatch);
    } else {
      await trackingService.stopTracking(watch.id);
    }
    ref.invalidate(busWatchListProvider);
  }

  Future<void> _delete(WidgetRef ref) async {
    final repository = await ref.read(busWatchRepositoryProvider.future);
    await repository.delete(watch.id);
    await (await ref.read(busTrackingServiceProvider.future)).stopTracking(watch.id);
    ref.invalidate(busWatchListProvider);
  }
}

class _ReminderIntervalRow extends ConsumerStatefulWidget {
  const _ReminderIntervalRow({required this.watch});

  final BusWatch watch;

  @override
  ConsumerState<_ReminderIntervalRow> createState() => _ReminderIntervalRowState();
}

class _ReminderIntervalRowState extends ConsumerState<_ReminderIntervalRow> {
  late int _seconds = widget.watch.reminderIntervalSeconds;

  @override
  void didUpdateWidget(_ReminderIntervalRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _seconds = widget.watch.reminderIntervalSeconds;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoRow(
          icon: Icons.timer_outlined,
          text: 'Reminder every ${formatDuration(Duration(seconds: _seconds))}',
        ),
        Slider(
          value: _secondsToSliderPosition(_seconds),
          min: 0,
          max: 1,
          label: formatDuration(Duration(seconds: _seconds)),
          onChanged: (position) => setState(() => _seconds = _sliderPositionToSeconds(position)),
          onChangeEnd: (position) => _commit(_sliderPositionToSeconds(position)),
        ),
      ],
    );
  }

  double _secondsToSliderPosition(int seconds) {
    final minSeconds = BusWatch.minReminderIntervalSeconds;
    final maxSeconds = BusWatch.maxReminderIntervalSeconds;
    return log(seconds / minSeconds) / log(maxSeconds / minSeconds);
  }

  int _sliderPositionToSeconds(double position) {
    final minSeconds = BusWatch.minReminderIntervalSeconds;
    final maxSeconds = BusWatch.maxReminderIntervalSeconds;
    return (minSeconds * exp(position * log(maxSeconds / minSeconds))).round();
  }

  Future<void> _commit(int seconds) async {
    final clampedSeconds = seconds.clamp(
      BusWatch.minReminderIntervalSeconds,
      BusWatch.maxReminderIntervalSeconds,
    );
    final repository = await ref.read(busWatchRepositoryProvider.future);
    await repository.update(
      BusWatch(
        id: widget.watch.id,
        stop: widget.watch.stop,
        line: widget.watch.line,
        enabled: widget.watch.enabled,
        createdAt: widget.watch.createdAt,
        reminderIntervalSeconds: clampedSeconds,
      ),
    );
    ref.invalidate(busWatchListProvider);
  }
}

class _UpcomingArrivalsRow extends ConsumerWidget {
  const _UpcomingArrivalsRow({required this.watch});

  final BusWatch watch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arrivalsAsync = ref.watch(upcomingArrivalsProvider(watch));

    final text = arrivalsAsync.when(
      data: (arrivals) => arrivals.isEmpty
          ? 'No upcoming arrivals right now'
          : 'Next: ${arrivals.map(formatClockTime).join(', ')}',
      loading: () => 'Checking next arrivals…',
      error: (error, stackTrace) => 'Couldn\'t load arrival times',
    );

    return _InfoRow(icon: Icons.departure_board_outlined, text: text);
  }
}

class _LineBadge extends StatelessWidget {
  const _LineBadge({required this.routeShortName});

  final String routeShortName;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: AppTheme.glowDecoration(borderRadius: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(
          routeShortName,
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white54),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white70))),
      ],
    );
  }
}
