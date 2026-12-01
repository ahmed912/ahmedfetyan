import 'package:intl/intl.dart';
import 'dates.dart';
export 'dates.dart' show addDays, addMonths;

/// Port of the web Money functions (A/module.js 535-835). Pure Dart.
/// Docs are plain maps. `now` is passed in so tests need no real clock.

const curs = ['EGP', 'USD', 'EUR', 'USDT'];
const repOpts = [
  ['0', 'One time'],
  ['1', 'Monthly'],
  ['3', 'Every 3 months'],
  ['6', 'Every 6 months'],
  ['12', 'Yearly'],
  ['d', 'Every X days'],
];

/// JS Number(x) for the shapes we see: num, numeric string, null.
double num0(dynamic x) {
  if (x == null) return 0;
  if (x is num) return x.toDouble();
  final v = double.tryParse(x.toString().trim());
  return v == null || v.isNaN ? 0 : v;
}

bool truthy(dynamic x) => x != null && x != false && x != '' && x != 0;

String repLabel(Map f) {
  final rd = num0(f['repDays']).toInt();
  if (rd > 0) return 'Every $rd days';
  final k = num0(f['rep']).toInt().toString();
  for (final r in repOpts) {
    if (r[0] == k) return r[1];
  }
  return repOpts[0][1];
}

String finShift(String? d, int rep, int rd, int sign) {
  if (d == null || d.isEmpty) return '';
  if (rd > 0) return addDays(d, sign * rd);
  if (rep > 0) return addMonths(d, sign * rep);
  return '';
}

/// Whole days from today (device date of [now]) to [isoD].
int daysTo(String isoD, DateTime now) {
  final a = parseIso(iso(now));
  final b = parseIso(isoD);
  return b.difference(a).inDays;
}

final _nf = NumberFormat('#,##0.##', 'en');

String money(num? n, String? c, {bool hide = false}) {
  final v = n == null ? 0.0 : n.toDouble();
  final s = hide ? '••••••' : _nf.format(v);
  c = (c == null || c.isEmpty) ? 'EGP' : c;
  return c == 'USD' ? '\$$s' : c == 'EUR' ? '€$s' : '$s $c';
}

class Amt {
  final double a;
  final double? b;
  const Amt(this.a, this.b);
}

Amt parseAmt(dynamic s) {
  final t = (s == null ? '' : s.toString()).replaceAll(',', '').trim();
  final m = RegExp(r'^(-?[\d.]+)\s*(?:-|to|–|الى|إلى)\s*([\d.]+)$',
          caseSensitive: false)
      .firstMatch(t);
  if (m != null) {
    final a = double.tryParse(m.group(1)!) ?? 0;
    final b = double.tryParse(m.group(2)!) ?? 0;
    return Amt(a < b ? a : b, a < b ? b : a);
  }
  if (t.isEmpty) return const Amt(0, null);
  final n = double.tryParse(t);
  return Amt(n == null || n.isNaN ? 0 : n, null);
}

String shortD(String? d) {
  if (d == null || d.isEmpty) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final p = parseIso(d);
  return '${p.day} ${m[p.month - 1]}';
}

String monthKey(String? d) => (d ?? '').length >= 7 ? d!.substring(0, 7) : (d ?? '');
bool isRec(Map f) => num0(f['rep']) > 0 || num0(f['repDays']) > 0;
String finKind(Map f) => isRec(f) ? 'Recurring' : 'One time';

class Part {
  final String date;
  final double a;
  const Part(this.date, this.a);
}

List<Part> logParts(Map l) {
  final its = (l['items'] as List?) ?? const [];
  if (its.isNotEmpty && its.any((x) => truthy((x as Map)['d']))) {
    return its
        .map((x) => Part((x as Map)['d']?.toString() ?? (l['date'] ?? '').toString(),
            num0(x['a'])))
        .toList();
  }
  return [Part((l['date'] ?? '').toString(), num0(l['amount']))];
}

/// A document write produced by a pure function.
class MoneyWrite {
  final String col;
  final String id;
  final Map<String, dynamic> doc;
  const MoneyWrite(this.col, this.id, this.doc);
}

class FinStats {
  final String base;
  final double budget, inn, out, left;
  final int skipped;
  const FinStats(this.base, this.budget, this.inn, this.out, this.left, this.skipped);
}

class ChartMonth {
  final String m;
  final double i, o;
  final int n;
  const ChartMonth(this.m, this.i, this.o, this.n);
}

class AccTotal {
  final double t;
  final int miss, n;
  const AccTotal(this.t, this.miss, this.n);
}

