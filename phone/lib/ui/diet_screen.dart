import 'dart:async';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:material_ui/material_ui.dart';
import '../data/remote.dart';
import '../data/store.dart';
import '../domain/dates.dart';
import '../domain/diet.dart';
import '../domain/gym.dart';
import 'glass.dart';
import 'sheet.dart';
import 'theme.dart';

typedef PickPhoto = Future<String?> Function(bool camera);
typedef KeepPhoto = Future<String> Function(String src, String name);

Future<String?> photoPick(bool camera) async {
  final x = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 70);
  return x?.path;
}

/// Signed-URL cache shared by the diet screens (1 hour, in memory).
class PhotoCache {
  final MealPhotos? photos;
  PhotoCache(this.photos);
  final _urls = <String, (String, DateTime)>{};
  final _loading = <String, Future<String?>>{};

  Future<String?> url(String path) {
    final c = _urls[path];
    if (c != null && c.$2.isAfter(DateTime.now())) return Future.value(c.$1);
    final p = photos;
    if (p == null) return Future.value(null);
    return _loading[path] ??= p.signedUrl(path).then<String?>((u) {
      _urls[path] = (u, DateTime.now().add(const Duration(minutes: 55)));
      return u;
    }).catchError((_) => null).whenComplete(() => _loading.remove(path));
  }
}

class MealImage extends StatelessWidget {
  final Map<String, dynamic> meal;
  final PhotoCache cache;
  final double size;
  final bool fit;
  const MealImage(this.meal, this.cache, {super.key, this.size = 72, this.fit = false});

  Widget _ph() => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.line)),
      );

  @override
  Widget build(BuildContext context) {
    final local = meal['local'] as String?;
    final photo = meal['photo'] as String?;
    Widget img;
    if (local != null && File(local).existsSync()) {
      img = Image.file(File(local),
          width: fit ? null : size, height: fit ? null : size,
          fit: fit ? BoxFit.contain : BoxFit.cover);
    } else if (photo != null) {
      img = FutureBuilder<String?>(
        future: cache.url(photo),
        builder: (c, s) => s.data == null
            ? _ph()
            : Image.network(s.data!,
                width: fit ? null : size, height: fit ? null : size,
                fit: fit ? BoxFit.contain : BoxFit.cover,
                errorBuilder: (_, e, st) => _ph()),
      );
    } else {
      return _ph();
    }
    return fit ? img : ClipRRect(borderRadius: BorderRadius.circular(10), child: img);
  }
}

void viewMeal(BuildContext context, Map<String, dynamic> meal, PhotoCache cache) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: C.bg,
      insetPadding: const EdgeInsets.all(12),
      child: InteractiveViewer(child: MealImage(meal, cache, fit: true)),
    ),
  );
}

String hhmm(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}

/// Camera files live in the cache dir and can be cleared before upload.
/// Keep our own copy in the app documents dir until it is uploaded.
Future<String> keepPhoto(String src, String name) async {
  try {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/meals');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return (await File(src).copy('${dir.path}/$name.jpg')).path;
  } catch (_) {
    return src;
  }
}

String dayLabel(String d) => '${weekdayNames[parseIso(d).weekday - 1]} $d';

/// Diet tab. Arabic, RTL.
class DietScreen extends StatefulWidget {
  final Store store;
  final MealPhotos? photos;
  final PickPhoto pick;
  final DateTime Function() clock;
  final KeepPhoto keep;
  const DietScreen(this.store,
      {super.key,
      this.photos,
      this.pick = photoPick,
      this.clock = DateTime.now,
      this.keep = keepPhoto});

  @override
  State<DietScreen> createState() => _DietScreenState();
}

