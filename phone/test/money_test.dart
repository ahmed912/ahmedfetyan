import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/store.dart';
import 'package:phone/domain/money.dart';

MoneyData _d({
  Map<String, Map<String, dynamic>> fin = const {},
  Map<String, Map<String, dynamic>> flog = const {},
  Map<String, Map<String, dynamic>> acc = const {},
  Map<String, dynamic>? fx,
  DateTime? now,
}) =>
    MoneyData(
        fin: fin,
        flog: flog,
        acc: acc,
        fx: fx,
        cfg: const {'cur': 'EGP', 'rate': 50},
        now: now ?? DateTime(2026, 12, 1, 10));

void main() {
  sqfliteFfiInit();

  test('parseAmt', () {
    final r = parseAmt('1000-2000');
    expect(r.a, 1000);
    expect(r.b, 2000);
    final s = parseAmt('1,500');
    expect(s.a, 1500);
    expect(s.b, null);
  });

  test('finShift', () {
    expect(finShift('2026-12-01', 1, 0, 1), '2027-01-01');
    expect(finShift('2026-12-01', 0, 10, -1), '2026-11-21');
  });

  test('money', () {
    expect(money(1234.5, 'USD'), '\$1,234.5');
    expect(money(10, 'EGP'), '10 EGP');
    expect(money(10, 'EGP', hide: true), '•••••• EGP');
  });

  test('conv', () {
    final fx = {
      'rates': {'USD': 1, 'EGP': 50}
    };
    expect(conv(100, 'USD', 'EGP', fx: fx), 5000);
    expect(conv(100, 'USD', 'XYZ', fx: fx), null);
  });

  test('accBal', () {
    const t = 1000000;
    final today = DateTime(2026, 12, 1, 10);
    final acc = {
      'a1': {'bal': 1000, 'cur': 'EGP', 'asOf': t}
    };
    Map<String, dynamic> log(int at, {bool excl = false, String? date}) => {
          'date': date ?? '2026-12-01',
          'amount': 200,
          'cur': 'EGP',
          'dir': 'out',
          'acct': 'a1',
          'at': at,
          if (excl) 'excl': true,
        };
    expect(_d(acc: acc, flog: {'l1': log(t + 1)}, now: today).accBal('a1'), 800);
    expect(
        _d(acc: acc, flog: {'l1': log(t + 1, excl: true)}, now: today).accBal('a1'),
        1000);
    expect(_d(acc: acc, flog: {'l1': log(t)}, now: today).accBal('a1'), 1000);
  });

  test('payItem recurring and one time', () {
    final d = _d(fin: {
      'f1': {'name': 'Net', 'amount': 100, 'rep': 1, 'next': '2026-12-01'},
      'f2': {'name': 'Once', 'amount': 5, 'rep': 0, 'next': '2026-12-01'},
    });
    final w = d.payItem('f1', ms: 1000);
    expect(w[0].col, 'finlog');
    expect(w[0].doc['item'], 'f1');
    expect(w[1].doc['next'], '2027-01-01');
    expect(w[1].doc['lastPaid'], '2026-12-01');
    final o = d.payItem('f2', ms: 1000);
    expect(o[1].doc['done'], true);
  });

  test('dueList', () {
    final d = _d(fin: {
      'a': {'name': 'A', 'next': '2026-12-10'},
      'b': {'name': 'B', 'next': '2026-12-02'},
      'c': {'name': 'C', 'next': '2026-12-03', 'done': true},
      'd': {'name': 'D', 'next': '2026-12-03', 'dir': 'in'},
    });
    final l = d.dueList();
    expect(l.map((x) => x['id']).toList(), ['b', 'a']);
  });

  test('finStats on MOCKDATA, outbox unchanged', () async {
    final p = Platform.environment['MOCKDATA'];
    if (p == null) {
      markTestSkipped('MOCKDATA missing');
      return;
    }
    final j = (jsonDecode(File(p).readAsStringSync()) as Map).cast<String, dynamic>();
    Map<String, Map<String, dynamic>> col(String c) => {
          for (final e in ((j[c] ?? {}) as Map).entries)
            e.key as String: (e.value as Map).cast<String, dynamic>()
        };
    final db = await openPhoneDb(
        path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    final store = Store(db, uid: () => 'u');
    await store.load();
    final before = (await store.outboxRows()).length;
    final d = MoneyData(
        fin: col('fin'),
        flog: col('finlog'),
        acc: col('acct'),
        cfg: const {'cur': 'EGP', 'rate': 50},
        now: DateTime(2026, 12, 1));
    final s = d.finStats();
    expect(s.inn.isFinite && s.out.isFinite && s.left.isFinite, true);
    expect(d.chartData().length, 6);
    expect(d.accTotal('EGP').t.isFinite, true);
    expect((await store.outboxRows()).length, before);
  });
}
