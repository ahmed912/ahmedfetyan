import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/store.dart';
import 'package:phone/ui/money_screen.dart';
import 'package:phone/ui/theme.dart';
import 'package:phone/ui/toast.dart';

void main() {
  sqfliteFfiInit();
  final now = DateTime(2026, 12, 1, 10);
  final ms = now.millisecondsSinceEpoch;

  Future<Store> mk(WidgetTester t) async {
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(
          path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
      await s.putRemote('acct', 'a1',
          {'name': 'CIB', 'kind': 'Bank', 'cur': 'EGP', 'bal': 5000, 'asOf': ms - 9999999}, null);
      await s.putRemote('acct', 'a2',
          {'name': 'Cash', 'kind': 'Cash', 'cur': 'EGP', 'bal': 100, 'asOf': ms - 9999999}, null);
      await s.putRemote('fin', 'f1',
          {'name': 'Internet', 'amount': 300, 'cur': 'EGP', 'dir': 'out', 'rep': 1, 'next': '2026-12-03'}, null);
      await s.putRemote('finlog', 'l1',
          {'date': '2026-12-01', 'name': 'Coffee', 'amount': 20, 'cur': 'EGP', 'dir': 'out', 'at': ms - 5000}, null);
      await s.putRemote('finlog', 'l2',
          {'date': '2026-12-01', 'name': 'Fee', 'amount': 50, 'cur': 'EGP', 'dir': 'out', 'at': ms - 4000}, null);
    });
    return s;
  }

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump(const Duration(milliseconds: 400));
  }

  Widget app(Store s) => MaterialApp(
        theme: buildTheme(),
        scaffoldMessengerKey: messengerKey,
        home: Scaffold(
            body: MoneyScreen(s, clock: () => now, fxLoader: () async => null)),
      );

  testWidgets('hero, cards, add, log, history, swipe undo', (t) async {
    t.view.physicalSize = const Size(800, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await mk(t);
    await t.pumpWidget(app(s));
    await settle(t);
    expect(find.text('Your budget: all accounts now'), findsOneWidget);
    for (final x in ['Upcoming', 'History', 'Accounts', 'More']) {
      expect(find.text(x), findsOneWidget);
    }

    await t.tap(find.widgetWithText(FilledButton, 'Add'));
    await t.pumpAndSettle();
    for (final x in ['Recurring payment', 'Payment to make', 'Money out', 'Money in', 'To buy']) {
      expect(find.text(x), findsOneWidget);
    }
    await t.tap(find.text('Money out'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('f-what')), 'Lunch');
    await t.enterText(find.byKey(const Key('f-amt')), '150');
    await t.tap(find.widgetWithText(FilledButton, 'Log'));
    await settle(t);

    final log = s.all('finlog').values.where((l) => l['name'] == 'Lunch').toList();
    expect(log.length, 1);
    expect(log.first['dir'], 'out');
    expect(log.first['amount'], 150);
    late List rows;
    await t.runAsync(() async => rows = await s.outboxRows());
    expect(rows.length, 1);
    expect(rows.first.op, 'apply');
    expect(rows.first.col, 'finlog');

    await t.tap(find.text('History'));
    await t.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);
    await t.drag(find.text('Lunch'), const Offset(-600, 0));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Lunch'), findsNothing);
    expect(find.text('Undo'), findsOneWidget);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  });
}
