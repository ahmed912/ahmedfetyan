import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Daily English reminders, set on the phone (no server, free), Cairo time.
/// Each one opens its own part of the English tab. Ahmed picks the times
/// in the English tab (Reminders); these are the defaults.
const englishTimes = [(12, 30), (17, 0), (20, 0)];
const englishPayloads = ['eng_study', 'eng_review', 'eng_record'];
const reminderNames = ['Study', 'Review', 'Record your day'];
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

/// One reminder slot: time, and whether it is on.
class ReminderSlot {
  final int h, m;
  final bool on;
  const ReminderSlot(this.h, this.m, {this.on = true});
}

/// Reads the saved slots (doc eng/settings, synced), falling back to defaults.
List<ReminderSlot> slotsFrom(Map<String, dynamic>? doc) {
  final r = doc?['reminders'];
  return [
    for (var i = 0; i < englishTimes.length; i++)
      if (r is List && i < r.length && r[i] is Map)
        ReminderSlot(((r[i] as Map)['h'] as num?)?.toInt() ?? englishTimes[i].$1,
            ((r[i] as Map)['m'] as num?)?.toInt() ?? englishTimes[i].$2,
            on: (r[i] as Map)['on'] != false)
      else
        ReminderSlot(englishTimes[i].$1, englishTimes[i].$2)
  ];
}

Map<String, dynamic> slotsDoc(Map<String, dynamic>? cur, List<ReminderSlot> s) => {
      ...?cur,
      'reminders': [for (final x in s) {'h': x.h, 'm': x.m, 'on': x.on}],
    };

/// Shared instance so the settings page can reschedule.
final reminders = Reminders();

class Reminders {
  final _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Sets up the plugin and schedules [slots]. [onOpen] gets the payload
  /// of a tapped reminder (also when it launched the app).
  Future<void> start(void Function(String payload) onOpen, List<ReminderSlot> slots) async {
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
        final android = _p.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await android?.requestNotificationsPermission();
      }
      await schedule(slots);
    } catch (_) {}
  }

  /// Replaces the daily reminders with [slots].
  Future<void> schedule(List<ReminderSlot> slots) async {
    if (!_ready) return;
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails('english', 'English reminders',
            channelDescription: 'Study, review and record your day',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority),
      );
      final now = tz.TZDateTime.now(tz.local);
      await _p.cancel(id: 104);
      for (var i = 0; i < _ids.length; i++) {
        await _p.cancel(id: _ids[i]);
        if (i >= slots.length || !slots[i].on) continue;
        await _p.zonedSchedule(
          id: _ids[i],
          title: _titles[i],
          body: _bodies[i],
          scheduledDate: nextAt(now, slots[i].h, slots[i].m),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: englishPayloads[i],
        );
      }
    } catch (_) {}
  }
}
