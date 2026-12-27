import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'db.dart';
import 'ops.dart';
import 'remote.dart';
import 'store.dart';

const syncCols = ['gym', 'fin', 'finlog', 'buy', 'acct', 'diet', 'habits', 'eng'];

class SyncEngine extends ChangeNotifier {
  final Remote remote;
  final Store store;
  final String? Function() uid;
  final int Function() now;

  /// UI hook for the toast `All changes synced`.
  void Function(String)? onToast;

  bool online = true;
  bool authLost = false;
  int pendingCount = 0;
  int heldCount = 0;
  int _oldestPending = 0; // created_at of oldest pending row, 0 if none
  bool _hadRows = false;

  Future<void>? _run;
  bool _again = false;
  Future<void>? _pullRun;
  Timer? _tPush, _tPull, _tChip;
  StreamSubscription<LiveEvent>? _live;

  SyncEngine(this.remote, this.store,
      {required this.uid, int Function()? now})
      : now = now ?? (() => DateTime.now().millisecondsSinceEpoch) {
    store.onEnqueue = () => unawaited(push());
  }

  // ---------- lifecycle ----------
  void start() {
    _tPush = Timer.periodic(const Duration(seconds: 15), (_) {
      if (pendingCount > 0) unawaited(push());
    });
    _tPull = Timer.periodic(
        const Duration(minutes: 5), (_) => unawaited(pull()));
    _tChip = Timer.periodic(
        const Duration(seconds: 5), (_) => unawaited(refreshStats()));
    unawaited(refreshStats());
  }