class _DietScreenState extends State<DietScreen> {
  String? _date;
  late final PhotoCache _cache = PhotoCache(widget.photos);
  Timer? _retry;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_changed);
    unawaited(retryUploads());
    _retry = Timer.periodic(
        const Duration(seconds: 45), (_) => unawaited(retryUploads()));
  }

  @override
  void dispose() {
    _retry?.cancel();
    widget.store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  DietDocs get _diet => widget.store.all('diet');
  String get _today => iso(widget.clock());
  String get _d => _date ?? _today;

  Future<void> retryUploads() async {
    final ph = widget.photos;
    final uid = ph?.uid;
    if (ph == null || uid == null || _busy) return;
    _busy = true;
    try {
      for (final e in _diet.entries.toList()) {
        if (!e.key.startsWith('m_')) continue;
        final date = e.key.substring(2);
        for (final k in mealsOf(_diet, date).keys.toList()) {
          final m = mealOf(_diet, date, k);
          final local = m?['local'] as String?;
          if (m == null || local == null) continue;
          if (!File(local).existsSync()) continue;
          final path = '$uid/${date}_${k}_${m['at']}.jpg';
          try {
            await ph.upload(path, local);
          } catch (_) {
            continue;
          }
          final cur = mealOf(_diet, date, k);
          if (cur != null && cur['local'] == local) {
            final doc = withMeal(_diet, date, k, {
              ...cur,
              'photo': path,
              'local': null,
            });
            await widget.store.write('diet', mealId(date), doc);
          }
        }
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _fast(bool f) =>
      widget.store.write('diet', mealId(_d), withFast(_diet, _d, f));

  Future<void> _log(String key, {Map<String, dynamic>? old, bool camera = true}) async {
    final date = _d;
    String? photoPath;
    if (old == null) {
      photoPath = await widget.pick(camera);
      if (photoPath == null || !mounted) return;
    }
    final res = await showGlassSheet<_MealEdit>(context, rtl: true,
        builder: (ctx) => _MealSheet(
            cache: _cache,
            pick: widget.pick,
            old: old,
            firstPhoto: photoPath));
    if (res == null) return;
    final now = widget.clock().millisecondsSinceEpoch;
    final newPhoto = res.photo != null && res.photo != old?['local'];
    final kept = newPhoto ? await widget.keep(res.photo!, '${date}_${key}_$now') : null;
    final meal = <String, dynamic>{
      'note': res.note,
      'photo': newPhoto ? null : old?['photo'],
      'local': newPhoto ? kept : old?['local'],
      'at': newPhoto || old == null ? now : (old['at'] ?? now),
    };
    await widget.store.write('diet', mealId(date), withMeal(_diet, date, key, meal));
    unawaited(retryUploads());
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final fast = isFast(_diet, d);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
        children: [
          Row(children: [
            _arrow('<', () => setState(() => _date = addDays(d, -1)), 'prev'),
            Expanded(
              child: Center(
                child: Text(d == _today ? 'النهارده · ${dayLabel(d)}' : dayLabel(d),
                    key: const Key('diet-date'),
                    style: bodyStyle(size: 15, w: FontWeight.w600)),
              ),
            ),
            _arrow('>', () => setState(() => _date = addDays(d, 1)), 'next'),
          ]),
          const SizedBox(height: 10),
          _habits(d),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _seg('يوم عادي', !fast, () => _fast(false), 'seg-normal')),
            const SizedBox(width: 8),
            Expanded(child: _seg('يوم صيام', fast, () => _fast(true), 'seg-fast')),
          ]),
          const SizedBox(height: 10),
          InkWell(
            key: const Key('report-btn'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => DietReportScreen(widget.store, _cache,
                    clock: widget.clock))),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: C.line),
              ),
              child: Text('التقرير', style: bodyStyle(size: 15, color: C.accent)),
            ),
          ),
          const SizedBox(height: 12),
          for (final k in keysFor(fast)) _card(k, d),
        ],
      ),
    );
  }

  DietDocs get _hab => widget.store.all('habits');

  Future<void> _toggleHabit(String d, String k) {
    final cur = {...(_hab[habitId(d)] ?? <String, dynamic>{})};
    cur[k] = !(cur[k] == true);
    return widget.store.write('habits', habitId(d), cur);
  }

  Widget _habits(String d) {
    final n = habitKeys.where((k) => habitDone(_hab, d, k)).length;
    return Glass(
      key: const Key('habits-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('عادات اليوم', style: headStyle(size: 18))),
            Text('$n من ${habitKeys.length}',
                key: const Key('habits-count'),
                style: bodyStyle(size: 13, color: n == habitKeys.length ? C.good : C.muted)),
          ]),
          const SizedBox(height: 6),
          for (final k in habitKeys)
            InkWell(
              key: Key('habit-$k'),
              onTap: () => _toggleHabit(d, k),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: habitDone(_hab, d, k) ? C.good : null,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                          color: habitDone(_hab, d, k) ? C.good : C.line, width: 1.5),
                    ),
                    child: habitDone(_hab, d, k)
                        ? Text('✓', style: bodyStyle(size: 14, w: FontWeight.w700, color: C.bg))
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(habitLabels[k]!,
                        style: bodyStyle(
                            size: 15, color: habitDone(_hab, d, k) ? C.muted : C.ink)),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _arrow(String t, VoidCallback f, String k) => InkWell(
        key: Key('diet-$k'),
        onTap: f,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: Text(t, style: bodyStyle(size: 20, color: C.accent)),
        ),
      );

  Widget _seg(String t, bool on, VoidCallback f, String k) => InkWell(
        key: Key(k),
        onTap: f,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.accent : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.accent : C.line, width: 1.5),
          ),
          child: Text(t,
              style: bodyStyle(
                  size: 14, w: FontWeight.w600, color: on ? C.bg : C.ink)),
        ),
      );

  Widget _card(String key, String date) {
    final plan = plans[key]!;
    final m = mealOf(_diet, date, key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        key: Key('meal-$key'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(plan.title, style: headStyle(size: 18)),
            if (m != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('اتسجلت ${hhmm((m['at'] as num?)?.toInt() ?? 0)}',
                    style: bodyStyle(size: 12, color: C.muted)),
              ),
            const SizedBox(height: 8),
            for (final l in plan.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(l, style: bodyStyle(size: 14)),
              ),
            if (plan.muted != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(plan.muted!, style: bodyStyle(size: 12, color: C.muted)),
              ),
            const SizedBox(height: 10),
            if (m == null)
              Row(children: [
                Expanded(
                  flex: 3,
                  child: InkWell(
                    key: Key('shoot-$key'),
                    onTap: () => _log(key),
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: C.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('صوّر الوجبة',
                          style: bodyStyle(size: 16, w: FontWeight.w600, color: C.bg)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: InkWell(
                    key: Key('gallery-$key'),
                    onTap: () => _log(key, camera: false),
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: C.accent, width: 1.5),
                      ),
                      child: Text('من الصور',
                          style: bodyStyle(size: 15, w: FontWeight.w600, color: C.accent)),
                    ),
                  ),
                ),
              ])
            else
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  key: Key('thumb-$key'),
                  onTap: () => viewMeal(context, m, _cache),
                  child: MealImage(m, _cache),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${m['note'] ?? ''}',
                      key: Key('note-$key'), style: bodyStyle(size: 14)),
                ),
                InkWell(
                  key: Key('edit-$key'),
                  onTap: () => _log(key, old: m),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text('تعديل', style: bodyStyle(size: 14, color: C.accent)),
                  ),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _MealEdit {
  final String note;
  final String? photo; // local path of the photo to keep or use
  _MealEdit(this.note, this.photo);
}

