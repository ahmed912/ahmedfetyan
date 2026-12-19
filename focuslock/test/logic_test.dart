import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:focuslock/logic.dart';
import 'package:focuslock/native.dart';
import 'package:focuslock/screens.dart';
import 'package:focuslock/main.dart';
import 'dart:typed_data';

void main() {
  test('remaining math', () {
    expect(remainingMs(endEpoch: 10000, nowEpoch: 4000), 6000);
    expect(remainingMs(endEpoch: 10000, nowEpoch: 12000), 0);
    // clock moved back: capped by last saved
    expect(remainingMs(endEpoch: 10000, nowEpoch: 1000, lastSaved: 5000), 5000);
    // clock moved forward: elapsed reading wins
    expect(remainingMs(endEpoch: 10000, nowEpoch: 9500, elapsedRemaining: 4000, lastSaved: 6000), 4000);
  });

  test('6 app cap', () {
    var s = <String>[];
    for (var i = 0; i < 9; i++) {
      s = toggleApp(s, 'p$i');
    }
    expect(s.length, 6);
    expect(toggleApp(s, 'p0').length, 5);
  });

  testWidgets('Locked screen has no cancel control', (t) async {
    final icon = Uint8List.fromList(const [
      137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84, 120, 156, 99, 248, 255, 255, 63, 0, 5, 254, 2, 254, 167, 53, 129, 132, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
    ]);
    await t.pumpWidget(MaterialApp(
      home: LockedScreen(remaining: 3600000, apps: [AppInfo('a', 'A', icon)], onLaunch: (_) {}),
    ));
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    // only the emergency call button, never a cancel
    expect(find.byType(TextButton), findsOneWidget);
    expect(find.text('اتصال طوارئ'), findsOneWidget);
    expect(find.textContaining('إلغاء'), findsNothing);
    expect(find.textContaining('الغ'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(IconButton), findsNothing);
    expect(find.text('01:00:00'), findsOneWidget);
  });

  testWidgets('Setup: plus, minus, preset and start', (t) async {
    int? got;
    await t.pumpWidget(MaterialApp(home: SetupScreen(apps: const [], onPerms: () {}, onStart: (ms, _) async => got = ms)));
    expect(find.text('ساعة'), findsWidgets);
    await t.tap(find.byKey(const Key('plus')));
    await t.pump();
    expect(find.text('1 س و 5 د'), findsOneWidget);
    await t.tap(find.byKey(const Key('minus')));
    await t.tap(find.byKey(const Key('minus')));
    await t.pump();
    expect(find.text('55 دقيقة'), findsOneWidget);
    await t.tap(find.text('2 س'));
    await t.pump();
    expect(find.byKey(const Key('time')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('time'))) as Text).data, '2 ساعات');
    await t.tap(find.byKey(const Key('start')));
    await t.pumpAndSettle();
    await t.tap(find.text('ابدأ').last);
    await t.pumpAndSettle();
    expect(got, 120 * 60000);
  });

  testWidgets('Perms: continue only after required', (t) async {
    var done = false;
    await t.pumpWidget(MaterialApp(home: PermsScreen(status: const {'usage': true}, onDone: () => done = true)));
    await t.tap(find.byKey(const Key('perms_done')));
    expect(done, false);
    expect(find.byKey(const Key('perm_overlay')), findsOneWidget);
    await t.pumpWidget(MaterialApp(home: PermsScreen(status: const {'usage': true, 'overlay': true}, onDone: () => done = true)));
    await t.tap(find.byKey(const Key('perms_done')));
    expect(done, true);
  });

  testWidgets('Apps screen renders inside the real app shell and selects', (t) async {
    final apps = [AppInfo('a.one', 'One', Uint8List(0)), AppInfo('b.two', 'Two', Uint8List(0))];
    List<String>? got;
    Future<void> open(BuildContext c) async {
      got = await Navigator.push<List<String>>(
          c, MaterialPageRoute(builder: (_) => AppsScreen(apps: apps, selected: const [])));
    }

    await t.pumpWidget(FocusApp(
      home: Builder(
        builder: (c) => Scaffold(body: TextButton(onPressed: () => open(c), child: const Text('open'))),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
    await t.tap(find.text('Two'));
    await t.pump();
    expect(find.textContaining('(1/6)'), findsOneWidget);
    await t.tap(find.byKey(const Key('done')));
    await t.pumpAndSettle();
    expect(got, ['b.two']);
  });
}
