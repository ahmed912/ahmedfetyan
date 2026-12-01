import 'dart:convert';

/// Port of app/syncsafe.js lines 10-29 (eq, keyFn, arrDiff, diffObj, applyOps).
/// An op is a Map a map with p (path), set, del or arr.

dynamic clone(dynamic x) => x == null ? null : jsonDecode(jsonEncode(x));

bool isO(dynamic x) => x is Map;

bool eq(dynamic a, dynamic b) {
  if (a == null && b == null) return true;
  if (identical(a, b)) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!eq(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    final ka = a.keys.where((k) => a[k] != null).toList();
    final kb = b.keys.where((k) => b[k] != null).toList();
    return ka.length == kb.length && ka.every((k) => eq(a[k], b[k]));
  }
  if (a is num && b is num) return a == b;
  return a == b;
}

typedef KeyFn = String Function(dynamic e);

KeyFn? keyFn(List arr) {
  if (arr.every((e) => isO(e) && e['id'] is String)) {
    return (e) => e['id'] as String;
  }
  if (arr.every((e) => isO(e) && e['id'] == null && e['date'] is String)) {
    return (e) => e['date'] as String;
  }
  if (arr.every((e) =>
      isO(e) && e['id'] == null && e['date'] == null && e['at'] is num)) {
    return (e) => _numStr(e['at']);
  }
  if (arr.every((e) => e is String || e is num)) {
    return (e) => e is String ? e : _numStr(e);
  }
  return null;
}

String _numStr(dynamic n) {
  if (n is double && n == n.truncateToDouble() && n.abs() < 1e15) {
    return n.toInt().toString();
  }
  return n.toString();
}

Map<String, dynamic>? arrDiff(List x, List y) {
  final all = [...x, ...y];
  if (all.isEmpty) return null;
  final f = keyFn(all);
  if (f == null) return null;
  final kx = x.map(f).toList(), ky = y.map(f).toList();
  if (kx.toSet().length != kx.length || ky.toSet().length != ky.length) {
    return null;
  }
  final mx = <String, dynamic>{};
  for (var i = 0; i < x.length; i++) {
    mx[kx[i]] = x[i];
  }
  final sy = ky.toSet();
  final add = [], chg = [], del = <String>[];
  for (var i = 0; i < y.length; i++) {
    if (!mx.containsKey(ky[i])) {
      add.add(y[i]);
    } else if (!eq(mx[ky[i]], y[i])) {
      chg.add(y[i]);
    }
  }
  for (final k in kx) {
    if (!sy.contains(k)) del.add(k);
  }
  if (add.isEmpty && chg.isEmpty && del.isEmpty) return null;
  return {'add': add, 'chg': chg, 'del': del, 'full': y};
}

void _diff(Map? a, Map? b, List<String> path, List<Map<String, dynamic>> ops) {
  a ??= {};
  b ??= {};
  final keys = <dynamic>{...a.keys, ...b.keys};
  for (final k in keys) {
    final x = a[k], y = b[k];
    if (eq(x, y)) continue;
    final p = [...path, k as String];
    if (y == null) {
      ops.add({'p': p, 'del': 1});
    } else if (y is List && (x == null || x is List)) {
      final o = arrDiff((x as List?) ?? [], y);
      ops.add(o != null ? {'p': p, 'arr': o} : {'p': p, 'set': y});
    } else if (isO(y) && (x == null || isO(x))) {
      _diff(x as Map?, y as Map, p, ops);
    } else {
      ops.add({'p': p, 'set': y});
    }
  }
}

List<Map<String, dynamic>> diffObj(Map? a, Map? b) {
  final ops = <Map<String, dynamic>>[];
  _diff(a, b, [], ops);
  return ops;
}

Map<String, dynamic> applyOps(Map? docIn, List ops) {
  final doc = (clone(docIn) as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
  for (final op in ops) {
    final p = (op['p'] as List).cast<String>();
    Map cur = doc;
    for (var i = 0; i < p.length - 1; i++) {
      if (!isO(cur[p[i]])) cur[p[i]] = <String, dynamic>{};
      cur = cur[p[i]] as Map;
    }
    final k = p.last;
    if (op['del'] != null && op['del'] != 0 && op['del'] != false) {
      cur.remove(k);
    } else if (op['arr'] != null) {
      var arr = cur[k] is List ? List.of(cur[k] as List) : <dynamic>[];
      final a = op['arr'] as Map;
      final add = (a['add'] as List?) ?? [], chg = (a['chg'] as List?) ?? [];
      final del = ((a['del'] as List?) ?? []).toSet();
      final f = keyFn([...arr, ...add, ...chg]);
      if (f == null) {
        arr = (clone(a['full']) as List?) ?? [];
      } else {
        arr = arr.where((e) => !del.contains(f(e))).toList();
        for (final e in chg) {
          final i = arr.indexWhere((z) => f(z) == f(e));
          if (i >= 0) {
            arr[i] = clone(e);
          } else {
            arr.add(clone(e));
          }
        }
        for (final e in add) {
          if (!arr.any((z) => f(z) == f(e))) arr.add(clone(e));
        }
      }
      cur[k] = arr;
    } else {
      cur[k] = clone(op['set']);
    }
  }
  return doc;
}
