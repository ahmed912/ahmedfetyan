import 'dart:math';

String _p(int n, [int w = 2]) => n.toString().padLeft(w, '0');

/// Local date as YYYY-MM-DD (same as web iso(new Date())).
String iso(DateTime d) => '${_p(d.year, 4)}-${_p(d.month)}-${_p(d.day)}';

/// Parses YYYY-MM-DD to a UTC midnight date (no DST surprises).
DateTime parseIso(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

String _isoU(DateTime d) => iso(d);

String addDays(String s, int n) =>
    _isoU(parseIso(s).add(Duration(days: n)));

/// Adds months and clamps the day to the end of the target month.
String addMonths(String s, int n) {
  final d = parseIso(s);
  final total = d.year * 12 + (d.month - 1) + n;
  final y = total ~/ 12;
  final m = total % 12 + 1;
  final last = DateTime.utc(y, m + 1, 0).day;
  return _isoU(DateTime.utc(y, m, min(d.day, last)));
}

/// Week starts Saturday. Same day if Saturday.
String weekStart(String s) {
  final d = parseIso(s);
  final back = (d.weekday - DateTime.saturday + 7) % 7;
  return addDays(s, -back);
}

/// First Friday strictly after d.
String nextFriday(String s) {
  final d = parseIso(s);
  var add = (DateTime.friday - d.weekday + 7) % 7;
  if (add == 0) add = 7;
  return addDays(s, add);
}

String b36(int n) => n.toRadixString(36);

const _chars = '0123456789abcdefghijklmnopqrstuvwxyz';
final _rng = Random.secure();

String rnd(int k) =>
    List.generate(k, (_) => _chars[_rng.nextInt(_chars.length)]).join();
