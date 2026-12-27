import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../data/store.dart';
import '../domain/dates.dart';
import '../domain/english.dart';
import 'glass.dart';
import 'theme.dart';

const engCol = 'eng';
const bundledWeeks = ['2026-12-28'];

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

/// Voice notes kept on the phone only (no media in the cloud).
abstract class Voice {
  Future<bool> start(String date);
  Future<int?> stop(); // seconds
  Future<void> cancel();
  Future<void> play(String date);
  Future<void> pause();
  Future<bool> has(String date);
}

class DeviceVoice implements Voice {
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  DateTime? _t0;

  Future<String> _path(String date) async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/english');
    if (!d.existsSync()) d.createSync(recursive: true);
    return '${d.path}/$date.m4a';
  }

  @override
  Future<bool> start(String date) async {
    try {
      if (!await _rec.hasPermission()) return false;
      await _player.stop();
      await _rec.start(const RecordConfig(), path: await _path(date));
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
  Future<void> play(String date) async {
    try {
      await _player.setFilePath(await _path(date));
      await _player.play();
    } catch (_) {}
  }

  @override
  Future<void> pause() async {
    try {
      await _player.pause();
    } catch (_) {}
  }

  @override
  Future<bool> has(String date) async => File(await _path(date)).existsSync();
}

/// Loads the bundled weeks plus any week added later in Supabase (cached).
Future<List<EngWeek>> loadWeeks(Store store) async {
  final byWeek = <String, EngWeek>{};
  for (final w in bundledWeeks) {
    try {
      byWeek[w] = EngWeek.parse(await rootBundle.loadString('assets/english/$w.json'));
    } catch (_) {}
  }
  try {
    final c = await store.getMeta('eng_weeks');
    if (c != null) {
      for (final j in jsonDecode(c) as List) {
        final w = EngWeek.fromJson(j as Map);
        byWeek[w.week] = w;
      }
    }
  } catch (_) {}
  try {
    final rows = await Supabase.instance.client
        .from('eng_week')
        .select('week,data')
        .timeout(const Duration(seconds: 6));
    final keep = <Map>[];
    for (final r in rows) {
      final d = (r['data'] as Map);
      final j = {...d, 'week': '${r['week']}'};
      keep.add(j);
      byWeek['${r['week']}'] = EngWeek.fromJson(j);
    }
    await store.setMeta('eng_weeks', jsonEncode(keep));
  } catch (_) {}
  final out = byWeek.values.toList()..sort((a, b) => a.week.compareTo(b.week));
  return out;
}

class EnglishScreen extends StatefulWidget {
  final Store store;
  final DateTime Function() clock;
  final Speaker? speaker;
  final Voice? voice;
  final Future<List<EngWeek>> Function(Store)? weeks;
  const EnglishScreen(this.store,
      {super.key, DateTime Function()? clock, this.speaker, this.voice, this.weeks})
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
  bool _recording = false;
  bool _holding = false;
  int _recSec = 0;
  Timer? _recT;
  String? _playing;
  final _story = TextEditingController();
  bool _storyLoaded = false;
  Timer? _storySave;

  EngDocs get _eng => widget.store.all(engCol);
  String get _today => iso(widget.clock());

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
    (widget.weeks ?? loadWeeks)(widget.store).then((w) {
      if (!mounted) return;
      _weeks = w;
      _build();
    });
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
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
  Future<void> _recStart() async {
    if (_recording) return;
    _holding = true;
    final ok = await _voice.start(_today);
    if (!ok) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Allow the microphone to record')));
      return;
    }
    setState(() {
      _recording = true;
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
    if (!_recording) return;
    _recT?.cancel();
    final s = await _voice.stop();
    setState(() => _recording = false);
    if (s == null || s < 2) {
      await _voice.cancel();
      return;
    }
    unawaited(widget.store.write(engCol, recDoc(_today),
        {'sec': s, 'at': widget.clock().millisecondsSinceEpoch, 'local': true}));
  }

  Future<void> _togglePlay(String date) async {
    if (_playing == date) {
      await _voice.pause();
      setState(() => _playing = null);
      return;
    }
    setState(() => _playing = date);
    await _voice.play(date);
  }

  // ---------- story ----------
  void _storyChanged(String _) {
    _storySave?.cancel();
    _storySave = Timer(const Duration(milliseconds: 800), () {
      widget.store.write(engCol, storyDoc(mondayOf(_today)),
          {'text': _story.text, 'upd': widget.clock().millisecondsSinceEpoch});
    });
    setState(() {});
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

  String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_weeks == null) return const Center(child: CircularProgressIndicator());
    if (_day != _today) WidgetsBinding.instance.addPostFrameCallback((_) => _build());
    final eng = _eng;
    final today = _today;
    final isFri = widget.clock().weekday == DateTime.friday;
    final storyD = eng[storyDoc(mondayOf(today))];
    if (!_storyLoaded && storyD != null) {
      _story.text = '${storyD['text'] ?? ''}';
      _storyLoaded = true;
    }
    final recs = [
      for (final e in eng.entries)
        if (e.key.startsWith('r_')) MapEntry(e.key.substring(2), e.value)
    ]..sort((a, b) => b.key.compareTo(a.key));
    final st = streak(eng, today);
    final done = eng.containsKey(dayDoc(today));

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
          ]),
          const SizedBox(height: 4),
          Text('$_fresh new · $_review review',
              key: const Key('eng-count'), style: bodyStyle(size: 13, color: C.muted)),
          const SizedBox(height: 12),
          if (_q.isNotEmpty) _cardView(_q.first) else _doneCard(done),
          const SizedBox(height: 18),
          _voiceView(recs),
          if (isFri || (storyD != null && '${storyD['text']}'.isNotEmpty)) ...[
            const SizedBox(height: 18),
            _storyView(today),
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
          child: Container(
            key: ValueKey('${c.id}-$_flip'),
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 300),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: C.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _flip ? C.accent : C.line, width: 1.2),
            ),
            child: _flip ? _back(c) : _front(c),
          ),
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

  Widget _front(EngCard c) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(c.pic, style: const TextStyle(fontSize: 64)),
          const SizedBox(height: 14),
          Text(c.w,
              key: const Key('eng-word'),
              textAlign: TextAlign.center,
              style: headStyle(size: c.idiom ? 26 : 34)),
          const SizedBox(height: 6),
          Text(c.idiom ? 'idiom' : c.pos, style: bodyStyle(size: 14, color: C.muted)),
          const SizedBox(height: 14),
          TextButton(
            key: const Key('eng-say'),
            onPressed: () => _speak.say(c.w),
            child: Text('Listen', style: bodyStyle(size: 15, color: C.accent)),
          ),
        ],
      );

  Widget _back(EngCard c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(c.w, style: headStyle(size: 22))),
            TextButton(
              onPressed: () => _speak.say('${c.w}. ${c.ex}'),
              child: Text('Listen', style: bodyStyle(size: 14, color: C.accent)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(c.def, key: const Key('eng-def'), style: bodyStyle(size: 18, w: FontWeight.w500)),
          const SizedBox(height: 14),
          Text('"${c.ex}"', style: bodyStyle(size: 15, color: C.ink).copyWith(fontStyle: FontStyle.italic)),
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

  Widget _doneCard(bool done) => Glass(
        key: const Key('eng-done'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(done ? 'Cards done for today' : 'No cards today',
              style: bodyStyle(size: 17, w: FontWeight.w600, color: done ? C.good : C.ink)),
          const SizedBox(height: 4),
          Text('Now record your day below.', style: bodyStyle(size: 13, color: C.muted)),
        ]),
      );

  Widget _voiceView(List<MapEntry<String, Map<String, dynamic>>> recs) {
    final has = recs.any((r) => r.key == _today);
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your day in English', style: bodyStyle(size: 15, w: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(has ? 'Recorded today. Hold to record again.' : 'Hold the button and talk for up to 5 minutes.',
            style: bodyStyle(size: 13, color: C.muted)),
        const SizedBox(height: 12),
        GestureDetector(
          key: const Key('eng-mic'),
          onLongPressStart: (_) => _recStart(),
          onLongPressEnd: (_) => _release(),
          onLongPressCancel: () => _holding = false,
          onTap: () => _recording ? _release() : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _recording ? C.accent : C.bg,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: C.accent, width: 1.5),
            ),
            child: Text(
              _recording ? 'Recording  ${_mmss(_recSec)} / 5:00  · release to save' : 'Hold to record',
              style: bodyStyle(size: 15, w: FontWeight.w600, color: _recording ? C.bg : C.accent),
            ),
          ),
        ),
        if (recs.isNotEmpty) const SizedBox(height: 10),
        for (final r in recs.take(7))
          InkWell(
            key: Key('eng-rec-${r.key}'),
            onTap: () => _togglePlay(r.key),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              child: Row(children: [
                Text(_playing == r.key ? 'Pause' : 'Play',
                    style: bodyStyle(size: 14, color: C.accent)),
                const SizedBox(width: 14),
                Expanded(
                    child: Text(_niceDate(r.key), style: bodyStyle(size: 14))),
                Text(_mmss((r.value['sec'] as num?)?.toInt() ?? 0),
                    style: bodyStyle(size: 13, color: C.muted)),
              ]),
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

  Widget _storyView(String today) {
    final words = weekWords(_weeks ?? [], today);
    final used = usedWords(_story.text, words);
    return Glass(
      key: const Key('eng-story'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Friday story', style: bodyStyle(size: 15, w: FontWeight.w600))),
          Text('${used.length} of ${words.length} words', style: bodyStyle(size: 13, color: C.muted)),
        ]),
        const SizedBox(height: 2),
        Text('A short story with this week\'s words. Tap a word to add it.',
            style: bodyStyle(size: 13, color: C.muted)),
        const SizedBox(height: 10),
        TextField(
          key: const Key('eng-story-text'),
          controller: _story,
          onChanged: _storyChanged,
          minLines: 4,
          maxLines: 12,
          style: bodyStyle(size: 15),
          decoration: InputDecoration(
            hintText: 'Once upon a deadline...',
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
              onTap: () => _insert(w),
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