/// The inputs of section 7: FIN, FLOG, BUY, ACC, settings/finance, fx, now.
class MoneyData {
  final Map<String, Map<String, dynamic>> fin, flog, buy, acc;
  final Map<String, dynamic> cfg;
  final Map<String, dynamic>? fx;
  final DateTime now;
  final bool hide;
  const MoneyData({
    this.fin = const {},
    this.flog = const {},
    this.buy = const {},
    this.acc = const {},
    this.cfg = const {},
    this.fx,
    required this.now,
    this.hide = false,
  });

  String get today => iso(now);
  String get base => (cfg['cur'] ?? 'EGP').toString();
  String fmt(num? n, String? c) => money(n, c, hide: hide);

  double fxRate() {
    final r = fx?['r'];
    if (r is num && r > 0) return r.toDouble();
    return num0(cfg['rate']);
  }

  double perUSD(String? c) {
    c = (c == null || c.isEmpty) ? 'EGP' : c;
    if (c == 'USD') return 1;
    final rates = fx?['rates'];
    if (rates is Map && truthy(rates[c])) return num0(rates[c]);
    if (c == 'USDT') return 1;
    if (c == 'EGP') return num0(cfg['rate']);
    return 0;
  }

  double? conv(num? a, String? from, String? to) {
    final v = a == null ? 0.0 : a.toDouble();
    from = (from == null || from.isEmpty) ? 'EGP' : from;
    to = (to == null || to.isEmpty) ? 'EGP' : to;
    if (from == to) return v;
    final f = perUSD(from), t = perUSD(to);
    if (f == 0 || t == 0) return null;
    return v / f * t;
  }

  double? toBase(num? a, String? c) => conv(a, c, base);

  List<String> finTypes() {
    final s = <String>{
      ...fin.values.map((x) => (x['type'] ?? '').toString()),
      ...flog.values.map((x) => (x['type'] ?? '').toString()),
    }..remove('');
    return s.toList()..sort();
  }

  double accBal(String id) {
    final a = acc[id];
    if (a == null) return 0;
    final asOf = num0(a['asOf']).toInt();
    var b = num0(a['bal']);
    final asD = iso(DateTime.fromMillisecondsSinceEpoch(asOf));
    for (final l in flog.values) {
      if (l['acct'] != id || truthy(l['excl'])) continue;
      final its = (l['items'] as List?) ?? const [];
      final dated = its.any((x) => truthy((x as Map)['d']));
      final at = num0(l['at']).toInt();
      if (!dated && at <= asOf) continue;
      for (final p in logParts(l)) {
        if (p.date.compareTo(today) > 0) continue;
        if (dated &&
            (p.date.compareTo(asD) < 0 ||
                (p.date == asD && at <= asOf))) {
          continue;
        }
        final v = conv(p.a, l['cur']?.toString(), a['cur']?.toString());
        if (v == null) continue;
        b += l['dir'] == 'in' ? v : -v;
      }
    }
    return b;
  }

  AccTotal accTotal(String base) {
    var t = 0.0;
    var miss = 0;
    for (final id in acc.keys) {
      final v = conv(accBal(id), acc[id]!['cur']?.toString(), base);
      if (v == null) {
        miss++;
      } else {
        t += v;
      }
    }
    return AccTotal(t, miss, acc.length);
  }

  /// Items due, not done, direction out, sorted by days ascending.
  List<Map<String, dynamic>> dueList() {
    final out = <Map<String, dynamic>>[];
    fin.forEach((id, f) {
      if (truthy(f['done']) || !truthy(f['next'])) return;
      if ((f['dir'] ?? 'out') != 'out') return;
      out.add({...f, 'id': id, 'd': daysTo(f['next'].toString(), now)});
    });
    out.sort((a, b) => (a['d'] as int).compareTo(b['d'] as int));
    return out;
  }

  /// Writes for paying item [id] now. Empty when the item is missing.
  List<MoneyWrite> payItem(String id, {int? ms}) {
    final f = fin[id];
    if (f == null) return const [];
    final t = ms ?? now.millisecondsSinceEpoch;
    final td = today;
    final lid = 'l${b36(t)}';
    final log = <String, dynamic>{
      'date': td,
      'name': f['name'],
      'type': f['type'] ?? '',
      'amount': num0(f['amount']),
      'cur': truthy(f['cur']) ? f['cur'] : 'EGP',
      'dir': truthy(f['dir']) ? f['dir'] : 'out',
      'item': id,
      'acct': f['acct'] ?? '',
      'excl': truthy(f['excl']),
      'at': t,
    };
    final rep = num0(f['rep']).toInt(), rd = num0(f['repDays']).toInt();
    final nx = (f['next'] ?? '').toString();
    final bs = nx.isNotEmpty ? nx : td;
    final nf = <String, dynamic>{...f};
    if (rep > 0 || rd > 0) {
      nf['next'] = rd > 0 ? addDays(bs, rd) : addMonths(bs, rep);
      nf['lastPaid'] = td;
    } else {
      nf['lastPaid'] = td;
      nf['done'] = true;
    }
    return [MoneyWrite('finlog', lid, log), MoneyWrite('fin', id, nf)];
  }

