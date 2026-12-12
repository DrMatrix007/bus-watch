import 'dart:async';

import 'package:bus_watch/core/providers.dart';
import 'package:bus_watch/core/theme/app_theme.dart';
import 'package:bus_watch/data/bus_tracking_background_service.dart';
import 'package:bus_watch/data/favorites_store.dart';
import 'package:bus_watch/data/flutter_local_notification_service.dart';
import 'package:bus_watch/features/app_shell.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await configureBusTrackingService();
    final notificationService = FlutterLocalNotificationService();
    await notificationService.initialize();
    await notificationService.requestPermission();
  }
  final favoritesStore = FavoritesStore(await SharedPreferences.getInstance(), http.Client())..load();
  unawaited(favoritesStore.push());
  runApp(
    ProviderScope(
      overrides: [favoritesStoreProvider.overrideWithValue(favoritesStore)],
      child: const BusWatchApp(),
    ),
  );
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
