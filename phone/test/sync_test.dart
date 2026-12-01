import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/ops.dart';
import 'package:phone/data/store.dart';
import 'package:phone/data/sync.dart';
import 'fake_remote.dart';

class Rig {
  late Store store;
  late SyncEngine eng;
  final remote = FakeRemote();
  String? uid = 'u1';
  int t = 1000000;
  Future<void> init() async {
    final db = await openPhoneDb(
        path: inMemoryDatabasePath, factory: databaseFactoryFfi);
    store = Store(db, uid: () => uid, now: () => t);
    eng = SyncEngine(remote, store, uid: () => uid, now: () => t);
    await store.load();
  }

  Future<List<OutboxRow>> rows() => store.outboxRows();
}

void main() {
  sqfliteFfiInit();
  late Rig r;
  setUp(() async {
    r = Rig();
    await r.init();
  });

  test('offline: 3 writes coalesce into 1 row, then push drains', () async {
    r.eng.online = false;
    for (var i = 1; i <= 3; i++) {
      await r.store.write('gym', 'x_2026-12-05', {'v': 1, 'n': i});
    }
    final rows = await r.rows();
    expect(rows.length, 1);
    expect(r.store.get('gym', 'x_2026-12-05'), {'v': 1, 'n': 3});
    expect(r.remote.data.isEmpty, true);

    r.eng.online = true;
    await r.eng.push();
    expect((await r.rows()).length, 0);
    expect(r.remote.data['gym']!['x_2026-12-05'], {'v': 1, 'n': 3});
  });

  test('apply coalescing sums ops', () async {
    r.eng.online = false;
    await r.store.write('fin', 'f1', {'name': 'a'});
    await r.store.write('fin', 'f1', {'name': 'a', 'amount': 5});
    final rows = await r.rows();
    expect(rows.length, 1);
    expect(rows.first.op, 'apply');
    expect((rows.first.bodyJson as List).length, 2);
  });

  test('pending doc is never overwritten by pull', () async {
    r.eng.online = false;
    await r.store.write('gym', 'prefs', {'alts': {'7-0': 1}});
    r.eng.online = true;
    r.remote.seed('gym', 'prefs', {'alts': {'7-0': 2}});
    r.remote.seed('gym', 'other', {'a': 1});
    await r.eng.pull(full: true);
    expect(r.store.get('gym', 'prefs'), {'alts': {'7-0': 1}});
    expect(r.store.get('gym', 'other'), {'a': 1});
  });

  test('never drop: held on permanent error, next row pushed, retry works',
      () async {
    r.eng.online = false;
    await r.store.write('gym', 'a', {'k': 1});
    await r.store.write('gym', 'b', {'k': 2});
    r.eng.online = true;
    r.remote.failNext('23505');
    await r.eng.push();
    var rows = await r.rows();
    expect(rows.length, 1);
    expect(rows.first.id, 'a');
    expect(rows.first.status, 'held');
    expect(rows.first.lastError, isNotNull);
    expect(r.remote.data['gym']!['b'], {'k': 2});
    await r.eng.retryHeld();
    expect((await r.rows()).length, 0);
    expect(r.remote.data['gym']!['a'], {'k': 1});
  });

  test('transient error keeps pending with backoff', () async {
    r.eng.online = false;
    await r.store.write('gym', 'a', {'k': 1});
    r.eng.online = true;
    r.remote.failNext('08006');
    await r.eng.push();
    final row = (await r.rows()).single;
    expect(row.status, 'pending');
    expect(row.tries, 1);
    expect(row.nextAt, r.t + 2000);
    // not retried before next_at
    await r.eng.push();
    expect((await r.rows()).length, 1);
    r.t += 3000;
    await r.eng.push();
    expect((await r.rows()).length, 0);
  });

  test('slowMerge when doc_apply is missing', () async {
    r.remote.seed('fin', 'f1', {'name': 'a', 'amount': 1, 'keep': true});
    r.remote.noApply = true;
    r.eng.online = false;
    await r.store.write('fin', 'f1', {'name': 'a', 'amount': 1, 'keep': true});
    await r.store.write('fin', 'f1', {'name': 'b', 'amount': 1, 'keep': true});
    r.eng.online = true;
    await r.eng.push();
    expect((await r.rows()).length, 0);
    final ops = diffObj({'name': 'a', 'amount': 1, 'keep': true},
        {'name': 'b', 'amount': 1, 'keep': true});
    expect(r.remote.data['fin']!['f1'],
        applyOps({'name': 'a', 'amount': 1, 'keep': true}, ops));
    expect(r.remote.calls['update'], 1);
  });

  test('full pull removes missing local docs but keeps pending ones',
      () async {
    r.eng.online = false;
    await r.store.putRemote('buy', 'b1', {'name': 'x'}, null);
    await r.store.write('buy', 'b2', {'name': 'y'});
    r.eng.online = true;
    r.remote.seed('buy', 'b3', {'name': 'z'});
    await r.eng.pull(full: true);
    expect(r.store.get('buy', 'b1'), isNull);
    expect(r.store.get('buy', 'b2'), isNotNull);
    expect(r.store.get('buy', 'b3'), isNotNull);
  });

  test('other uid rows are never pushed', () async {
    await r.store.db.insert('outbox', {
      'uid': 'u1',
      'op': 'set',
      'col': 'gym',
      'id': 'a',
      'body': jsonEncode({'k': 1}),
      'created_at': 1,
    });
    r.uid = 'u2';
    await r.eng.push();
    expect((await r.rows()).length, 1);
    expect(r.remote.calls['upsert'], isNull);
  });

  test('patchLog enqueues apply and creates no docs row', () async {
    r.eng.online = false;
    await r.store.patchLog('2026-12-05', true);
    final row = (await r.rows()).single;
    expect(row.col, 'logs');
    expect(row.id, '2026-12-05');
    expect(row.op, 'apply');
    expect(row.bodyJson, [
      {'p': ['date'], 'set': '2026-12-05'},
      {'p': ['gym'], 'set': true},
    ]);
    expect(await r.store.db.query('docs'), isEmpty);
  });

  test('remove is a queued del', () async {
    r.remote.seed('buy', 'b1', {'name': 'x'});
    await r.eng.pull(full: true);
    r.eng.online = false;
    await r.store.remove('buy', 'b1');
    expect(r.store.get('buy', 'b1'), isNull);
    r.eng.online = true;
    await r.eng.push();
    expect(r.remote.data['buy']!.containsKey('b1'), false);
  });

  test('sign in then data appears', () async {
    r.remote.seed('gym', 'x_2026-12-05', {'v': 1});
    r.uid = null;
    await r.eng.pull(full: true);
    expect(r.store.get('gym', 'x_2026-12-05'), null);
    r.uid = 'u1';
    var n = 0;
    r.store.addListener(() => n++);
    await r.eng.onSignedIn();
    expect(r.store.get('gym', 'x_2026-12-05'), {'v': 1});
    expect(n > 0, true);
    r.eng.stop();
  });
}
