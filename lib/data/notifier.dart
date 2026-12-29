import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

/// System notifications, scheduled on the device. Replaced by a fake in tests.
class Notifier {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// Called with the movie id when a notification is tapped.
  void Function(String movieId)? onOpen;
  String? _launchedFrom;

  Future<void> init() async {
    zones.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (error) {
      // Times are absolute instants, so they still fire at the right moment.
      debugPrint('Time zone unknown: $error');
    }
    const apple = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_play'),
        iOS: apple,
        macOS: apple,
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) onOpen?.call(r.payload!);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _launchedFrom = launch!.notificationResponse?.payload;
    }
  }

  /// The movie whose notification started the app. Returned once.
  String? takeLaunchMovie() {
    final id = _launchedFrom;
    _launchedFrom = null;
    return id;
  }

  /// Shows the system prompt if needed. False when the user has refused.
  Future<bool> askPermission() async {
    final android = _android;
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios =
        _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
    final mac =
        _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
    return await mac?.requestPermissions(alert: true, sound: true) ?? false;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Whether reminders arrive on time. Without this permission Android may
  /// hold them back for up to an hour. Always true elsewhere.
  Future<bool> canBeExact() async =>
      await _android?.canScheduleExactNotifications() ?? true;

  /// Opens the system page where the user can allow it.
  Future<void> askExact() async => _android?.requestExactAlarmsPermission();

  Future<void> schedule(int id, DateTime at, String title, String body, String movieId,
          {bool exact = false}) =>
      _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        title: title,
        body: body,
        payload: movieId,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'movies',
            'Movies and reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
        ),
      );

  Future<void> cancel(int id) => _plugin.cancel(id: id);

  Future<void> cancelAll() => _plugin.cancelAll();
}
