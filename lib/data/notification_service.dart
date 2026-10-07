abstract class NotificationService {
  Future<void> initialize();
  Future<void> requestPermission();
  Future<void> showWatchStartedNotification({
    required int id,
    required String title,
    required String body,
  });
  Future<void> showCountdownNotification({
    required int id,
    required String title,
    required String body,
  });
  Future<void> showEtaChangedNotification({
    required int id,
    required String title,
    required String body,
  });
}
