import 'package:intl/intl.dart';

String formatClockTime(DateTime time) {
  return DateFormat.Hm().format(time);
}

String formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  if (minutes == 0) return '${seconds}s';
  if (seconds == 0) return '${minutes}m';
  return '${minutes}m ${seconds}s';
}
