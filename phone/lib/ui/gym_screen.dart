import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/store.dart';
import '../domain/dates.dart';
import '../domain/gym.dart';
import 'glass.dart';
import 'gym_sheets.dart';
import 'theme.dart';
import 'toast.dart';

/// Gym tab: Today only. Arabic, RTL.
class GymScreen extends StatefulWidget {
  final Store store;
  final GymProgram? program;
  final DateTime Function() clock;

  /// True while the Gym tab is the visible page (wakelock).
  final bool visible;
  const GymScreen(this.store,
      {super.key, this.program, this.clock = DateTime.now, this.visible = true});

  @override
  State<GymScreen> createState() => _GymScreenState();
}

class _GymScreenState extends State<GymScreen> {
  GymProgram? _p;
  int? _picked;
  bool _rules = false;
  bool _allLog = false;
  bool? _wake;

  @override
  void initState() {
    super.initState();
    _p = widget.program;
    if (_p == null) {
      loadProgram().then((v) {
        if (mounted) setState(() => _p = v);
      });
    }
    widget.store.addListener(_changed);
  }

  @override
  void dispose() {
    widget.store.removeListener(_changed);
    _setWake(false);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _setWake(bool on) async {
    if (_wake == on) return;
    _wake = on;
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {}
  }

  Docs get _gym => widget.store.all('gym');

  Future<void> _write(String col, String id, Map<String, dynamic> d) =>
      widget.store.write(col, id, d);

  Future<void> _reset() async {
    final old = await resetCycle(_gym, widget.clock().millisecondsSinceEpoch, _write);
    if (!mounted) return;
    setState(() => _picked = 0);
    undoBar(() {
      undoReset(old, _write);
      if (mounted) setState(() => _picked = null);
    }, text: 'ابدأ من اليوم 1');
  }

  bool _restDay(Docs gym, GymProgram p, String today) {
    final c = cycleState(gym, p, today);
    final second = fourDays(gym) ? 3 : 4;
    return (c.last == 1 || c.last == second) && c.done[c.last];
  }

  void _goto(int pos) => setState(() => _picked = pos.clamp(0, lenFor(_gym) - 1));

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) return const SizedBox.shrink();
    final now = widget.clock();
    final today = iso(now);
    final gym = _gym;
    final auto = nextPos(gym, p, today);
    final four = fourDays(gym);
    final pos = (_picked ?? auto).clamp(0, lenFor(gym) - 1);
    final idx = idxFor(gym)[pos];
    final len = p.slots(idx);
    final cur = tickDoc(gym, today);
    final curN = nTicks(cur);
    final curDay = cur == null ? -1 : (cur['day'] as num?)?.toInt() ?? -1;
    final locked = curN > 0 && curDay != idx;
    final rec = weekRec(gym, p, today, pos);
    final past = !locked && rec != null && rec.date != today && stateOf(rec) == 'done';
    final ticked = <int>{};
    if (!locked && curN > 0 && curDay == idx) {
      for (final k in (cur!['ex'] as Map).keys) {
        final n = int.tryParse('$k');
        if (n != null) ticked.add(n);
      }
    } else if (past) {
      for (final i in rec.items) {
        final n = (i['slot'] as num?)?.toInt();
        if (n != null) ticked.add(n);
      }
    }
    final week0 = week(gym, p, today);
    final full = curN > 0 && curDay >= 0 && curN >= p.slots(curDay);
    _setWake(widget.visible && !full);
    final kg = todayKg(gym, today);
    final lockName = curDay >= 0 && curDay < p.gym.length ? p.f(curDay) : '';

