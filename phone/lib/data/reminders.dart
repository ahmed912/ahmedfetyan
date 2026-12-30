import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Daily English reminders, set on the phone (no server, free), Cairo time.
/// Each one opens its own part of the English tab.
const englishTimes = [(12, 30), (17, 0), (20, 0)];
const englishPayloads = ['eng_study', 'eng_review', 'eng_record'];
const _titles = ['Time to study English', 'Time to review', 'Time to record your day'];
const _bodies = [
  "Flip today's cards.",
  'Go through the words you have met.',
  'Hold the mic and tell your day in English.',
];
const _ids = [101, 102, 103];

/// Next time [h]:[m] happens after [now] (same zone).
tz.TZDateTime nextAt(tz.TZDateTime now, int h, int m) {
  var t = tz.TZDateTime(now.location, now.year, now.month, now.day, h, m);
  if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
  return t;
}

class Reminders {
  final _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Sets up the plugin and the daily reminders. [onOpen] gets the payload
  /// of a tapped reminder (also when it launched the app).
  Future<void> start(void Function(String payload) onOpen) async {
    try {
      if (!_ready) {
        tzdata.initializeTimeZones();
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
        await _p.initialize(
          settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher')),
          onDidReceiveNotificationResponse: (r) {
            final p = r.payload;
            if (p != null && englishPayloads.contains(p)) onOpen(p);
          },
        );
        _ready = true;
        final launch = await _p.getNotificationAppLaunchDetails();
        final lp = launch?.notificationResponse?.payload;
        if ((launch?.didNotificationLaunchApp ?? false) && lp != null && englishPayloads.contains(lp)) {
          onOpen(lp);
        }
      }
      final android = _p.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      const details = NotificationDetails(
        android: AndroidNotificationDetails('english', 'English reminders',
            channelDescription: 'Study, review and record your day',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority),
      );
      final now = tz.TZDateTime.now(tz.local);
      await _p.cancel(id: 104); // spare id, keeps old builds clean
      for (var i = 0; i < englishTimes.length; i++) {
        final (h, m) = englishTimes[i];
        await _p.cancel(id: _ids[i]);
        await _p.zonedSchedule(
          id: _ids[i],
          title: _titles[i],
          body: _bodies[i],
          scheduledDate: nextAt(now, h, m),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: englishPayloads[i],
        );
      }
    } catch (_) {}
  }
}
