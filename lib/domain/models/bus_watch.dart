import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:equatable/equatable.dart';

class BusWatch extends Equatable {
  static const minReminderIntervalSeconds = 10;
  static const maxReminderIntervalSeconds = 600;

  const BusWatch({
    required this.id,
    required this.stop,
    required this.line,
    required this.enabled,
    required this.createdAt,
    this.reminderIntervalSeconds = 300,
  });

  final String id;
  final BusStop stop;
  final BusLine line;
  final bool enabled;
  final DateTime createdAt;
  final int reminderIntervalSeconds;

  @override
  List<Object?> get props => [id, stop, line, enabled, createdAt, reminderIntervalSeconds];
}
