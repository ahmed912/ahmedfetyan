import 'dart:convert';
import 'package:flutter/services.dart';
import 'dates.dart';

/// Program exported from the web build (assets/gym.json).
class GymProgram {
  final List<Map<String, dynamic>> gym;
  final Map<String, dynamic> musc;
  final List<List<String>> rules;
  GymProgram(this.gym, this.musc, this.rules);

  factory GymProgram.fromJson(String s) {
    final j = jsonDecode(s) as Map;
    final gy = [
      for (final g in j['GYM'] as List) (g as Map).cast<String, dynamic>()
    ];
    for (var n = 0; n < cycleLen; n++) {
      if (7 + n < gy.length) gy[7 + n]['t'] = 'اليوم ${n + 1}';
    }
    if (gy.length > 13) {
      gy[12]['t'] = 'اليوم 1';
      gy[13]['t'] = 'اليوم 3';
    }
    return GymProgram(
      gy,
      (j['MUSC'] as Map).cast<String, dynamic>(),
      [
        for (final r in j['GYM_RULES'] as List)
          [for (final x in r as List) x.toString()]
      ],
    );
  }

  List? sl(int idx) => gym[idx]['sl'] as List?;
  int slots(int idx) => sl(idx)?.length ?? 0;
  String f(int idx) => gym[idx]['f'] as String;
  String t(int idx) => gym[idx]['t'] as String;
}

typedef Docs = Map<String, Map<String, dynamic>>;

const gymIdx = [7, 8, 9, 10, 11];

/// Days in the cycle: D1, D2, rest, D3, D4, D5, rest.
const cycleLen = 5;
const weekdayNames = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد'
];

/// 4-day weeks (travel): upper days absorb shoulders and arms.
const gymIdx4 = [12, 8, 13, 10];

bool fourDays(Docs gym) => _int(prefsOf(gym)['days'], 5) == 4;
List<int> idxFor(Docs gym) => fourDays(gym) ? gymIdx4 : gymIdx;
int lenFor(Docs gym) => idxFor(gym).length;

/// Turn 4-day mode on or off. Logged sessions are kept as they are.
Future<void> setFourDays(Docs gym, bool on, WriteFn write) =>
    write('gym', 'prefs', {...prefsOf(gym), 'days': on ? 4 : 5});

/// Position of a logged day in the 5-day cycle. The 4-day upper days
/// count as Day 1 and Day 3 so history works in both modes.
int posOf(int idx) => switch (idx) { 12 => 0, 13 => 2, _ => gymIdx.indexOf(idx) };

/// Position in the active mode (-1 when that day is not in it).
int posIn(Docs gym, int idx) {
  final q = posOf(idx);
  return q < lenFor(gym) ? q : -1;
}

int _int(dynamic v, [int d = 0]) => v is num ? v.toInt() : d;

Map<String, dynamic>? tickDoc(Docs gym, String d) {
  final x = gym['x_$d'];
  if (x == null || x['deleted'] != null) return null;
  return x;
}

int nTicks(Map<String, dynamic>? x) =>
    x == null ? 0 : ((x['ex'] as Map?)?.length ?? 0);

class GymSession {
  final String id;
  final int day;
  final String title;
  final int start;
  final String date;
  final List<Map<String, dynamic>> items;
  final int sets;
  final int planned;
  final bool ticks;
  GymSession(this.id, this.day, this.title, this.start, this.date, this.items,
      this.sets, this.planned, this.ticks);
}

List<GymSession> sessions(Docs gym, GymProgram p) {
  final out = <GymSession>[];
  final legacyDates = <String>{};
  for (final e in gym.entries) {
    if (!e.key.startsWith('s_')) continue;
    final d = e.value;
    if (d['start'] == null) continue;
    final start = _int(d['start']);
    final date = d['date'] as String? ??
        iso(DateTime.fromMillisecondsSinceEpoch(start));
    legacyDates.add(date);
    final day = _int(d['day'], -1);
    final sets = d['sets'] is List ? (d['sets'] as List).length : _int(d['sets']);
    final planned = d['planned'] != null
        ? _int(d['planned'])
        : (day >= 0 && day < p.gym.length ? p.slots(day) : 0);
    out.add(GymSession(
        e.key,
        day,
        d['title'] as String? ?? '',
        start,
        date,
        [
          for (final i in (d['items'] as List? ?? []))
            (i as Map).cast<String, dynamic>()
        ],
        sets,
        planned,
        false));
  }
  for (final e in gym.entries) {
    if (!e.key.startsWith('x_')) continue;
    final x = e.value;
    if (x['deleted'] != null) continue;
    final n = nTicks(x);
    if (n == 0) continue;
    final date = (x['date'] as String?) ?? e.key.substring(2);
    if (legacyDates.contains(date)) continue;
    final day = _int(x['day'], -1);
    if (day < 0 || day >= p.gym.length || p.sl(day) == null) continue;
    final dd = parseIso(date);
    final start = x['at'] != null
        ? _int(x['at'])
        : DateTime(dd.year, dd.month, dd.day, 18).millisecondsSinceEpoch;
    final ex = (x['ex'] as Map).cast<String, dynamic>();
    final items = <Map<String, dynamic>>[];
    for (final k in ex.keys) {
      final v = (ex[k] as Map).cast<String, dynamic>();
      items.add({
        'slot': int.tryParse(k) ?? 0,
        'ar': v['ar'],
        'en': v['en'],
        'alt': v['alt'],
      });
    }
    out.add(GymSession(e.key, day, x['title'] as String? ?? p.f(day), start,
        date, items, n, p.slots(day), true));
  }
  out.sort((a, b) => b.start.compareTo(a.start));
  return out;
}

