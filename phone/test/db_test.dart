import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';

void main() {
  sqfliteFfiInit();

  test('schema, doc roundtrip, outbox seq', () async {
    final db = await openPhoneDb(
        path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    final names = (await db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type='table'"))
        .map((r) => r['name'])
        .toSet();
    expect(names.containsAll(['docs', 'outbox', 'meta']), true);

    final doc = {'kg': 80.5, 'at': 1};
    await db.insert('docs',
        {'col': 'gym', 'id': 'w_2026-12-05', 'data': jsonEncode(doc)});
    final r = await db.query('docs', where: 'col=? AND id=?', whereArgs: ['gym', 'w_2026-12-05']);
    expect(jsonDecode(r.first['data'] as String), doc);

    Future<int> ins() => db.insert('outbox', {
          'uid': 'u',
          'op': 'set',
          'col': 'gym',
          'id': 'x',
          'created_at': 1,
        });
    final a = await ins();
    final b = await ins();
    expect(b, a + 1);
    await db.close();
  });
}
