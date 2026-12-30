import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, FileOptions;
import 'package:url_launcher/url_launcher.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../domain/dates.dart';
import '../domain/english.dart';
import 'glass.dart';
import 'theme.dart';

const engCol = 'eng';
const bundledWeeks = ['2026-12-28'];
const voiceBucket = 'eng_voice';

/// Set by a tapped reminder: 'eng_study', 'eng_review' or 'eng_record'.
final engIntent = ValueNotifier<String?>(null);

/// Device text-to-speech, swappable in tests.
abstract class Speaker {
  Future<void> say(String text);
}

class TtsSpeaker implements Speaker {
  final _t = FlutterTts();
  bool _ready = false;
  @override
  Future<void> say(String text) async {
    try {
      if (!_ready) {
        await _t.setLanguage('en-US');
        await _t.setSpeechRate(0.45);
        _ready = true;
      }
      await _t.stop();
      await _t.speak(text);
    } catch (_) {}
  }
}

/// Voice notes: recorded on the phone, then kept in the private cloud
/// bucket so they survive a phone change and show on every device.
abstract class Voice {
  Future<bool> start(String key);
  Future<int?> stop(); // seconds
  Future<void> cancel();
  Future<bool> upload(String key); // true when it is in the cloud
  Future<void> play(String key);
  Future<void> pause();
}

class DeviceVoice implements Voice {
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  DateTime? _t0;