class _MealSheet extends StatefulWidget {
  final PhotoCache cache;
  final PickPhoto pick;
  final Map<String, dynamic>? old;
  final String? firstPhoto;
  const _MealSheet(
      {required this.cache, required this.pick, this.old, this.firstPhoto});
  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  late final _c = TextEditingController(text: '${widget.old?['note'] ?? ''}');
  String? _photo;

  @override
  void initState() {
    super.initState();
    _photo = widget.firstPhoto;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _retake(bool camera) async {
    final p = await widget.pick(camera);
    if (p != null && mounted) setState(() => _photo = p);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> preview = _photo != null
        ? {'local': _photo}
        : (widget.old ?? <String, dynamic>{});
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 220,
            child: Center(child: MealImage(preview, widget.cache, fit: true)),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('meal-note'),
            controller: _c,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'ملاحظاتك'),
          ),
          const SizedBox(height: 10),
          Row(children: [
            if (widget.old != null)
              Expanded(
                child: InkWell(
                  key: const Key('meal-retake'),
                  onTap: () => _retake(true),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.line),
                    ),
                    child: Text('صوّر تاني', style: bodyStyle(size: 15)),
                  ),
                ),
              ),
            if (widget.old != null) const SizedBox(width: 8),
            if (widget.old != null)
              Expanded(
                child: InkWell(
                  key: const Key('meal-gallery'),
                  onTap: () => _retake(false),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.line),
                    ),
                    child: Text('من الصور', style: bodyStyle(size: 15)),
                  ),
                ),
              ),
            if (widget.old != null) const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                key: const Key('meal-save'),
                onTap: () => Navigator.of(context).pop(_MealEdit(
                    _c.text.trim(), _photo ?? widget.old?['local'] as String?)),
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: C.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('حفظ',
                      style: bodyStyle(size: 15, w: FontWeight.w600, color: C.bg)),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class DietReportScreen extends StatefulWidget {
  final Store store;
  final PhotoCache cache;
  final DateTime Function() clock;
  const DietReportScreen(this.store, this.cache, {super.key, required this.clock});
  @override
  State<DietReportScreen> createState() => _DietReportState();
}

