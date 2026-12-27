import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/store.dart';
import 'package:phone/domain/gym.dart';
import 'package:phone/ui/gym_screen.dart';
import 'package:phone/ui/theme.dart';
import 'package:phone/ui/toast.dart';

void main() {
  sqfliteFfiInit();
  final p = GymProgram.fromJson(File('assets/gym.json').readAsStringSync());
  final now = DateTime(2026, 11, 28, 10); // Saturday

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

  Widget app(Store s) => MaterialApp(
        theme: buildTheme(),
        scaffoldMessengerKey: messengerKey,
        home: Scaffold(body: GymScreen(s, program: p, clock: () => now)),
      );

  testWidgets('strip, tick, hold, extra day', (t) async {
    t.view.physicalSize = const Size(900, 2800);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.pumpWidget(app(s));
    for (var i = 0; i < 5; i++) {
      expect(find.byKey(Key('strip-$i')), findsOneWidget);
    }
    expect(find.text(p.f(7)), findsOneWidget);
    for (var i = 0; i < p.slots(7); i++) {
      expect(find.byKey(Key('row-$i')), findsOneWidget);
    }
    expect(find.byKey(Key('row-${p.slots(7)}')), findsNothing);

    await t.tap(find.byKey(const Key('row-0')));
    await settle(t);
    expect((t.widget(find.byKey(const Key('foot-count'))) as Text).data, '1 من ${p.slots(7)}');
    expect(find.byKey(const Key('gym-log')), findsOneWidget);
    expect(find.text('الأسبوع ده 1 من 5'), findsOneWidget);
    expect(s.get('gym', 'x_2026-11-28')!['day'], 7);

    await t.longPress(find.byKey(const Key('row-2')));
    await t.pumpAndSettle();
    for (var j = 0; j < 3; j++) {
      expect(find.byKey(Key('alt-$j')), findsOneWidget);
    }
    await t.tap(find.byKey(const Key('alt-1')));
    await settle(t);
    await t.pumpAndSettle();
    expect(s.get('gym', 'prefs')!['alts']['7-2'], 1);

    await t.tap(find.byKey(const Key('strip-4')));
    await t.pump();
    expect(find.text('كتف وذراع وبطن'), findsOneWidget);
    expect(find.text('اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · اليوم ٥ · راحة'), findsOneWidget);

    await t.tap(find.byKey(const Key('days-toggle')));
    await settle(t);
    await t.pumpAndSettle();
    expect(s.get('gym', 'prefs')!['days'], 4);
    expect(find.byKey(const Key('strip-4')), findsNothing);
    expect(find.text('اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · مشي طويل'), findsOneWidget);
    expect(find.text('أسبوع ٤ أيام · رجوع لـ ٥'), findsOneWidget);
    await t.tap(find.byKey(const Key('days-toggle')));
    await settle(t);
    await t.pumpAndSettle();
    expect(s.get('gym', 'prefs')!['days'], 5);
    expect(find.byKey(const Key('strip-4')), findsOneWidget);
  });
}
