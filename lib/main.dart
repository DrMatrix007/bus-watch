import 'package:bus_watch/core/theme/app_theme.dart';
import 'package:bus_watch/data/bus_tracking_background_service.dart';
import 'package:bus_watch/data/flutter_local_notification_service.dart';
import 'package:bus_watch/features/app_shell.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await configureBusTrackingService();
    final notificationService = FlutterLocalNotificationService();
    await notificationService.initialize();
    await notificationService.requestPermission();
  }
  runApp(const ProviderScope(child: BusWatchApp()));
}

class BusWatchApp extends StatelessWidget {
  const BusWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bus Watch',
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      home: const AppShell(),
    );
  }
}
