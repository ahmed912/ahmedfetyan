import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Two daily English reminders, set on the phone (no server, free).
/// 12:30 pm and 6:30 pm Cairo time.
const englishTimes = [(12, 30), (18, 30)];
const _ids = [101, 102];
const englishPayload = 'english';

/// Next time [h]:[m] happens after [now] (same zone).
tz.TZDateTime nextAt(tz.TZDateTime now, int h, int m) {
  var t = tz.TZDateTime(now.location, now.year, now.month, now.day, h, m);
  if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
  return t;
}

class Reminders {
  final _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Sets up the plugin and the two daily reminders. [onOpen] runs when a
  /// reminder is tapped (also when it launched the app).
  Future<void> start(void Function() onOpen) async {
    try {
      if (!_ready) {
        tzdata.initializeTimeZones();
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
        await _p.initialize(
          settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher')),
          onDidReceiveNotificationResponse: (r) {
            if (r.payload == englishPayload) onOpen();
          },
        );
        _ready = true;
        final launch = await _p.getNotificationAppLaunchDetails();
        if ((launch?.didNotificationLaunchApp ?? false) &&
            launch?.notificationResponse?.payload == englishPayload) {
          onOpen();
        }
      }
      final android = _p.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      const details = NotificationDetails(
        android: AndroidNotificationDetails('english', 'English reminders',
            channelDescription: 'Twice a day: your English cards',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority),
      );
      final now = tz.TZDateTime.now(tz.local);
      for (var i = 0; i < englishTimes.length; i++) {
        final (h, m) = englishTimes[i];
        await _p.cancel(id: _ids[i]);
        await _p.zonedSchedule(
          id: _ids[i],
          title: 'English, 10 minutes',
          body: i == 0 ? 'Your cards are ready. Flip them now.' : 'Review your cards and record your day.',
          scheduledDate: nextAt(now, h, m),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: englishPayload,
        );
      }
    } catch (_) {}
  }
}