  Future<String> _path(String key) async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/english');
    if (!d.existsSync()) d.createSync(recursive: true);
    return '${d.path}/$key.m4a';
  }

  String? get _uid {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> start(String key) async {
    try {
      if (!await _rec.hasPermission()) return false;
      await _player.stop();
      // AAC mono 24 kbps: 5 minutes is about 0.9 MB.
      await _rec.start(
          const RecordConfig(
              encoder: AudioEncoder.aacLc, bitRate: 24000, sampleRate: 16000, numChannels: 1),
          path: await _path(key));
      _t0 = DateTime.now();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<int?> stop() async {
    try {
      final p = await _rec.stop();
      if (p == null || _t0 == null) return null;
      return DateTime.now().difference(_t0!).inSeconds;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _rec.cancel();
    } catch (_) {}
  }

  @override
  Future<bool> upload(String key) async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      final f = File(await _path(key));
      if (!f.existsSync()) return false;
      await Supabase.instance.client.storage.from(voiceBucket).upload('$uid/$key.m4a', f,
          fileOptions: const FileOptions(contentType: 'audio/mp4', upsert: true));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> play(String key) async {
    try {
      final f = File(await _path(key));
      if (!f.existsSync()) {
        final uid = _uid;
        if (uid == null) return;
        final bytes =
            await Supabase.instance.client.storage.from(voiceBucket).download('$uid/$key.m4a');
        await f.writeAsBytes(bytes);
      }
      await _player.setFilePath(f.path);
      await _player.play();
    } catch (_) {}
  }

  @override
  Future<void> pause() async {
    try {
      await _player.pause();
    } catch (_) {}
  }
}

/// Loads the bundled weeks plus every week added in Supabase. Weeks are
/// cached and never dropped, so old words keep coming back for review.
Future<List<EngWeek>> loadWeeks(Store store) async {
  final byWeek = <String, EngWeek>{};
  final cache = <String, Map>{};
  for (final w in bundledWeeks) {
    try {
      byWeek[w] = EngWeek.parse(await rootBundle.loadString('assets/english/$w.json'));
    } catch (_) {}
  }
  try {
    final c = await store.getMeta('eng_weeks');
    if (c != null) {
      for (final j in jsonDecode(c) as List) {
        final m = j as Map;
        cache['${m['week']}'] = m;
      }
    }
  } catch (_) {}
  try {
    final rows = await Supabase.instance.client
        .from('eng_week')
        .select('week,data')
        .timeout(const Duration(seconds: 6));
    for (final r in rows) {
      cache['${r['week']}'] = {...(r['data'] as Map), 'week': '${r['week']}'};
    }
    await store.setMeta('eng_weeks', jsonEncode(cache.values.toList()));
  } catch (_) {}
  for (final m in cache.values) {
    try {
      final w = EngWeek.fromJson(m);
      byWeek[w.week] = w;
    } catch (_) {}
  }
  return byWeek.values.toList()..sort((a, b) => a.week.compareTo(b.week));
}

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

class EnglishScreen extends StatefulWidget {
  final Store store;
  final DateTime Function() clock;
  final Speaker? speaker;
  final Voice? voice;
  final Future<List<EngWeek>> Function(Store)? weeks;
  final Future<void> Function(String url)? open;
  final Future<void> Function(List<ReminderSlot>)? onReminders;
  const EnglishScreen(this.store,
      {super.key,
      DateTime Function()? clock,
      this.speaker,
      this.voice,
      this.weeks,
      this.open,
      this.onReminders})
      : clock = clock ?? DateTime.now;

  @override
  State<EnglishScreen> createState() => _EnglishState();
}

class _EnglishState extends State<EnglishScreen> {
  late final Speaker _speak = widget.speaker ?? TtsSpeaker();
  late final Voice _voice = widget.voice ?? DeviceVoice();
  List<EngWeek>? _weeks;
  List<EngCard> _q = [];
  int _fresh = 0, _review = 0;
  bool _flip = false;
  String _day = '';
  String? _recKey; // key being recorded
  bool _holding = false;
  int _recSec = 0;
  Timer? _recT;
  String? _playing;
  final _story = TextEditingController();
  bool _storyLoaded = false;
  bool _sayIt = false;
  Timer? _storySave;

  final _voiceKey = GlobalKey();
  EngDocs get _eng => widget.store.all(engCol);

  /// Opens the part of the tab a reminder points at.
  void _onIntent() {
    final i = engIntent.value;
    if (i == null || _weeks == null || !mounted) return;
    engIntent.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (i == 'eng_review' && learned(_weeks!, _eng).isNotEmpty) {
        _openReview();
      } else if (i == 'eng_record' && _voiceKey.currentContext != null) {
        Scrollable.ensureVisible(_voiceKey.currentContext!,
            duration: const Duration(milliseconds: 300), alignment: 0.1);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }
  String get _today => iso(widget.clock());

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
    engIntent.addListener(_onIntent);
    (widget.weeks ?? loadWeeks)(widget.store).then((w) {
      if (!mounted) return;
      _weeks = w;
      _build();
      _retryUploads();
      _onIntent();
    });
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    engIntent.removeListener(_onIntent);
    _recT?.cancel();
    _storySave?.cancel();
    _story.dispose();
    super.dispose();
  }

  void _build() {
    final q = queueFor(_weeks ?? [], _eng, _today);
    setState(() {
      _day = _today;
      _q = q.all;
      _fresh = q.fresh.length;
      _review = q.review.length;
      _flip = false;
    });
  }

  Future<void> _answer(bool got) async {
    if (_q.isEmpty) return;
    final c = _q.first;
    final w = widget.store.write(engCol, cardDoc(c.id), answer(progressOf(_eng, c.id), got, _today));
    setState(() {
      _q = [..._q.skip(1), if (!got) c];
      _flip = false;
    });
    if (_q.isEmpty && !_eng.containsKey(dayDoc(_today))) {
      unawaited(widget.store.write(engCol, dayDoc(_today),
          {'at': widget.clock().millisecondsSinceEpoch, 'cards': _fresh + _review}));
    }
    await w;
  }

  // ---------- voice ----------
  Future<void> _recStart(String key) async {
    if (_recKey != null) return;
    _holding = true;
    final ok = await _voice.start(key);
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(const SnackBar(content: Text('Allow the microphone to record')));
      }
      return;
    }
    setState(() {
      _recKey = key;
      _recSec = 0;
    });
    _recT = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _recSec++);
      if (_recSec >= 300) _recStop();
    });
    if (!_holding) await _recStop(); // released while the mic was starting
  }

  void _release() {
    _holding = false;
    _recStop();
  }

  Future<void> _recStop() async {
    final key = _recKey;
    if (key == null) return;
    _recT?.cancel();
    final s = await _voice.stop();
    setState(() => _recKey = null);
    if (s == null || s < 2) {
      await _voice.cancel();
      return;
    }
    final doc = {'sec': s, 'at': widget.clock().millisecondsSinceEpoch, 'cloud': false};
    unawaited(widget.store.write(engCol, recDoc(key), doc));
    if (await _voice.upload(key)) {
      unawaited(widget.store.write(engCol, recDoc(key), {...doc, 'cloud': true}));
    }
  }

  /// Recordings made offline go up the next time the tab opens.
  Future<void> _retryUploads() async {
    for (final e in _eng.entries.toList()) {
      if (!e.key.startsWith('r_') || e.value['cloud'] != false) continue;
      final key = e.key.substring(2);
      if (await _voice.upload(key)) {
        unawaited(widget.store.write(engCol, e.key, {...e.value, 'cloud': true}));
      }
    }
  }

  Future<void> _togglePlay(String key) async {
    if (_playing == key) {
      await _voice.pause();
      setState(() => _playing = null);
      return;
    }
    setState(() => _playing = key);
    await _voice.play(key);
  }

  // ---------- story ----------
  void _storyChanged(String _) {
    _storySave?.cancel();
    _storySave = Timer(const Duration(milliseconds: 800), _saveStory);
    setState(() {});
  }

  void _saveStory() {
    final cur = _eng[storyDoc(mondayOf(_today))] ?? {};
    widget.store.write(engCol, storyDoc(mondayOf(_today)),
        {...cur, 'text': _story.text, 'upd': widget.clock().millisecondsSinceEpoch});
  }

  void _insert(String w) {
    final t = _story.text;
    final sel = _story.selection;
    final at = sel.isValid ? sel.start : t.length;
    final pre = at > 0 && t[at - 1] != ' ' ? ' ' : '';
    final nt = '${t.substring(0, at)}$pre$w ${t.substring(at)}';
    _story.value = TextEditingValue(
        text: nt, selection: TextSelection.collapsed(offset: at + pre.length + w.length + 1));
    _storyChanged(nt);
  }

  void _tick(String w) {
    final id = storyDoc(mondayOf(_today));
    final cur = _eng[id] ?? {};
    final t = {...((cur['ticked'] as List?) ?? const []).map((e) => '$e')};
    t.contains(w) ? t.remove(w) : t.add(w);
    widget.store.write(engCol, id, {...cur, 'ticked': t.toList()});
  }

  Future<void> _openShadow(EngShadow sh) async {
    final url = sh.start > 0 ? '${sh.url}&t=${sh.start}s' : sh.url;
    if (widget.open != null) return widget.open!(url);
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _openReview() {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(
            groups: learned(_weeks ?? [], _eng), weeks: _weeks ?? [], speaker: _speak)));
  }

  @override
  Widget build(BuildContext context) {
    if (_weeks == null) return const Center(child: CircularProgressIndicator());
    if (_day != _today) WidgetsBinding.instance.addPostFrameCallback((_) => _build());
    final eng = _eng;
    final today = _today;
    final wk = weekOf(_weeks!, today);
    final dIdx = parseIso(today).weekday - 1;
    final isFri = widget.clock().weekday == DateTime.friday;
    final storyD = eng[storyDoc(mondayOf(today))];
    if (!_storyLoaded && storyD != null) {
      _story.text = '${storyD['text'] ?? ''}';
      _storyLoaded = true;
    }
    final recs = [
      for (final e in eng.entries)
        if (e.key.startsWith('r_') && !e.key.startsWith('r_story_'))
          MapEntry(e.key.substring(2), e.value)
    ]..sort((a, b) => b.key.compareTo(a.key));
    final st = streak(eng, today);
    final done = eng.containsKey(dayDoc(today));
    final nLearned = learned(_weeks!, eng).values.fold<int>(0, (a, b) => a + b.length);
    final storyStarted = storyD != null &&
        ('${storyD['text'] ?? ''}'.isNotEmpty || ((storyD['ticked'] as List?) ?? []).isNotEmpty);
    final storyRec = eng.containsKey(recDoc(storyRecKey(mondayOf(today))));

    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          Row(children: [
            Text('English', style: headStyle(size: 22)),
            const Spacer(),
            Text(st > 0 ? '$st day${st == 1 ? '' : 's'} in a row' : '',
                key: const Key('eng-streak'), style: bodyStyle(size: 13, color: C.muted)),
            InkWell(
              key: const Key('eng-reminders'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ReminderSettings(widget.store, onSave: widget.onReminders))),
              child: Container(
                constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(left: 12),
                child: Text('Reminders', style: bodyStyle(size: 13, color: C.accent)),
              ),
            ),
          ]),
          if (wk != null && wk.theme.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
                'This week: ${wk.theme}${wk.dayTitle(dIdx).isNotEmpty ? ' · ${wk.dayTitle(dIdx)}' : ''}',
                key: const Key('eng-theme'),
                style: bodyStyle(size: 13, color: C.accent)),
          ],
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: Text('$_fresh new · $_review review',
                  key: const Key('eng-count'), style: bodyStyle(size: 13, color: C.muted)),
            ),
            if (nLearned > 0)
              InkWell(
                key: const Key('eng-review-all'),
                onTap: _openReview,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.centerRight,
                  child: Text('All words ($nLearned)',
                      style: bodyStyle(size: 13, color: C.accent)),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          if (_q.isNotEmpty) _cardView(_q.first) else _doneCard(done),
          if (wk?.shadow(dIdx) != null) ...[
            const SizedBox(height: 14),
            _shadowView(wk!.shadow(dIdx)!, eng.containsKey(shadowDoc(today))),
          ],
          const SizedBox(height: 14),
          _voiceView(recs),
          if (isFri || storyStarted || storyRec) ...[
            const SizedBox(height: 14),
            _storyView(today, wk, storyD),
          ],
        ],
      ),
    );
  }

  Widget _cardView(EngCard c) {
    final left = _q.length;
    return Column(children: [
      GestureDetector(
        key: const Key('eng-card'),
        onTap: () => setState(() => _flip = !_flip),
        onHorizontalDragEnd: _flip
            ? (d) {
                final v = d.primaryVelocity ?? 0;
                if (v.abs() < 250) return;
                _answer(v > 0);
              }
            : null,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: EngCardFace(c, flipped: _flip, speaker: _speak, key: ValueKey('${c.id}-$_flip')),
        ),
      ),
      const SizedBox(height: 10),
      if (_flip)
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 52,
              child: OutlinedButton(
                key: const Key('eng-again'),
                onPressed: () => _answer(false),
                style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: C.line),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: Text('Again', style: bodyStyle(size: 16)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('eng-got'),
                onPressed: () => _answer(true),
                style: FilledButton.styleFrom(
                    backgroundColor: C.accent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: Text('Got it', style: bodyStyle(size: 16, w: FontWeight.w600, color: C.bg)),
              ),
            ),
          ),
        ])
      else
        Text('Tap the card to flip · $left left', style: bodyStyle(size: 12, color: C.muted)),
    ]);
  }

  /// When nothing is due yet, say when the first cards come.
  String _nextStart() {
    final up = [for (final w in _weeks ?? <EngWeek>[]) if (w.week.compareTo(_today) > 0) w.week]..sort();
    if (up.isEmpty) return 'No cards today';
    final d = up.first;
    if (d == addDays(_today, 1)) return 'Your first cards come tomorrow';
    final p = parseIso(d);
    return 'Your next cards start ${p.day}/${p.month}';
  }

  Widget _doneCard(bool done) => Glass(
        key: const Key('eng-done'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(done ? 'Cards done for today' : _nextStart(),
              style: bodyStyle(size: 17, w: FontWeight.w600, color: done ? C.good : C.ink)),
          const SizedBox(height: 4),
          Text('Shadow the clip, then record your day below.',
              style: bodyStyle(size: 13, color: C.muted)),
        ]),
      );

  Widget _shadowView(EngShadow sh, bool done) => Glass(
        key: const Key('eng-shadow'),
        child: Row(children: [
          Expanded(
            child: InkWell(
              key: const Key('eng-shadow-open'),
              onTap: () => _openShadow(sh),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Shadow 2 minutes', style: bodyStyle(size: 15, w: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(sh.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: bodyStyle(size: 13)),
                Text('${sh.channel} · repeat each line out loud',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyStyle(size: 12, color: C.muted)),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            key: const Key('eng-shadow-done'),
            onTap: () => done
                ? null
                : widget.store.write(engCol, shadowDoc(_today),
                    {'at': widget.clock().millisecondsSinceEpoch}),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
              alignment: Alignment.center,
              child: Text(done ? 'Done ✓' : 'Done',
                  style: bodyStyle(size: 14, color: done ? C.good : C.accent)),
            ),
          ),
        ]),
      );

  Widget _mic(String key, String idle) {
    final on = _recKey == key;
    return GestureDetector(
      key: Key(key.startsWith('story_') ? 'eng-story-mic' : 'eng-mic'),
      onLongPressStart: (_) => _recStart(key),
      onLongPressEnd: (_) => _release(),
      onLongPressCancel: () => _holding = false,
      onTap: () => on ? _release() : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.accent : C.bg,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: C.accent, width: 1.5),
        ),
        child: Text(
          on ? 'Recording  ${_mmss(_recSec)} / 5:00  · release to save' : idle,
          style: bodyStyle(size: 15, w: FontWeight.w600, color: on ? C.bg : C.accent),
        ),
      ),
    );
  }

  Widget _recRow(String key, String label, Map<String, dynamic> d) => InkWell(
        key: Key('eng-rec-$key'),
        onTap: () => _togglePlay(key),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Text(_playing == key ? 'Pause' : 'Play', style: bodyStyle(size: 14, color: C.accent)),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: bodyStyle(size: 14))),
            if (d['cloud'] == false)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text('not saved online yet', style: bodyStyle(size: 11, color: C.warn)),
              ),
            Text(_mmss((d['sec'] as num?)?.toInt() ?? 0), style: bodyStyle(size: 13, color: C.muted)),
          ]),
        ),
      );

  Widget _voiceView(List<MapEntry<String, Map<String, dynamic>>> recs) {
    final has = recs.any((r) => r.key == _today);
    return Glass(
      key: _voiceKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your day in English', style: bodyStyle(size: 15, w: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(has ? 'Recorded today. Hold to record again.' : 'Hold the button and talk for up to 5 minutes.',
            style: bodyStyle(size: 13, color: C.muted)),
        const SizedBox(height: 12),
        _mic(_today, 'Hold to record'),
        if (recs.isNotEmpty) const SizedBox(height: 10),
        for (final r in recs.take(7)) _recRow(r.key, _niceDate(r.key), r.value),
        if (recs.length > 7)
          InkWell(
            key: const Key('eng-rec-all'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => _AllRecs(this, recs))),
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              alignment: Alignment.centerLeft,
              child: Text('All recordings (${recs.length})',
                  style: bodyStyle(size: 13, color: C.accent)),
            ),
          ),
      ]),
    );
  }

  String _niceDate(String d) {
    if (d == _today) return 'Today';
    if (d == addDays(_today, -1)) return 'Yesterday';
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final p = parseIso(d);
    return '${wd[p.weekday - 1]} ${p.day}/${p.month}';
  }

  Widget _toggle(String label, bool on, VoidCallback f, Key key) => Expanded(
        child: InkWell(
          key: key,
          onTap: f,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? C.accentSoft : null,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? C.accent : C.line),
            ),
            child: Text(label, style: bodyStyle(size: 14, color: on ? C.accent : C.ink)),
          ),
        ),
      );

  Widget _storyView(String today, EngWeek? wk, Map<String, dynamic>? storyD) {
    final words = weekWords(_weeks ?? [], today);
    final ticked = {...((storyD?['ticked'] as List?) ?? const []).map((e) => '$e')};
    final used = _sayIt ? ticked : {...usedWords(_story.text, words), ...ticked};
    final key = storyRecKey(mondayOf(today));
    final rec = _eng[recDoc(key)];
    return Glass(
      key: const Key('eng-story'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Friday story', style: bodyStyle(size: 15, w: FontWeight.w600))),
          Text('${used.length} of ${words.length} words', style: bodyStyle(size: 13, color: C.muted)),
        ]),
        const SizedBox(height: 4),
        Text(
            wk != null && wk.prompt.isNotEmpty
                ? wk.prompt
                : 'A short story with this week\'s words.',
            key: const Key('eng-prompt'),
            style: bodyStyle(size: 13, color: C.muted)),
        const SizedBox(height: 10),
        Row(children: [
          _toggle('Write it', !_sayIt, () => setState(() => _sayIt = false), const Key('eng-write')),
          const SizedBox(width: 8),
          _toggle('Say it', _sayIt, () => setState(() => _sayIt = true), const Key('eng-say-it')),
        ]),
        const SizedBox(height: 10),
        if (_sayIt) ...[
          _mic(key, 'Hold and tell the story'),
          if (rec != null) _recRow(key, 'Your story', rec),
          const SizedBox(height: 4),
          Text('Tick each word as you use it.', style: bodyStyle(size: 12, color: C.muted)),
        ] else
          TextField(
            key: const Key('eng-story-text'),
            controller: _story,
            onChanged: _storyChanged,
            minLines: 4,
            maxLines: 12,
            style: bodyStyle(size: 15),
            decoration: InputDecoration(
              hintText: 'It all started with a call from Riyadh...',
              filled: true,
              fillColor: C.bg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final w in words)
            InkWell(
              key: Key('eng-chip-$w'),
              onTap: () => _sayIt ? _tick(w) : _insert(w),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: used.contains(w) ? C.goodSoft : null,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: used.contains(w) ? C.good : C.line),
                ),
                child: Text(used.contains(w) ? '$w ✓' : w,
                    style: bodyStyle(size: 13, color: used.contains(w) ? C.good : C.ink)),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// Front or back of one card.
class EngCardFace extends StatelessWidget {
  final EngCard c;
  final bool flipped;
  final Speaker speaker;
  const EngCardFace(this.c, {super.key, required this.flipped, required this.speaker});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 300),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: flipped ? C.accent : C.line, width: 1.2),
        ),
        child: flipped ? _back() : _front(),
      );

  Widget _front() => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(c.pic, style: const TextStyle(fontSize: 64)),
          const SizedBox(height: 14),
          Text(c.w,
              key: const Key('eng-word'),
              textAlign: TextAlign.center,
              style: headStyle(size: c.w.length > 14 ? 26 : 34)),
          const SizedBox(height: 6),
          Text(c.idiom ? 'idiom' : c.pos, style: bodyStyle(size: 14, color: C.muted)),
          const SizedBox(height: 14),
          TextButton(
            key: const Key('eng-say'),
            onPressed: () => speaker.say(c.w),
            child: Text('Listen', style: bodyStyle(size: 15, color: C.accent)),
          ),
        ],
      );

  Widget _back() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(c.w, style: headStyle(size: 22))),
            TextButton(
              onPressed: () => speaker.say('${c.w}. ${c.ex}'),
              child: Text('Listen', style: bodyStyle(size: 14, color: C.accent)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(c.def, key: const Key('eng-def'), style: bodyStyle(size: 18, w: FontWeight.w500)),
          const SizedBox(height: 14),
          Text('"${c.ex}"', style: bodyStyle(size: 15).copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 14),
          if (c.syn.isNotEmpty) _line('Like', c.syn),
          if (c.use.isNotEmpty) _line(c.idiom ? 'Use it' : 'Used with', c.use),
        ],
      );

  Widget _line(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: RichText(
          text: TextSpan(children: [
            TextSpan(text: '$k  ', style: bodyStyle(size: 13, color: C.muted)),
            TextSpan(text: v, style: bodyStyle(size: 15)),
          ]),
        ),
      );
}