class CycleState {
  final List<GymSession?> recs;
  final List<bool> done;
  final int last;
  CycleState(this.recs, this.done, this.last);
}

int cycleFrom(Docs gym) {
  final c = gym['cycle'];
  return c == null ? 0 : _int(c['from']);
}

/// Day 1..5 cycle state as of [d]. Same walk as the web (module66.js).
CycleState cycleState(Docs gym, GymProgram p, String d) {
  final from = cycleFrom(gym);
  final ss = sessions(gym, p)
      .where((s) =>
          s.date.compareTo(d) <= 0 && s.start >= from && posIn(gym, s.day) >= 0)
      .toList()
      .reversed; // oldest first
  final n = lenFor(gym);
  var recs = List<GymSession?>.filled(n, null);
  var done = List<bool>.filled(n, false);
  var last = -1;
  for (final s in ss) {
    final pos = posOf(s.day);
    if (done.every((x) => x)) {
      recs = List<GymSession?>.filled(n, null);
      done = List<bool>.filled(n, false);
    }
    recs[pos] = s;
    done[pos] = !s.ticks || s.sets >= s.planned;
    last = pos;
  }
  return CycleState(recs, done, last);
}

/// Session for [pos] in the current cycle.
GymSession? weekRec(Docs gym, GymProgram p, String d, int pos) {
  if (pos < lenFor(gym)) return cycleState(gym, p, d).recs[pos];
  final ws = weekStart(d);
  final we = addDays(ws, 6);
  for (final s in sessions(gym, p).reversed) {
    if (s.date.compareTo(ws) >= 0 &&
        s.date.compareTo(we) <= 0 &&
        posOf(s.day) == pos) {
      return s;
    }
  }
  return null;
}

String stateOf(GymSession? rec) {
  if (rec == null) return 'none';
  if (!rec.ticks) return 'done';
  return rec.sets >= rec.planned ? 'done' : 'part';
}

List<String> week(Docs gym, GymProgram p, String d) =>
    [for (var i = 0; i < lenFor(gym); i++) stateOf(weekRec(gym, p, d, i))];

int nextPos(Docs gym, GymProgram p, String d) {
  final x = tickDoc(gym, d);
  if (nTicks(x) > 0 && posIn(gym, _int(x!['day'], -1)) >= 0) {
    return posIn(gym, _int(x['day']));
  }
  final c = cycleState(gym, p, d);
  if (c.last < 0 || c.done.every((e) => e)) return 0;
  final n = lenFor(gym);
  for (var k = 1; k <= n; k++) {
    final q = (c.last + k) % n;
    if (!c.done[q]) return q;
  }
  return 0;
}

/// Reset the cycle so Day 1 is next. Returns the previous doc for undo.
Future<Map<String, dynamic>?> resetCycle(Docs gym, int ms, WriteFn write) async {
  final old = gym['cycle'];
  await write('gym', 'cycle', {'from': ms});
  return old;
}

Future<void> undoReset(Map<String, dynamic>? old, WriteFn write) =>
    write('gym', 'cycle', old ?? {'from': 0});

Map<String, dynamic> prefsOf(Docs gym) => gym['prefs'] ?? {};

int altIdx(Docs gym, int idx, int slot) {
  final a = prefsOf(gym)['alts'];
  if (a is Map) {
    final v = a['$idx-$slot'];
    if (v is num) return v.toInt();
  }
  return 0;
}

Map<String, dynamic> exOf(Docs gym, GymProgram p, int idx, int slot) {
  final ex = (p.sl(idx)![slot] as Map)['ex'] as List;
  final j = altIdx(gym, idx, slot).clamp(0, ex.length - 1);
  return (ex[j] as Map).cast<String, dynamic>();
}

typedef WriteFn = Future<void> Function(
    String col, String id, Map<String, dynamic> doc);
typedef PatchLogFn = Future<void> Function(String date, bool gym);