    String note = '';
    if (locked) {
      note = 'النهارده متسجل $lockName';
    } else if (past) {
      note = 'اتعمل ${weekdayNames[parseIso(rec.date).weekday - 1]}';
    } else if (len > 0 && ticked.length >= len) {
      note = 'اليوم خلص · امشي ٣٠ دقيقة';
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() < 200) return;
          _goto(v > 0 ? pos + 1 : pos - 1);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
          children: [
            if (gym['active']?['startedAt'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('فيه تمرين قديم شغال على الويب.',
                    style: bodyStyle(size: 13, color: C.muted)),
              ),
            Row(children: [
              for (var i = 0; i < week0.length; i++)
                Expanded(child: _stripBtn(p, i, pos, week0[i])),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: Text(
                    four
                        ? 'اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · مشي طويل'
                        : 'اليوم ١ · اليوم ٢ · راحة · اليوم ٣ · اليوم ٤ · اليوم ٥ · راحة',
                    key: const Key('cycle-line'),
                    textAlign: TextAlign.center,
                    style: bodyStyle(size: 12, color: C.muted)),
              ),
            ),
            Center(
              child: InkWell(
                key: const Key('days-toggle'),
                onTap: () => setState(() {
                  _picked = null;
                  setFourDays(gym, !four, _write);
                }),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(four ? 'أسبوع ٤ أيام · رجوع لـ ٥' : 'أسبوع سفر؟ خليه ٤ أيام',
                      style: bodyStyle(size: 13, color: C.accent)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: InkWell(
                  key: const Key('cycle-reset'),
                  onTap: _reset,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: C.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.accent),
                    ),
                    child: Text('ابدأ من اليوم 1',
                        style: bodyStyle(size: 14, w: FontWeight.w500)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Glass(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(p.f(idx), style: headStyle(size: 22)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text('${p.gym[idx]['g'] ?? ''}',
                      style: bodyStyle(size: 13, color: C.muted)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: _pill(
                        foodLine(gym),
                        () => showGoalSheet(context, gym: gym, write: _write),
                        key: const Key('food-line'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _pill(
                      kg == null ? 'سجّل الوزن' : 'الوزن ${kgTxt(kg)}',
                      () => showWeightSheet(context,
                          gym: gym, now: widget.clock(), write: _write),
                      key: const Key('weight-btn'),
                    ),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_restDay(gym, p, today))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Glass(
                  key: const Key('rest-card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(four && cycleState(gym, p, today).last == 3
                              ? 'مشي طويل: ٤٥ لـ ٦٠ دقيقة'
                              : 'راحة: مشي ٣٠ لـ ٤٥ دقيقة',
                          style: bodyStyle(size: 15, w: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text('النهارده: من غير بطاطا بعد الجيم، والبيض زي ما هو',
                          style: bodyStyle(size: 13, color: C.muted)),
                    ],
                  ),
                ),
              ),
            for (var i = 0; i < len; i++)
              _row(p, gym, idx, pos, i, ticked.contains(i), locked, past, rec),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Text('${ticked.length} من $len',
                    key: const Key('foot-count'),
                    style: bodyStyle(size: 14, w: FontWeight.w500)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(note,
                      style: bodyStyle(
                          size: 13, color: full ? C.good : C.muted)),
                ),
              ]),
            ),
            ..._logView(p, gym, today),
            InkWell(
              onTap: () => setState(() => _rules = !_rules),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: AlignmentDirectional.centerStart,
                child: Text('قواعد التوقيت والسلامة',
                    style: bodyStyle(size: 14, color: C.accent)),
              ),
            ),
            if (_rules)
              for (final r in p.rules)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r[0], style: bodyStyle(size: 14, w: FontWeight.w600)),
                      Text(r.length > 1 ? r[1] : '',
                          style: bodyStyle(size: 13, color: C.muted)),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  List<Widget> _logView(GymProgram p, Docs gym, String today) {
    final log = gymLog(gym, p);
    final shown = _allLog ? log : log.take(5).toList();
    return [
      const SizedBox(height: 6),
      Glass(
        key: const Key('gym-log'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                  child: Text('سجل الجيم',
                      style: bodyStyle(size: 15, w: FontWeight.w600))),
              Text('الأسبوع ده ${visitsThisWeek(log, today)} من ${lenFor(gym)}',
                  key: const Key('log-week'),
                  style: bodyStyle(size: 13, color: C.accent)),
            ]),
            const SizedBox(height: 6),
            if (log.isEmpty)
              Text('لسه مفيش زيارات', style: bodyStyle(size: 13, color: C.muted)),
            for (final v in shown)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                        '${weekdayNames[parseIso(v.date).weekday - 1]} ${parseIso(v.date).day}/${parseIso(v.date).month}',
                        style: bodyStyle(size: 13)),
                  ),
                  Expanded(
                      child: Text(v.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: bodyStyle(size: 13, color: C.muted))),
                  Text(v.planned > 0 ? '${v.sets} من ${v.planned}' : '${v.sets}',
                      style: bodyStyle(
                          size: 13,
                          color: v.planned > 0 && v.sets >= v.planned ? C.good : C.muted)),
                ]),
              ),
            if (log.length > 5)
              InkWell(
                key: const Key('log-all'),
                onTap: () => setState(() => _allLog = !_allLog),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(_allLog ? 'أقل' : 'كل الزيارات (${log.length})',
                      style: bodyStyle(size: 13, color: C.accent)),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
    ];
  }

  Widget _pill(String t, VoidCallback f, {Key? key}) => InkWell(
        key: key,
        onTap: f,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.line),
          ),
          child: Text(t, style: bodyStyle(size: 13)),
        ),
      );

  Widget _stripBtn(GymProgram p, int i, int pos, String state) {
    final on = i == pos;
    final border = state == 'done'
        ? C.good
        : state == 'part'
            ? C.warn
            : C.line;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        key: Key('strip-$i'),
        onTap: () => _goto(i),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.accent : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.accent : border, width: 1.5),
          ),
          child: Text(p.t(idxFor(_gym)[i]),
              maxLines: 1,
              style: bodyStyle(
                  size: 13,
                  w: FontWeight.w600,
                  color: on ? C.bg : C.ink)),
        ),
      ),
    );
  }

  Widget _row(GymProgram p, Docs gym, int idx, int pos, int i, bool on,
      bool locked, bool past, GymSession? rec) {
    final sl = p.sl(idx)![i] as Map;
    final e = exOf(gym, p, idx, i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: Key('row-$i'),
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (locked) {
            final cur = tickDoc(gym, iso(widget.clock()));
            final cd = (cur?['day'] as num?)?.toInt() ?? -1;
            toast(
                'النهارده متسجل ${cd >= 0 ? p.f(cd) : ''}. شيل العلامات منه الأول.');
            return;
          }
          if (past) {
            toast('اليوم ده اتعمل قبل كده في الدورة دي.');
            return;
          }
          tick(gym, p, pos, i, widget.clock(),
              write: _write,
              patchLog: (d, g) => widget.store.patchLog(d, g),
              say: toast);
        },
        onLongPress: () => showExerciseSheet(context,
            gym: gym, program: p, idx: idx, slot: i, write: _write),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: on ? C.goodSoft : C.surface.withValues(alpha: 0.82),
            border: Border.all(color: on ? C.good : C.line),
          ),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? C.good : null,
                border: Border.all(color: on ? C.good : C.muted, width: 1.5),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${e['ar']}',
                      style: bodyStyle(size: 15, w: FontWeight.w500)),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text('${e['en']}',
                        style: bodyStyle(size: 12, color: C.muted)),
                  ),
                ],
              ),
            ),
            Text('${sl['s']} × ${sl['r']}',
                style: bodyStyle(size: 13, color: C.muted)),
          ]),
        ),
      ),
    );
  }
}
