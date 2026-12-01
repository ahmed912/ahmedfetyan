import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'db.dart';
import 'ops.dart';

/// Collections written as `apply` (diff ops), same as the web SAFE set.
const safeCols = {'logs', 'fin', 'finlog', 'buy', 'acct'};

/// Local store: memory map per col over the `docs` table, plus the outbox.
/// The UI reads only this. Writes are instant locally and queued for the server.
class Store extends ChangeNotifier {
  final Database db;
  final String? Function() uid;
  final int Function() now;

  /// Called after something was enqueued (the sync engine pushes).
  VoidCallback? onEnqueue;

  /// Outbox row currently being sent. Never coalesced into.
  int? inFlightSeq;

  final Map<String, Map<String, Map<String, dynamic>>> _mem = {};
  Future<void> _lock = Future.value();

  Store(this.db, {required this.uid, int Function()? now})
      : now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  /// Runs [f] after all earlier locked work. Store writes and the sync
  /// engine's row pick/delete share this lock so a coalesce can not race a push.
  Future<T> locked<T>(Future<T> Function() f) {
    final c = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        c.complete(await f());
      } catch (e, s) {
        c.completeError(e, s);
      }
    });
    return c.future;
  }

  Future<void> load() async {
    _mem.clear();
    for (final r in await db.query('docs')) {
      (_mem[r['col'] as String] ??= {})[r['id'] as String] =
          (jsonDecode(r['data'] as String) as Map).cast<String, dynamic>();
    }
    notifyListeners();
  }

  // ---------- reads ----------
  Map<String, dynamic>? get(String col, String id) => _mem[col]?[id];
  Map<String, Map<String, dynamic>> all(String col) =>
      Map.unmodifiable(_mem[col] ?? {});

  // ---------- meta ----------
  Future<String?> getMeta(String k) async {
    final r = await db.query('meta', where: 'k=?', whereArgs: [k]);
    return r.isEmpty ? null : r.first['v'] as String?;
  }

  Future<void> setMeta(String k, String? v) async {
    if (v == null) {
      await db.delete('meta', where: 'k=?', whereArgs: [k]);
    } else {
      await db.insert('meta', {'k': k, 'v': v},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---------- writes (local first, then queued) ----------
  Future<void> write(String col, String id, Map<String, dynamic> newDoc) {
    final doc = (clone(newDoc) as Map).cast<String, dynamic>();
    final old = _mem[col]?[id];
    (_mem[col] ??= {})[id] = doc;
    notifyListeners();
    return _enqueueAfter(() async {
      await db.insert(
          'docs', {'col': col, 'id': id, 'data': jsonEncode(doc)},
          conflictAlgorithm: ConflictAlgorithm.replace);
      if (safeCols.contains(col)) {
        final ops = diffObj(old ?? {}, doc);
        if (ops.isEmpty) return false;
        await _enqueue('apply', col, id, ops);
      } else {
        await _enqueue('set', col, id, doc);
      }
      return true;
    });
  }

  Future<void> remove(String col, String id) {
    _mem[col]?.remove(id);
    notifyListeners();
    return _enqueueAfter(() async {
      await db.delete('docs', where: 'col=? AND id=?', whereArgs: [col, id]);
      await _enqueue('del', col, id, null);
      return true;
    });
  }

  /// Streak log: queued as apply on logs/date. Does not touch local docs.
  Future<void> patchLog(String date, bool gym) => _enqueueAfter(() async {
        await _enqueue('apply', 'logs', date, [
          {'p': ['date'], 'set': date},
          {'p': ['gym'], 'set': gym},
        ]);
        return true;
      });

  Future<void> _enqueueAfter(Future<bool> Function() f) async {
    final did = await locked(f);
    if (did) onEnqueue?.call();
  }

  /// Must run inside [locked].
  Future<void> _enqueue(String op, String col, String id, dynamic body) async {
    final u = uid() ?? await getMeta('uid') ?? '';
    final last = await db.query('outbox', orderBy: 'seq DESC', limit: 1);
    if (last.isNotEmpty) {
      final r = OutboxRow.fromMap(last.first);
      if (r.status == 'pending' &&
          r.seq != inFlightSeq &&
          r.uid == u &&
          r.col == col &&
          r.id == id &&
          r.op == op &&
          (op == 'set' || op == 'apply')) {
        final nb = op == 'set'
            ? jsonEncode(body)
            : jsonEncode([...(r.bodyJson as List), ...(body as List)]);
        await db.update('outbox', {'body': nb},
            where: 'seq=?', whereArgs: [r.seq]);
        notifyListeners();
        return;
      }
    }
    await db.insert('outbox', {
      'uid': u,
      'op': op,
      'col': col,
      'id': id,
      'body': body == null ? null : jsonEncode(body),
      'status': 'pending',
      'tries': 0,
      'next_at': 0,
      'created_at': now(),
    });
    notifyListeners();
  }

  // ---------- applied from the server (never enqueues) ----------
  Future<bool> hasOutbox(String col, String id) async {
    final r = await db.query('outbox',
        columns: ['seq'],
        where: 'col=? AND id=?',
        whereArgs: [col, id],
        limit: 1);
    return r.isNotEmpty;
  }

  Future<void> putRemote(
      String col, String id, Map<String, dynamic> data, String? updatedAt) {
    return locked(() async {
      if (await hasOutbox(col, id)) return;
      (_mem[col] ??= {})[id] = (clone(data) as Map).cast<String, dynamic>();
      await db.insert(
          'docs',
          {
            'col': col,
            'id': id,
            'data': jsonEncode(data),
            'updated_at': updatedAt,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
      notifyListeners();
    });
  }

  Future<void> dropLocal(String col, String id) {
    return locked(() async {
      if (await hasOutbox(col, id)) return;
      _mem[col]?.remove(id);
      await db.delete('docs', where: 'col=? AND id=?', whereArgs: [col, id]);
      notifyListeners();
    });
  }

  // ---------- outbox views ----------
  Future<List<OutboxRow>> outboxRows() async => (await db.query('outbox',
          orderBy: 'seq'))
      .map(OutboxRow.fromMap)
      .toList();

  /// Different account signed in: clear docs and cursor, keep the outbox
  /// (old rows are held for good), remember the new uid.
  Future<void> switchUid(String newUid) async {
    final old = await getMeta('uid');
    if (old != null && old != newUid) {
      await locked(() async {
        await db.delete('docs');
        _mem.clear();
        await setMeta('cursor', null);
        await setMeta('last_full', null);
        await db.update(
            'outbox', {'status': 'held', 'last_error': 'Other account'},
            where: "uid<>? AND status='pending'", whereArgs: [newUid]);
        notifyListeners();
      });
    }
    await setMeta('uid', newUid);
  }
}
