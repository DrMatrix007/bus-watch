import 'package:bus_watch/core/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

const busWatchCheckTaskName = 'bus_watch_check_task';
const busWatchCheckUniqueName = 'bus_watch_check_unique_task';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != busWatchCheckTaskName) return true;

    final container = ProviderContainer();
    try {
      final orchestrator = await container.read(busWatchCheckOrchestratorProvider.future);
      await orchestrator.runCheckCycle();
    } finally {
      container.dispose();
    }
    return true;
  });
}

class BackgroundScheduler {
  Future<void> initialize() async {
    if (kIsWeb) return;
    await Workmanager().initialize(callbackDispatcher);
  }

  Future<void> registerPeriodicCheck() async {
    if (kIsWeb) return;
    await Workmanager().registerPeriodicTask(
      busWatchCheckUniqueName,
      busWatchCheckTaskName,
      frequency: const Duration(minutes: 15),
    );
  }
}
