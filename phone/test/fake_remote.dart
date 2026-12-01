import 'dart:async';
import 'package:phone/data/ops.dart';
import 'package:phone/data/remote.dart';

/// In-memory server for tests. data[col][id] = doc, stamps[col][id] = updated_at.
class FakeRemote implements Remote {
  final Map<String, Map<String, Map<String, dynamic>>> data = {};
  final Map<String, Map<String, String>> stamps = {};
  bool offline = false;
  bool noApply = false;
  final List<String> _fail = [];
  final Map<String, int> calls = {};
  int _clock = 0;

  void failNext(String code) => _fail.add(code);

  void seed(String col, String id, Map<String, dynamic> d) {
    (data[col] ??= {})[id] = d;
    (stamps[col] ??= {})[id] = _stamp();
  }

  String _stamp() => DateTime.utc(2026, 12, 1, 0, 0, _clock++ % 60)
      .toIso8601String();

  void _enter(String name) {
    calls[name] = (calls[name] ?? 0) + 1;
    if (offline) {
      throw RemoteError('offline', transient: true, code: 'network');
    }
    if (_fail.isNotEmpty) {
      final c = _fail.removeAt(0);
      final t = c.startsWith('08') || c.startsWith('57') || c.startsWith('53');
      throw RemoteError('fail $c', transient: t, code: c);
    }
  }

  @override
  Future<void> upsert(String col, String id, Map<String, dynamic> d) async {
    _enter('upsert');
    seed(col, id, d);
  }

  @override
  Future<void> apply(String col, String id, List ops) async {
    _enter('apply');
    if (noApply) throw RemoteError('no doc_apply', code: 'PGRST202');
    seed(col, id, applyOps(data[col]?[id], ops));
  }

  @override
  Future<void> update(String col, String id, Map<String, dynamic> patch) async {
    _enter('update');
    final d = Map<String, dynamic>.from(data[col]?[id] ?? {});
    patch.forEach((k, v) {
      if (v == null) {
        d.remove(k);
      } else {
        d[k] = v;
      }
    });
    seed(col, id, d);
  }

  @override
  Future<Map<String, dynamic>?> getOne(String col, String id) async {
    _enter('getOne');
    return data[col]?[id];
  }

  @override
  Future<void> delete(String col, String id) async {
    _enter('delete');
    data[col]?.remove(id);
  }

  List<PullRow> _all(bool Function(String col, String id) f, String? since) {
    final out = <PullRow>[];
    data.forEach((c, m) => m.forEach((i, d) {
          final t = stamps[c]![i]!;
          if (f(c, i) && (since == null || t.compareTo(since) > 0)) {
            out.add(PullRow(c, i, d, t));
          }
        }));
    out.sort((a, b) => a.updatedAt!.compareTo(b.updatedAt!));
    return out;
  }

  @override
  Future<List<PullRow>> pull(List<String> cols, String? since, int from) async {
    _enter('pull');
    final r = _all((c, i) => cols.contains(c), since);
    return r.skip(from).take(1000).toList();
  }

  @override
  Future<List<PullRow>> pullSettings() async {
    _enter('pullSettings');
    return _all((c, i) => c == 'settings' && (i == 'finance' || i == 'prefs'), null);
  }

  @override
  Stream<LiveEvent> live() => const Stream.empty();

  @override
  Future<void> refreshSession() async {
    calls['refresh'] = (calls['refresh'] ?? 0) + 1;
  }
}
