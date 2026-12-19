const maxApps = 6;

/// Same rule as Store.remaining in Kotlin: clock-forward is defeated by the
/// elapsed-time reading, clock-back by the last saved remaining.
int remainingMs({
  required int endEpoch,
  required int nowEpoch,
  int? elapsedRemaining,
  int? lastSaved,
}) {
  final byClock = endEpoch - nowEpoch;
  var r = byClock;
  if (elapsedRemaining != null && elapsedRemaining > r) r = elapsedRemaining;
  if (lastSaved != null && lastSaved < r) r = lastSaved;
  return r < 0 ? 0 : r;
}

/// Toggles a package, never exceeding [maxApps]. Returns the new list.
List<String> toggleApp(List<String> sel, String pkg) {
  if (sel.contains(pkg)) return sel.where((p) => p != pkg).toList();
  if (sel.length >= maxApps) return sel;
  return [...sel, pkg];
}

String fmt(int ms) {
  final s = ms ~/ 1000;
  String t(int v) => v.toString().padLeft(2, '0');
  return '${t(s ~/ 3600)}:${t(s % 3600 ~/ 60)}:${t(s % 60)}';
}
