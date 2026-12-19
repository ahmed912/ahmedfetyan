import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/store.dart';
import 'package:phone/domain/diet.dart';
import 'package:phone/ui/diet_screen.dart';
import 'package:phone/ui/theme.dart';
import 'package:phone/ui/toast.dart';

void main() {
  sqfliteFfiInit();
  final wed = DateTime(2026, 11, 25, 10); // Wednesday, normal day
  final mon = DateTime(2026, 11, 23, 10); // Monday, fasting by default

  Future<Store> mk(WidgetTester t) async {
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(
          path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
    });
    return s;
  }

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump(const Duration(milliseconds: 400));
  }

  Widget app(Store s, DateTime now) => MaterialApp(
        theme: buildTheme(),
        scaffoldMessengerKey: messengerKey,
        home: Scaffold(
            body: DietScreen(s, pick: (_) async => '/nope.jpg', clock: () => now, keep: (p, _) async => p)),
      );

  testWidgets('3 cards normal day, 2 fasting day', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.pumpWidget(app(s, wed));
    for (final k in ['breakfast', 'lunch', 'dinner']) {
      expect(find.byKey(Key('meal-$k')), findsOneWidget);
    }
    expect(find.byKey(const Key('meal-suhoor')), findsNothing);
    await t.tap(find.byKey(const Key('seg-fast')));
    await settle(t);
    expect(find.byKey(const Key('meal-suhoor')), findsOneWidget);
    expect(find.byKey(const Key('meal-iftar')), findsOneWidget);
    expect(find.byKey(const Key('meal-lunch')), findsNothing);
    expect(s.get('diet', 'm_2026-11-25')!['fast'], true);
  });

  testWidgets('Monday defaults to fasting', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.pumpWidget(app(s, mon));
    expect(find.byKey(const Key('meal-iftar')), findsOneWidget);
    expect(find.byKey(const Key('meal-breakfast')), findsNothing);
  });

  testWidgets('saving a meal writes diet doc with the note', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.pumpWidget(app(s, wed));
    await t.tap(find.byKey(const Key('shoot-breakfast')));
    await settle(t);
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.byKey(const Key('meal-note')), 'بيض وفاكهة');
    await t.tap(find.byKey(const Key('meal-save')));
    await settle(t);
    final doc = s.get('diet', 'm_2026-11-25')!;
    expect(doc['meals']['breakfast']['note'], 'بيض وفاكهة');
    expect(doc['meals']['breakfast']['local'], '/nope.jpg');
    expect(find.byKey(const Key('edit-breakfast')), findsOneWidget);
  });

  test('report counts', () {
    final d = <String, Map<String, dynamic>>{
      'm_2026-11-25': {
        'fast': false,
        'meals': {
          'breakfast': {'note': 'a'},
          'lunch': {'note': 'b'},
        }
      },
      'm_2026-11-24': {
        'fast': true,
        'meals': {
          'iftar': {'note': 'c'}
        }
      },
    };
    final r = report(d, '2026-11-24', '2026-11-25');
    expect(r.days, 2);
    expect(r.logged, 3);
    expect(r.expected, 5);
    expect(r.fastDays, 1);
    expect(r.percent, 60);
    expect(r.dates, ['2026-11-25', '2026-11-24']);
  });

  test('report includes gym visits and weight', () {
    final r = report(<String, Map<String, dynamic>>{}, '2026-11-19', '2026-11-25',
        gym: {
          '2026-11-24': [const GymVisit('اليوم 1', 6, 7)],
          '2026-11-10': [const GymVisit('اليوم 2', 5, 6)],
        },
        weights: const [MapEntry('2026-11-01', 97.0), MapEntry('2026-11-22', 96.0)]);
    expect(r.gymDays, 1);
    expect(r.gymSets, 6);
    expect(r.dates, ['2026-11-24']);
    expect(r.wFrom, 97.0);
    expect(r.wTo, 96.0);
  });

  testWidgets('report screen opens with gym, meal photos and ranges', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.runAsync(() async {
      await s.write('diet', 'm_2026-11-25', {
        'fast': false,
        'meals': {
          'breakfast': {'note': 'بيض', 'local': '/nope.jpg', 'at': 0}
        }
      });
      await s.write('gym', 'x_2026-11-24', {
        'day': 7,
        'date': '2026-11-24',
        'ex': {
          '0': {'ar': 'a', 'en': 'a'},
          '1': {'ar': 'b', 'en': 'b'}
        }
      });
    });
    await t.pumpWidget(app(s, wed));
    await t.tap(find.byKey(const Key('report-btn')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('rep-gym')), findsOneWidget);
    expect(find.textContaining('أيام الجيم: 1'), findsOneWidget);
    expect(find.byKey(const Key('gym-2026-11-24')), findsOneWidget);
    expect(find.byKey(const Key('day-2026-11-25')), findsOneWidget);
    expect(find.descendant(of: find.byType(DietReportScreen), matching: find.text('بيض')), findsOneWidget);
    await t.tap(find.byKey(const Key('range-all')));
    await t.pump();
    expect(find.byKey(const Key('rep-range')), findsOneWidget);
  });

  testWidgets('habits tick saves and gallery button exists', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.pumpWidget(app(s, wed));
    expect(find.byKey(const Key('gallery-breakfast')), findsOneWidget);
    await t.tap(find.byKey(const Key('habit-fajr')));
    await settle(t);
    expect(s.get('habits', 'h_2026-11-25')!['fajr'], true);
    expect(find.text('1 من 4'), findsOneWidget);
    await t.tap(find.byKey(const Key('habit-fajr')));
    await settle(t);
    expect(s.get('habits', 'h_2026-11-25')!['fajr'], false);
  });

  test('habit streaks', () {
    final h = <String, Map<String, dynamic>>{
      'h_2026-11-22': {'fajr': true},
      'h_2026-11-23': {'fajr': true},
      'h_2026-11-24': {'fajr': true},
      'h_2026-11-20': {'fajr': true, 'biz': true},
    };
    final st = habitStats(h, '2026-11-19', '2026-11-25');
    expect(st['fajr']!.done, 4);
    expect(st['fajr']!.streak, 3);
    expect(st['fajr']!.best, 3);
    expect(st['biz']!.done, 1);
    expect(st['biz']!.streak, 0);
  });
}
