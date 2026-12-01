import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/store.dart';
import 'package:phone/ui/capture_bar.dart';
import 'package:phone/ui/theme.dart';
import 'package:phone/ui/toast.dart';

void main() {
  sqfliteFfiInit();
  final now = DateTime(2026, 12, 1, 10); // Tuesday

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
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump(const Duration(milliseconds: 400));
  }

  Widget app(Store s) => MaterialApp(
        theme: buildTheme(),
        scaffoldMessengerKey: messengerKey,
        home: Scaffold(body: CaptureBar(s, clock: () => now)),
      );

  testWidgets('idea, empty, hold for kind', (t) async {
    final s = await mk(t);
    await t.pumpWidget(app(s));

    await t.tap(find.widgetWithText(FilledButton, 'Add'));
    await settle(t);
    expect(s.all('notes'), isEmpty);

    await t.enterText(find.byKey(const Key('cap-field')), 'Call the bank');
    await t.tap(find.widgetWithText(FilledButton, 'Add'));
    await settle(t);
    expect(s.all('notes').length, 1);
    final d = s.all('notes').values.first;
    expect(d['type'], 'idea');
    expect(d['status'], 'inbox');
    expect(d['review'], '2026-12-04');
    expect(d['n'], 0);
    late List rows;
    await t.runAsync(() async => rows = await s.outboxRows());
    expect(rows.length, 1);
    expect(rows.first.op, 'set');
    expect(rows.first.col, 'notes');
    expect(find.text('Call the bank'), findsNothing);

    await t.enterText(find.byKey(const Key('cap-field')), 'Felt good');
    await t.longPress(find.widgetWithText(FilledButton, 'Add'));
    await t.pumpAndSettle();
    for (final x in ['Idea', 'Reflection', 'Insight', 'Task note', 'LinkedIn']) {
      expect(find.text(x), findsOneWidget);
    }
    await t.tap(find.text('Reflection'));
    await t.pumpAndSettle();
    await settle(t);
    final v = s.all('voice').entries.toList();
    expect(v.length, 1);
    expect(v.first.key.startsWith('t'), true);
    expect(v.first.value['kind'], 'reflection');
    expect(v.first.value['secs'], 0);

    await t.enterText(find.byKey(const Key('cap-field')), 'Another');
    await t.tap(find.widgetWithText(FilledButton, 'Add'));
    await settle(t);
    expect(s.all('notes').length, 2);
    expect(s.all('voice').length, 1);
  });
}