/// Every recording, newest first.
class _AllRecs extends StatelessWidget {
  final _EnglishState s;
  final List<MapEntry<String, Map<String, dynamic>>> recs;
  const _AllRecs(this.s, this.recs);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Recordings')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          for (final r in recs) s._recRow(r.key, s._niceDate(r.key), r.value),
        ]),
      );
}

/// Flip through every word met so far, by week. Does not change the schedule.
class ReviewScreen extends StatefulWidget {
  final Map<String, List<EngCard>> groups;
  final List<EngWeek> weeks;
  final Speaker speaker;
  const ReviewScreen({super.key, required this.groups, required this.weeks, required this.speaker});
  @override
  State<ReviewScreen> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewScreen> {
  late String _week = widget.groups.keys.first;
  int _i = 0;
  bool _flip = false;

  String _label(String w) {
    final wk = widget.weeks.where((x) => x.week == w);
    final p = parseIso(w);
    final t = wk.isNotEmpty && wk.first.theme.isNotEmpty ? ' · ${wk.first.theme}' : '';
    return 'Week of ${p.day}/${p.month}$t';
  }

  void _go(int d) {
    final n = widget.groups[_week]!.length;
    setState(() {
      _i = (_i + d) % n;
      if (_i < 0) _i += n;
      _flip = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = widget.groups[_week]!;
    final c = cs[_i.clamp(0, cs.length - 1)];
    return Scaffold(
      appBar: AppBar(title: const Text('All words')),
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final w in widget.groups.keys)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    key: Key('rev-week-$w'),
                    onTap: () => setState(() {
                      _week = w;
                      _i = 0;
                      _flip = false;
                    }),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: w == _week ? C.accentSoft : null,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: w == _week ? C.accent : C.line),
                      ),
                      child: Text('${parseIso(w).day}/${parseIso(w).month} (${widget.groups[w]!.length})',
                          style: bodyStyle(size: 13, color: w == _week ? C.accent : C.ink)),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(_label(_week), style: bodyStyle(size: 13, color: C.muted)),
          const SizedBox(height: 10),
          GestureDetector(
            key: const Key('rev-card'),
            onTap: () => setState(() => _flip = !_flip),
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 250) _go(v < 0 ? 1 : -1);
            },
            child: EngCardFace(c, flipped: _flip, speaker: widget.speaker, key: ValueKey('${c.id}-$_flip')),
          ),
          const SizedBox(height: 10),
          Text('${_i + 1} of ${cs.length} · tap to flip, swipe for next',
              key: const Key('rev-pos'),
              textAlign: TextAlign.center,
              style: bodyStyle(size: 12, color: C.muted)),
        ]),
      ),
    );
  }
}