/// Ticks (or unticks) a slot today. Returns the new doc, or null when locked.
Future<Map<String, dynamic>?> tick(
  Docs gym,
  GymProgram p,
  int pos,
  int slot,
  DateTime now, {
  required WriteFn write,
  required PatchLogFn patchLog,
  void Function(String)? say,
  bool haptic = true,
}) async {
  final idx = idxFor(gym)[pos];
  final today = iso(now);
  final cur = tickDoc(gym, today);
  final before = nTicks(cur);
  if (before > 0 && _int(cur!['day'], -1) != idx) {
    final cd = _int(cur['day'], -1);
    say?.call('النهارده متسجل ${cd >= 0 && cd < p.gym.length ? p.f(cd) : ''}');
    return null;
  }
  final ex = <String, dynamic>{
    for (final e in ((cur?['ex'] as Map?) ?? {}).entries)
      e.key as String: e.value
  };
  final k = '$slot';
  if (ex.containsKey(k)) {
    ex.remove(k);
  } else {
    final e = exOf(gym, p, idx, slot);
    ex[k] = {
      'at': now.millisecondsSinceEpoch,
      'ar': e['ar'],
      'en': e['en'],
      'alt': altIdx(gym, idx, slot),
    };
  }
  final ms = now.millisecondsSinceEpoch;
  final doc = <String, dynamic>{
    ...?cur,
    'v': 1,
    'date': today,
    'day': idx,
    'title': p.f(idx),
    'ex': ex,
    'at': cur?['at'] ?? ms,
    'upd': ms,
  };
  final after = ex.length;
  final w = write('gym', 'x_$today', doc);
  if (haptic) HapticFeedback.lightImpact();
  Future<void>? pl;
  if (before == 0 && after == 1) {
    pl = patchLog(today, true);
  } else if (before == 1 && after == 0) {
    final legacyToday = sessions(gym, p).any((s) => !s.ticks && s.date == today);
    if (!legacyToday) pl = patchLog(today, false);
  }
  await w;
  if (pl != null) await pl;
  return doc;
}

Future<void> chooseAlt(Docs gym, int idx, int slot, int j, WriteFn write) {
  final pr = prefsOf(gym);
  final alts = <String, dynamic>{
    ...((pr['alts'] as Map?)?.cast<String, dynamic>() ?? {}),
    '$idx-$slot': j
  };
  return write('gym', 'prefs', {...pr, 'alts': alts});
}

Map<String, dynamic> goalOf(Docs gym) => gym['goal'] ?? {};

String foodLine(Docs gym) {
  final g = goalOf(gym);
  final pt = g['proteinT'] is num && (g['proteinT'] as num) > 0
      ? (g['proteinT'] as num).toInt()
      : 160;
  final k = g['kcalT'] is num && (g['kcalT'] as num) > 0
      ? '${(g['kcalT'] as num).toInt()} سعرة'
      : '2200 لـ 2250 سعرة';
  return 'اليوم: بروتين $pt جرام · $k';
}

Future<void> saveGoal(Docs gym, int? protein, int? kcal, WriteFn write) =>
    write('gym', 'goal',
        {...goalOf(gym), 'proteinT': protein, 'kcalT': kcal});

/// Body weights sorted by date ascending: [date, kg].
List<MapEntry<String, double>> weights(Docs gym) {
  final out = <MapEntry<String, double>>[];
  for (final e in gym.entries) {
    if (!e.key.startsWith('w_')) continue;
    final kg = e.value['kg'];
    if (kg is num && kg > 0) out.add(MapEntry(e.key.substring(2), kg.toDouble()));
  }
  out.sort((a, b) => a.key.compareTo(b.key));
  return out;
}

double defaultKg(Docs gym, String today) {
  final w = weights(gym);
  for (final e in w) {
    if (e.key == today) return e.value;
  }
  return w.isEmpty ? 70 : w.last.value;
}

double? todayKg(Docs gym, String today) {
  for (final e in weights(gym)) {
    if (e.key == today) return e.value;
  }
  return null;
}

double roundKg(double v) => (v.clamp(20, 1000) * 10).round() / 10;

String kgTxt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

Future<void> saveWeight(String date, double kg, int ms, WriteFn write) =>
    write('gym', 'w_$date', {'kg': roundKg(kg), 'at': ms});

Future<GymProgram> loadProgram() async =>
    GymProgram.fromJson(await rootBundle.loadString('assets/gym.json'));

String gymImgUrl(String en) =>
    'https://www.google.com/search?tbm=isch&q=${Uri.encodeComponent('$en exercise')}';
String gymVidUrl(String en) =>
    'https://www.youtube.com/results?search_query=${Uri.encodeComponent('$en exercise proper form')}';


/// One line per gym visit, newest first (one per date).
class GymVisitLine {
  final String date;
  final String title;
  final int sets;
  final int planned;
  GymVisitLine(this.date, this.title, this.sets, this.planned);
}

List<GymVisitLine> gymLog(Docs gym, GymProgram p) {
  final seen = <String>{};
  final out = <GymVisitLine>[];
  for (final s in sessions(gym, p)) {
    if (s.sets <= 0 && s.ticks) continue;
    if (!seen.add(s.date)) continue;
    out.add(GymVisitLine(s.date, s.title, s.sets, s.planned));
  }
  out.sort((a, b) => b.date.compareTo(a.date));
  return out;
}

/// Visits in the week of [d] (Saturday to Friday).
int visitsThisWeek(List<GymVisitLine> log, String d) {
  final ws = weekStart(d);
  final we = addDays(ws, 6);
  return log.where((v) => v.date.compareTo(ws) >= 0 && v.date.compareTo(we) <= 0).length;
}
