import 'package:flutter_test/flutter_test.dart';
import 'package:phone/data/reminders.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  tzdata.initializeTimeZones();
  final cairo = tz.getLocation('Africa/Cairo');

  test('times avoid 3:30-9 am and after 8:30 pm', () {
    expect(englishTimes.length, 3);
    expect(englishPayloads, ['eng_study', 'eng_review', 'eng_record']);
    for (final (h, m) in englishTimes) {
      final mins = h * 60 + m;
      expect(mins >= 9 * 60 && mins <= 20 * 60 + 30, true, reason: '$h:$m');
    }
  });

  test('next reminder is later today or tomorrow', () {
    final morning = tz.TZDateTime(cairo, 2026, 12, 30, 10);
    expect(nextAt(morning, 12, 30), tz.TZDateTime(cairo, 2026, 12, 30, 12, 30));
    final night = tz.TZDateTime(cairo, 2026, 12, 30, 19);
    expect(nextAt(night, 18, 30), tz.TZDateTime(cairo, 2026, 12, 31, 18, 30));
  });
}
