import 'package:bus_watch/data/notification_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class FlutterLocalNotificationService implements NotificationService {
  FlutterLocalNotificationService() : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _trackingAlertsChannelId = 'bus_tracking_alerts';
  static const _trackingAlertsChannelName = 'Bus Tracking Alerts';

  @override
  Future<void> initialize() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings: settings);
  }

  @override
  Future<void> requestPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  @override
  Future<void> showWatchStartedNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await _showTrackingAlert(id: id, title: title, body: body);
  }

  @override
  Future<void> showCountdownNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await _showTrackingAlert(id: id, title: title, body: body);
  }

  @override
  Future<void> showEtaChangedNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await _showTrackingAlert(id: id, title: title, body: body);
  }

  Future<void> _showTrackingAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _trackingAlertsChannelId,
      _trackingAlertsChannelName,
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    await _plugin.show(id: id, title: title, body: body, notificationDetails: details);
  }
}
