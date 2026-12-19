import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:focuslock/logic.dart';
import 'package:focuslock/native.dart';
import 'package:focuslock/screens.dart';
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
}