  void stop() {
    _tPush?.cancel();
    _tPull?.cancel();
    _tChip?.cancel();
    _tPush = _tPull = _tChip = null;
    stopRealtime();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  void setOnline(bool v) {
    if (online == v) return;
    online = v;
    notifyListeners();
    if (v) {
      unawaited(push());
      unawaited(pull());
    }
  }

  /// Signed in (or already signed in at startup): adopt the uid, full pull,
  /// start realtime, then push anything waiting.
  Future<void> onSignedIn() async {
    final u = uid();
    if (u == null) return;
    await store.switchUid(u);
    await pull(full: true);
    startRealtime();
    await store.load();
    unawaited(push());
  }

  void onSignedOut() => stopRealtime();

  void onResume() {
    unawaited(push());
    unawaited(pull());
  }

  // ---------- chip ----------
  String? get chipText {
    if (!online) {
      final n = pendingCount;
      return 'Offline${n > 0 ? ': $n change${n > 1 ? 's' : ''} waiting' : ''}';
    }
    if (heldCount > 0) {
      return '$heldCount change${heldCount > 1 ? 's' : ''} could not sync';
    }
    if (pendingCount > 0 &&
        _oldestPending > 0 &&
        now() - _oldestPending > 5000) {
      return 'Syncing $pendingCount change${pendingCount > 1 ? 's' : ''}';
    }
    return null;
  }

  Future<void> refreshStats() async {
    final u = uid();
    final rows = (await store.outboxRows()).where((r) => r.uid == u).toList();
    final p = rows.where((r) => r.status == 'pending').toList();
    pendingCount = p.length;
    heldCount = rows.where((r) => r.status == 'held').length;
    _oldestPending = p.isEmpty ? 0 : p.map((r) => r.createdAt).reduce(min);
    if (rows.isNotEmpty) _hadRows = true;
    if (rows.isEmpty && _hadRows) {
      _hadRows = false;
      onToast?.call('All changes synced');
    }
    notifyListeners();
  }

  /// User tapped Retry in the sync sheet.
  Future<void> retryHeld() async {
    final u = uid();
    if (u == null) return;
    await store.locked(() async {
      await store.db.update(
          'outbox', {'status': 'pending', 'tries': 0, 'next_at': 0},
          where: "uid=? AND status='held'", whereArgs: [u]);
    });
    await push();
  }

  // ---------- push ----------
  Future<void> push() {
    if (_run != null) {
      _again = true;
      return _run!;
    }
    _run = _loop().whenComplete(() {
      _run = null;
    });
    return _run!;
  }

  Future<OutboxRow?> _pick(String u) => store.locked(() async {
        final r = await store.db.query('outbox',
            where: "status='pending' AND uid=? AND next_at<=?",
            whereArgs: [u, now()],
            orderBy: 'seq',
            limit: 1);
        if (r.isEmpty) return null;
        final row = OutboxRow.fromMap(r.first);
        store.inFlightSeq = row.seq;
        return row;
      });

  Future<void> _finish(int seq, Map<String, Object?>? upd) =>
      store.locked(() async {
        if (upd == null) {
          await store.db.delete('outbox', where: 'seq=?', whereArgs: [seq]);
        } else {
          await store.db
              .update('outbox', upd, where: 'seq=?', whereArgs: [seq]);
        }
        store.inFlightSeq = null;
      });

  Future<void> _loop() async {
    while (true) {
      _again = false;
      await _drain();
      await refreshStats();
      if (!_again) break;
    }
  }

  Future<void> _drain() async {
    if (!online) return;
    while (true) {
      final u = uid();
      if (u == null) return;
      final row = await _pick(u);
      if (row == null) return;
      var refreshed = false;
      while (true) {
        try {
          await _send(row);
          await _finish(row.seq, null);
          break;
        } on RemoteError catch (e) {
          if (e.authExpired && !refreshed) {
            refreshed = true;
            try {
              await remote.refreshSession();
              continue;
            } on RemoteError catch (e2) {
              if (!e2.transient) authLost = true;
            } catch (_) {}
          }
          if (e.transient || e.authExpired) {
            final tries = row.tries + 1;
            await _finish(row.seq, {
              'tries': tries,
              'next_at': now() + min(300, pow(2, tries).toInt()) * 1000,
              'last_error': e.message,
            });
            await refreshStats();
            return; // stop until the next trigger
          }
          await _finish(row.seq, {'status': 'held', 'last_error': e.message});
          break; // continue with the next row
        } catch (e) {
          // unknown failure: never drop, try again later
          final tries = row.tries + 1;
          await _finish(row.seq, {
            'tries': tries,
            'next_at': now() + min(300, pow(2, tries).toInt()) * 1000,
            'last_error': e.toString(),
          });
          await refreshStats();
          return;
        }
      }
      await refreshStats();
    }
  }

  Future<void> _send(OutboxRow row) async {
    switch (row.op) {
      case 'set':
        return remote.upsert(
            row.col, row.id, (row.bodyJson as Map).cast<String, dynamic>());
      case 'del':
        return remote.delete(row.col, row.id);
      case 'apply':
        final ops = row.bodyJson as List;
        try {
          return await remote.apply(row.col, row.id, ops);
        } on RemoteError catch (e) {
          if (!_applyMissing(e)) rethrow;
          return _slowMerge(row.col, row.id, ops);
        }
    }
  }

  bool _applyMissing(RemoteError e) {
    if (e.code == 'PGRST202' || e.code == '42883') return true;
    final m = e.message;
    return RegExp('doc_apply').hasMatch(m) &&
        RegExp('not find|does not exist|schema cache', caseSensitive: false)
            .hasMatch(m);
  }

  /// Port of syncsafe.js slowMerge (lines 42-47).
  Future<void> _slowMerge(String col, String id, List ops) async {
    final s = await remote.getOne(col, id);
    if (s == null) return remote.upsert(col, id, applyOps({}, ops));
    final doc = applyOps(s, ops);
    final patch = <String, dynamic>{};
    for (final k in <String>{...s.keys, ...doc.keys}) {
      if (!eq(s[k], doc[k])) patch[k] = doc.containsKey(k) ? doc[k] : null;
    }
    if (patch.isEmpty) return;
    return remote.update(col, id, patch);
  }

  // ---------- pull ----------
  Future<void> pull({bool full = false}) {
    if (_pullRun != null) return _pullRun!;
    _pullRun = _pull(full).whenComplete(() => _pullRun = null);
    return _pullRun!;
  }

  Future<void> _pull(bool forceFull) async {
    if (!online || uid() == null) return;
    try {
      final last = int.tryParse(await store.getMeta('last_full') ?? '') ?? 0;
      final cursor = await store.getMeta('cursor');
      final full = forceFull ||
          cursor == null ||
          now() - last > 24 * 3600 * 1000;
      String? since;
      if (!full) {
        since = DateTime.parse(cursor).subtract(const Duration(minutes: 5))
            .toUtc()
            .toIso8601String();
      }
      final seen = <String, Set<String>>{};
      var maxT = cursor;
      var from = 0;
      while (true) {
        final rows = await remote.pull(syncCols, since, from);
        for (final r in rows) {
          (seen[r.col] ??= {}).add(r.id);
          maxT = await _take(r, maxT);
        }
        if (rows.length < 1000) break;
        from += 1000;
      }
      for (final r in await remote.pullSettings()) {
        maxT = await _take(r, maxT);
      }
      if (full) {
        for (final c in syncCols) {
          final s = seen[c] ?? {};
          for (final id in store.all(c).keys.toList()) {
            if (!s.contains(id)) await store.dropLocal(c, id);
          }
        }
        await store.setMeta('last_full', now().toString());
      }
      if (maxT != null) await store.setMeta('cursor', maxT);
    } on RemoteError catch (e) {
      if (!e.transient && e.authExpired) authLost = true;
      notifyListeners();
    }
  }

  Future<String?> _take(PullRow r, String? maxT) async {
    await store.putRemote(r.col, r.id, r.data, r.updatedAt);
    final t = r.updatedAt;
    if (t != null && (maxT == null || _after(t, maxT))) return t;
    return maxT;
  }

  bool _after(String a, String b) {
    try {
      return DateTime.parse(a).isAfter(DateTime.parse(b));
    } catch (_) {
      return a.compareTo(b) > 0;
    }
  }

  // ---------- realtime ----------
  void startRealtime() {
    _live ??= remote.live().listen((e) async {
      final inScope = syncCols.contains(e.col) ||
          (e.col == 'settings' && (e.id == 'finance' || e.id == 'prefs'));
      if (!inScope) return;
      if (e.type == 'delete') {
        await store.dropLocal(e.col, e.id);
      } else if (e.data != null) {
        await store.putRemote(e.col, e.id, e.data!, e.updatedAt);
      }
    }, onError: (_) {});
  }

  void stopRealtime() {
    _live?.cancel();
    _live = null;
  }
}