class _DietReportState extends State<DietReportScreen> {
  String _range = 'week'; // week, month, q, all, custom
  DateTimeRange? _custom;
  GymProgram? _p;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_changed);
    loadProgram().then((v) {
      if (mounted) setState(() => _p = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Map<String, List<GymVisit>> _visits(Docs gym) {
    final p = _p;
    final out = <String, List<GymVisit>>{};
    if (p == null) return out;
    try {
      for (final s in sessions(gym, p)) {
        final pos = gymIdx.indexOf(s.day);
        final t = pos >= 0 && pos < 4
            ? 'اليوم ${pos + 1}'
            : (s.title.isNotEmpty ? s.title : 'جيم');
        (out[s.date] ??= []).add(GymVisit(t, s.sets, s.planned));
      }
    } catch (_) {}
    return out;
  }

  String _earliest(DietDocs diet, Map<String, List<GymVisit>> g,
      List<MapEntry<String, double>> w, String today) {
    var e = today;
    for (final k in diet.keys) {
      if (k.startsWith('m_') && k.substring(2).compareTo(e) < 0) e = k.substring(2);
    }
    for (final k in g.keys) {
      if (k.compareTo(e) < 0) e = k;
    }
    if (w.isNotEmpty && w.first.key.compareTo(e) < 0) e = w.first.key;
    return e;
  }

  Future<void> _pick() async {
    final now = widget.clock();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: now,
      initialDateRange: _custom ??
          DateTimeRange(start: now.subtract(const Duration(days: 13)), end: now),
    );
    if (r != null && mounted) {
      setState(() {
        _custom = r;
        _range = 'custom';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = iso(widget.clock());
    final diet = widget.store.all('diet');
    final gym = widget.store.all('gym');
    final visits = _visits(gym);
    final w = weights(gym);
    String from, to = today;
    switch (_range) {
      case 'month':
        from = addDays(today, -29);
      case 'q':
        from = addDays(today, -89);
      case 'all':
        from = _earliest(diet, visits, w, today);
      case 'custom':
        from = iso(_custom!.start);
        to = iso(_custom!.end);
      default:
        from = addDays(today, -6);
    }
    final r = report(diet, from, to, gym: visits, weights: w);
    final nDays = parseIso(to).difference(parseIso(from)).inDays + 1;
    final wk = (nDays / 7).ceil();
    String kg(double v) => v.toStringAsFixed(1);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: C.bg,
          title: Text('التقرير', style: headStyle(size: 20)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('الأسبوع', _range == 'week', () => setState(() => _range = 'week'), 'range-week'),
              _chip('الشهر', _range == 'month', () => setState(() => _range = 'month'), 'range-month'),
              _chip('٣ شهور', _range == 'q', () => setState(() => _range = 'q'), 'range-q'),
              _chip('الكل', _range == 'all', () => setState(() => _range = 'all'), 'range-all'),
              _chip(_range == 'custom' ? '$from لـ $to' : 'تاريخ', _range == 'custom', _pick, 'range-custom'),
            ]),
            const SizedBox(height: 12),
            Glass(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$from لـ $to · $nDays يوم',
                      key: const Key('rep-range'), style: bodyStyle(size: 13, color: C.muted)),
                  const SizedBox(height: 8),
                  Text('الجيم', style: headStyle(size: 16)),
                  const SizedBox(height: 2),
                  Text('أيام الجيم: ${r.gymDays} من ${wk * 4}',
                      key: const Key('rep-gym'), style: bodyStyle(size: 15)),
                  Text('تمارين اتعملت: ${r.gymSets}',
                      key: const Key('rep-sets'), style: bodyStyle(size: 15)),
                  if (r.wFrom != null)
                    Text(
                        r.wTo != null && r.wTo != r.wFrom
                            ? 'الوزن: ${kg(r.wFrom!)} ← ${kg(r.wTo!)} كيلو (${r.wTo! < r.wFrom! ? 'نزل' : 'زاد'} ${kg((r.wTo! - r.wFrom!).abs())})'
                            : 'الوزن: ${kg(r.wFrom!)} كيلو',
                        key: const Key('rep-weight'),
                        style: bodyStyle(size: 15)),
                  const SizedBox(height: 10),
                  Text('الأكل', style: headStyle(size: 16)),
                  const SizedBox(height: 2),
                  Text('أيام متسجلة: ${r.days}',
                      key: const Key('rep-days'), style: bodyStyle(size: 15)),
                  Text('وجبات متسجلة: ${r.logged} من ${r.expected}',
                      key: const Key('rep-meals'), style: bodyStyle(size: 15)),
                  Text('أيام صيام: ${r.fastDays}',
                      key: const Key('rep-fast'), style: bodyStyle(size: 15)),
                  Text('الالتزام: ${r.percent}%',
                      key: const Key('rep-pct'),
                      style: bodyStyle(size: 15, w: FontWeight.w600, color: C.accent)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _habitReport(widget.store.all('habits'), from, to),
            const SizedBox(height: 12),
            if (r.dates.isEmpty)
              Text('مفيش حاجة متسجلة في المدة دي.', style: bodyStyle(size: 14, color: C.muted)),
            for (final d in r.dates) _day(diet, d, r.gym[d]),
          ],
        ),
      ),
    );
  }

  Widget _chip(String t, bool on, VoidCallback f, String k) => InkWell(
        key: Key(k),
        onTap: f,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.accent : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.accent : C.line, width: 1.5),
          ),
          child: Text(t,
              style: bodyStyle(
                  size: 14, w: FontWeight.w600, color: on ? C.bg : C.ink)),
        ),
      );

  Widget _habitReport(DietDocs habits, String from, String to) {
    final st = habitStats(habits, from, to);
    final all = st.values.fold(0, (a, x) => a + x.done);
    final max = st.values.fold(0, (a, x) => a + x.days);
    return Glass(
      key: const Key('rep-habits'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('العادات', style: headStyle(size: 16))),
            Text('${max == 0 ? 0 : (all * 100 / max).round()}%',
                style: bodyStyle(size: 15, w: FontWeight.w600, color: C.accent)),
          ]),
          for (final k in habitKeys)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(habitLabels[k]!, style: bodyStyle(size: 14)),
                  Text(
                      '${st[k]!.done} من ${st[k]!.days} يوم · ${st[k]!.percent}% · السلسلة: ${st[k]!.streak} · أطول سلسلة: ${st[k]!.best}',
                      key: Key('rep-habit-$k'),
                      style: bodyStyle(size: 12, color: C.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _day(DietDocs diet, String d, List<GymVisit>? g) {
    final fast = isFast(diet, d);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        key: Key('day-$d'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(dayLabel(d),
                    style: bodyStyle(size: 14, w: FontWeight.w600)),
              ),
              if (fast) Text('صيام', style: bodyStyle(size: 12, color: C.warn)),
            ]),
            for (final v in g ?? const <GymVisit>[])
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                    'جيم: ${v.title} · ${v.done}${v.planned > 0 ? ' من ${v.planned}' : ''} تمارين',
                    key: Key('gym-$d'),
                    style: bodyStyle(size: 14, color: C.good)),
              ),
            for (final k in keysFor(fast))
              if (mealOf(diet, d, k) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    InkWell(
                      onTap: () => viewMeal(context, mealOf(diet, d, k)!, widget.cache),
                      child: MealImage(mealOf(diet, d, k)!, widget.cache, size: 64),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '${plans[k]!.title} · ${hhmm(((mealOf(diet, d, k)!['at']) as num?)?.toInt() ?? 0)}',
                              style: bodyStyle(size: 12, color: C.muted)),
                          Text('${mealOf(diet, d, k)!['note'] ?? ''}',
                              style: bodyStyle(size: 14)),
                        ],
                      ),
                    ),
                  ]),
                ),
          ],
        ),
      ),
    );
  }
}