  /// Keeps History in step with Last paid for the one item [id] (value [o]).
  List<MoneyWrite> finSyncLog(String id, Map<String, dynamic>? o,
      {int? ms, String Function()? rnd3}) {
    if (o == null || !truthy(o['lastPaid']) || (o['dir'] ?? 'out') != 'out') {
      return const [];
    }
    final lp = o['lastPaid'].toString();
    final logs = flog.entries.where((e) => e.value['item'] == id).toList()
      ..sort((a, b) => (b.value['date'] ?? '')
          .toString()
          .compareTo((a.value['date'] ?? '').toString()));
    if (logs.any((e) => e.value['date'] == lp)) return const [];
    if (logs.isNotEmpty &&
        (logs.first.value['date'] ?? '').toString().compareTo(lp) > 0) {
      return [
        MoneyWrite(
            'finlog', logs.first.key, {...logs.first.value, 'date': lp})
      ];
    }
    final t = ms ?? now.millisecondsSinceEpoch;
    return [
      MoneyWrite('finlog', 'l${b36(t)}${(rnd3 ?? () => rnd(3))()}', {
        'date': lp,
        'name': o['name'],
        'type': o['type'] ?? '',
        'amount': num0(o['amount']),
        'cur': truthy(o['cur']) ? o['cur'] : 'EGP',
        'dir': 'out',
        'item': id,
        'excl': truthy(o['excl']),
        'at': t,
        'auto': true,
      })
    ];
  }

  FinStats finStats() {
    final since = (cfg['since'] ?? '0000').toString();
    var inn = 0.0, out = 0.0;
    var skipped = 0;
    for (final l in flog.values) {
      if (truthy(l['excl'])) continue;
      for (final p in logParts(l)) {
        if (p.date.compareTo(since) < 0 || p.date.compareTo(today) > 0) continue;
        final v = toBase(p.a, l['cur']?.toString());
        if (v == null) {
          skipped++;
          continue;
        }
        if (l['dir'] == 'in') {
          inn += v;
        } else {
          out += v;
        }
      }
    }
    final b = num0(cfg['budget']);
    return FinStats(base, b, inn, out, b + inn - out, skipped);
  }

  /// Month loop of finChart: last 6 months, oldest first.
  List<ChartMonth> chartData() {
    final res = <ChartMonth>[];
    for (var k = 5; k >= 0; k--) {
      final d = DateTime.utc(now.year, now.month - k, 1);
      final m = iso(d).substring(0, 7);
      var i = 0.0, o = 0.0;
      var n = 0;
      for (final l in flog.values) {
        var hit = false;
        for (final p in logParts(l)) {
          if (monthKey(p.date) != m) continue;
          final v = toBase(p.a, l['cur']?.toString());
          if (v == null) continue;
          hit = true;
          if (l['dir'] == 'in') {
            i += v;
          } else {
            o += v;
          }
        }
        if (hit) n++;
      }
      res.add(ChartMonth(m, i, o, n));
    }
    return res;
  }
}

/// Free function forms used by the spec tests.
double? conv(num? a, String? from, String? to,
        {Map<String, dynamic>? fx, num cfgRate = 0}) =>
    MoneyData(now: DateTime(2000), fx: fx, cfg: {'rate': cfgRate}).conv(a, from, to);

/// Accepts a fetched fx payload only when 1 < EGP < 1000 (web rule).
Map<String, dynamic>? buildFx(Map? er, Map? cg, int nowMs) {
  final R = er?['rates'];
  if (R is! Map) return null;
  final egp = num0(R['EGP']);
  if (!(egp > 1 && egp < 1000)) return null;
  final t = num0((cg?['tether'] as Map?)?['usd']);
  final ok = t > 0.8 && t < 1.2;
  return {
    'r': egp,
    'rates': {
      'USD': 1,
      'EGP': egp,
      'EUR': num0(R['EUR']),
      'USDT': ok ? 1 / t : 1,
    },
    't': nowMs,
    'usdt': ok,
  };
}
