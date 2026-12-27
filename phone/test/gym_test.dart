import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone/domain/gym.dart';

void main() {
  final p = GymProgram.fromJson(File('assets/gym.json').readAsStringSync());
  final n7 = p.slots(7);

  Map<String, dynamic> xdoc(String date, int day, int n) => {
        'v': 1,
        'date': date,
        'day': day,
        'title': p.f(day),
        'ex': {
          for (var i = 0; i < n; i++)
            '$i': {'at': 1, 'ar': 'a', 'en': 'b', 'alt': 0}
        },
        'at': 1,
        'upd': 1,
      };

  Docs full() => {'x_2026-11-28': xdoc('2026-11-28', 7, n7)};

  test('posOf', () {
    expect(posOf(7), 0);
    expect(posOf(11), 4);
    expect(posOf(2), -1);
    expect(p.gym.length, 14);
    expect(posOf(12), 0);
    expect(posOf(13), 2);
  });

  test('names', () {
    expect([for (var i = 7; i < 11; i++) p.t(i)],
        ['اليوم 1', 'اليوم 2', 'اليوم 3', 'اليوم 4']);
    expect(p.t(11), 'اليوم 5');
  });

  test('next follows last done, no weekday logic', () {
    expect(nextPos({}, p, '2026-11-28'), 0);
    expect(nextPos({}, p, '2026-12-02'), 0);
    expect(nextPos(full(), p, '2026-11-30'), 1);
    expect(nextPos(full(), p, '2026-12-08'), 1);
    final d2 = {'x_2026-11-28': xdoc('2026-11-28', 8, p.slots(8))};
    expect(nextPos(d2, p, '2026-12-01'), 2);
  });

  test('cycle completes then Day 1', () {
    final g = {
      for (var i = 0; i < 5; i++)
        'x_2026-11-${20 + i}': {
          ...xdoc('2026-11-${20 + i}', 7 + i, p.slots(7 + i)),
          'at': 1000 + i
        }
    };
    expect(nextPos(g, p, '2026-11-28'), 0);
    expect(week(g, p, '2026-11-28'), List.filled(5, 'done'));
  });

  test('two week gap keeps state, no date reset', () {
    final g = {
      'x_2026-11-14': {...xdoc('2026-11-14', 7, p.slots(7)), 'at': 1000},
      'x_2026-11-15': {...xdoc('2026-11-15', 8, p.slots(8)), 'at': 2000},
    };
    expect(nextPos(g, p, '2026-11-30'), 2);
    expect(week(g, p, '2026-11-30').sublist(0, 4),
        ['done', 'done', 'none', 'none']);
    expect(nextPos(g, p, '2026-12-14'), 2);
  });

  test('reset makes Day 1 next, undo restores', () async {
    final g = {
      'x_2026-11-28': {...xdoc('2026-11-28', 7, p.slots(7)), 'at': 1000}
    };
    expect(nextPos(g, p, '2026-12-01'), 1);
    final w = <String, Map<String, dynamic>>{};
    final old = await resetCycle(g, 9999999999999, (c, id, d) async {
      g[id] = d;
      w['$c/$id'] = d;
    });
    expect(w['gym/cycle'], {'from': 9999999999999});
    expect(nextPos(g, p, '2026-12-01'), 0);
    expect(week(g, p, '2026-12-01').sublist(0, 4), List.filled(4, 'none'));
    await undoReset(old, (c, id, d) async => g[id] = d);
    expect(nextPos(g, p, '2026-12-01'), 1);
  });

  test('tick and untick', () async {
    final gym = <String, Map<String, dynamic>>{};
    final writes = <String>[];
    final logs = <bool>[];
    Future<void> w(String c, String id, Map<String, dynamic> d) async {
      writes.add('$c/$id');
      gym[id] = d;
    }

    final now = DateTime(2026, 11, 28, 10);
    final d = await tick(gym, p, 0, 0, now,
        write: w, patchLog: (_, g) async => logs.add(g), haptic: false);
    expect(d!['day'], 7);
    expect(d['title'], p.f(7));
    expect((d['ex'] as Map)['0']['alt'], 0);
    expect(writes, ['gym/x_2026-11-28']);
    expect(logs, [true]);
    final d2 = await tick(gym, p, 0, 0, now,
        write: w, patchLog: (_, g) async => logs.add(g), haptic: false);
    expect((d2!['ex'] as Map).containsKey('0'), false);
    expect(logs, [true, false]);
  });

  test('locked tick writes nothing', () async {
    final gym = <String, Map<String, dynamic>>{
      'x_2026-12-02': xdoc('2026-12-02', 7, 2)
    };
    var wrote = 0;
    String? said;
    final r = await tick(gym, p, 1, 0, DateTime(2026, 12, 2, 10),
        write: (a, b, c) async => wrote++,
        patchLog: (a, b) async => wrote++,
        say: (s) => said = s,
        haptic: false);
    expect(r, isNull);
    expect(wrote, 0);
    expect(said, 'النهارده متسجل ${p.f(7)}');
  });

  test('week states', () {
    final g3 = {'x_2026-11-28': xdoc('2026-11-28', 7, 3)};
    final w3 = week(g3, p, '2026-11-30');
    expect(w3[0], 'part');
    expect(w3[4], 'none');
    expect(week(full(), p, '2026-11-30')[0], 'done');
  });

  test('old x doc is a session and never written', () {
    final old = {
      'v': 1,
      'date': '2026-11-25',
      'day': 0,
      'title': 'صدر وكتف وتراي',
      'ex': {
        '0': {'at': 1, 'ar': 'a', 'en': 'b', 'alt': 0}
      },
      'at': 1,
      'upd': 1
    };
    final before = jsonEncode(old);
    final s = sessions({'x_2026-11-25': old}, p);
    expect(s.length, 1);
    expect(s.first.day, 0);
    expect(jsonEncode(old), before);
  });

  test('food line', () {
    expect(foodLine({}), 'اليوم: بروتين 160 جرام · 2200 لـ 2250 سعرة');
    expect(
        foodLine({
          'goal': {'proteinT': 200, 'kcalT': 2450}
        }),
        'اليوم: بروتين 200 جرام · 2450 سعرة');
  });

  test('weight helpers', () {
    final g = {
      'w_2026-11-20': {'kg': 80.0, 'at': 1},
      'w_2026-11-25': {'kg': 79.4, 'at': 1},
    };
    expect(defaultKg(g, '2026-11-25'), 79.4);
    expect(defaultKg(g, '2026-12-01'), 79.4);
    expect(defaultKg({}, '2026-12-01'), 70);
    expect(roundKg(10), 20);
    expect(roundKg(80.04), 80);
  });

  test('MOCKDATA gym untouched', () {
    final path = Platform.environment['MOCKDATA'];
    if (path == null) return;
    final real = jsonDecode(File(path).readAsStringSync()) as Map;
    final gymRaw = (real['gym'] as Map?) ?? {};
    final gym = <String, Map<String, dynamic>>{
      for (final e in gymRaw.entries) e.key as String: (e.value as Map).cast<String, dynamic>()
    };
    final before = {
      for (final e in gym.entries)
        if (e.key.startsWith('x_')) e.key: jsonEncode(e.value)
    };
    sessions(gym, p);
    week(gym, p, '2026-12-01');
    nextPos(gym, p, '2026-12-01');
    for (final e in before.entries) {
      expect(jsonEncode(gym[e.key]), e.value);
    }
  });

  test('v3 plan: 5 exercises a day, legs twice, core and forearms', () {
    for (final i in gymIdx) {
      expect(p.slots(i), 5, reason: p.f(i));
    }
    final ms = [for (final i in gymIdx) for (final s in p.sl(i)!) (s as Map)['m']];
    expect(ms.where((m) => m == 'core').length, greaterThanOrEqualTo(3));
    expect(ms.where((m) => m == 'forearms').length, greaterThanOrEqualTo(3));
    expect([for (final i in gymIdx) p.f(i)].where((f) => f.contains('سفلي')).length, 2);
  });

  test('after D5 the cycle starts again at Day 1', () {
    final g = {
      for (var i = 0; i < 4; i++)
        'x_2026-12-${10 + i}': {...xdoc('2026-12-${10 + i}', 7 + i, p.slots(7 + i)), 'at': 1000 + i}
    };
    expect(nextPos(g, p, '2026-12-15'), 4);
    g['x_2026-12-15'] = {...xdoc('2026-12-15', 11, p.slots(11)), 'at': 2000};
    expect(nextPos(g, p, '2026-12-16'), 0);
  });

  test('gym log: one line per visit and weekly count', () {
    final g = {
      'x_2026-12-19': {...xdoc('2026-12-19', 7, 3), 'at': 1},
      'x_2026-12-20': {...xdoc('2026-12-20', 8, 5), 'at': 2},
      'x_2026-12-10': {...xdoc('2026-12-10', 9, 5), 'at': 3},
    };
    final log = gymLog(g, p);
    expect([for (final v in log) v.date], ['2026-12-20', '2026-12-19', '2026-12-10']);
    expect(log[1].sets, 3);
    expect(visitsThisWeek(log, '2026-12-22'), 2);
  });

  test('4-day mode: merged upper days, cap 5, cycle of 4', () {
    for (final i in gymIdx4) {
      expect(p.slots(i), lessThanOrEqualTo(5), reason: p.f(i));
    }
    final ms = [for (final i in gymIdx4) for (final s in p.sl(i)!) (s as Map)['ex'][0]['en']];
    for (final must in ['Dumbbell Lateral Raise', 'Rope Triceps Pushdown', 'Machine Biceps Curl', "Farmer's Walk", 'Dead Hang']) {
      expect(ms.contains(must), true, reason: must);
    }
    expect([for (final i in gymIdx4) p.t(i)], ['اليوم 1', 'اليوم 2', 'اليوم 3', 'اليوم 4']);
    final Docs g = {
      'prefs': {'days': 4},
      for (var i = 0; i < 4; i++)
        'x_2026-12-${10 + i}': {...xdoc('2026-12-${10 + i}', gymIdx4[i], p.slots(gymIdx4[i])), 'at': 1000 + i}
    };
    expect(lenFor(g), 4);
    expect(week(g, p, '2026-12-14'), List.filled(4, 'done'));
    expect(nextPos(g, p, '2026-12-14'), 0);
    // a 5-day Day 1 logged earlier still counts as Day 1 in 4-day mode
    final Docs h = {'prefs': {'days': 4}, 'x_2026-12-10': {...xdoc('2026-12-10', 7, p.slots(7)), 'at': 1}};
    expect(nextPos(h, p, '2026-12-11'), 1);
    // and back to 5 days, Day 5 is reachable again
    final Docs k = {'prefs': {'days': 5}, ...g}..['prefs'] = {'days': 5};
    expect(lenFor(k), 5);
    expect(nextPos(k, p, '2026-12-14'), 4);
  });
}