/// Pick the time of each daily reminder, or turn one off. Synced.
class ReminderSettings extends StatefulWidget {
  final Store store;
  final Future<void> Function(List<ReminderSlot>)? onSave;
  const ReminderSettings(this.store, {super.key, this.onSave});
  @override
  State<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends State<ReminderSettings> {
  late List<ReminderSlot> _s = slotsFrom(widget.store.get(engCol, 'settings'));

  Future<void> _save(List<ReminderSlot> s) async {
    setState(() => _s = s);
    unawaited(widget.store.write(engCol, 'settings', slotsDoc(widget.store.get(engCol, 'settings'), s)));
    await (widget.onSave ?? reminders.schedule)(s);
  }

  String _fmt(ReminderSlot x) {
    final h12 = x.h % 12 == 0 ? 12 : x.h % 12;
    return '$h12:${x.m.toString().padLeft(2, '0')} ${x.h < 12 ? 'am' : 'pm'}';
  }

  Future<void> _pick(int i) async {
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay(hour: _s[i].h, minute: _s[i].m));
    if (t == null) return;
    final n = [..._s];
    n[i] = ReminderSlot(t.hour, t.minute, on: true);
    await _save(n);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reminders')),
        body: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            Text('Tap a time to change it. Cairo time.',
                style: bodyStyle(size: 13, color: C.muted)),
            const SizedBox(height: 10),
            for (var i = 0; i < _s.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Glass(
                  child: Row(children: [
                    Expanded(
                      child: InkWell(
                        key: Key('rem-time-$i'),
                        onTap: () => _pick(i),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          alignment: Alignment.centerLeft,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(reminderNames[i], style: bodyStyle(size: 15, w: FontWeight.w600)),
                            Text(_s[i].on ? _fmt(_s[i]) : 'Off',
                                key: Key('rem-label-$i'),
                                style: bodyStyle(size: 14, color: _s[i].on ? C.accent : C.muted)),
                          ]),
                        ),
                      ),
                    ),
                    Switch(
                      key: Key('rem-on-$i'),
                      value: _s[i].on,
                      activeThumbColor: C.accent,
                      onChanged: (v) {
                        final n = [..._s];
                        n[i] = ReminderSlot(_s[i].h, _s[i].m, on: v);
                        _save(n);
                      },
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
