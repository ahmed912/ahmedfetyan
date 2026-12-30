import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:phone/data/db.dart';
import 'package:phone/data/reminders.dart';
import 'package:phone/data/store.dart';
import 'package:phone/domain/english.dart';
import 'package:phone/ui/english_screen.dart';
import 'package:phone/ui/theme.dart';

class FakeSpeaker implements Speaker {
  final said = <String>[];
  @override
  Future<void> say(String t) async => said.add(t);
}

class FakeVoice implements Voice {
  final Duration delay;
  FakeVoice({this.delay = Duration.zero});
  int starts = 0, stops = 0;
  @override
  Future<bool> start(String d) async {
    starts++;
    await Future<void>.delayed(delay);
    return true;
  }

  @override
  Future<int?> stop() async {
    stops++;
    return 42;
  }
  final uploads = <String>[];
  bool online = true;
  @override
  Future<void> cancel() async {}
  @override
  Future<bool> upload(String k) async {
    if (!online) return false;
    uploads.add(k);
    return true;
  }

  @override
  Future<void> play(String d) async {}
  @override
  Future<void> pause() async {}
}

void main() {
  sqfliteFfiInit();
  final wk = EngWeek.parse(File('assets/english/2026-12-28.json').readAsStringSync());

  test('week 1: 7 days, 7 words and 1 idiom each, all fields filled', () {
    expect(wk.cards.length, 56);
    expect(wk.cards.where((c) => c.idiom).length, 7);
    for (final c in wk.cards) {
      for (final f in [c.w, c.def, c.ex, c.use, c.pic]) {
        expect(f.isNotEmpty, true, reason: c.id);
      }
      expect(c.def.contains('—'), false);
      expect(c.ex.contains('—'), false);
    }
    expect(wk.cards.first.date, '2026-12-28');
    expect(wk.theme, 'First call with a new Gulf client');
    expect(wk.prompt.isNotEmpty, true);
    for (var d = 0; d < 7; d++) {
      expect(wk.shadow(d)!.url.startsWith('https://www.youtube.com/watch?v='), true);
      expect(wk.dayTitle(d).isNotEmpty, true);
      final phrases = wk.cards.where((c) => c.day == d && c.pos == 'phrase').length;
      expect(phrases, inInclusiveRange(3, 4), reason: 'day $d');
    }
    for (final easy in ['book', 'read', 'meeting', 'email']) {
      expect(wk.cards.any((c) => c.w == easy), false);
    }
    expect(wk.cards.last.date, '2027-01-03');
  });

  test('queue: today new first, reviews capped, Leitner gaps', () {
    final EngDocs eng = {};
    var q = queueFor([wk], eng, '2026-12-28');
    expect(q.fresh.length, 8);
    expect(q.review, isEmpty);
    final p = answer(null, true, '2026-12-28');
    expect(p['box'], 1);
    expect(p['due'], '2026-12-29');
    final p2 = answer(p, true, '2026-12-29');
    expect(p2['due'], '2027-01-01');
    final p3 = answer(p2, false, '2027-01-01');
    expect(p3['box'], 0);
    expect(p3['due'], '2027-01-01');
    // skip 4 days: missed cards come back as review, capped at 15
    q = queueFor([wk], eng, '2027-01-01');
    expect(q.fresh.length, 8);
    expect(q.review.length, engReviewCap);
  });

  test('streak and story words', () {
    final EngDocs eng = {dayDoc('2026-12-28'): {}, dayDoc('2026-12-29'): {}};
    expect(streak(eng, '2026-12-29'), 2);
    expect(streak(eng, '2026-12-30'), 2);
    expect(streak(eng, '2026-12-31'), 0);
    final ws = weekWords([wk], '2027-01-01');
    expect(ws.length, 49);
    expect(usedWords('To be honest, the Scope grew. Scoped.', ws), {'to be honest', 'scope'});
  });

  testWidgets('flip, got it, again, record, Friday story', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
    });
    final sp = FakeSpeaker();
    final v = FakeVoice();
    final now = DateTime(2027, 1, 1, 21); // Friday
    final opened = <String>[];
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
          body: EnglishScreen(s,
              clock: () => now, speaker: sp, voice: v, weeks: (_) async => [wk],
              open: (u) async => opened.add(u))),
    ));
    await t.pumpAndSettle();
    expect(find.text('This week: First call with a new Gulf client · Price and agreement'), findsOneWidget);
    await t.tap(find.byKey(const Key('eng-shadow-open')));
    expect(opened.single, wk.shadow(4)!.url);
    await t.tap(find.byKey(const Key('eng-shadow-done')));
    await t.pump();
    expect(find.text('Done ✓'), findsOneWidget);
    expect(find.text('8 new · 15 review'), findsOneWidget);
    final first = (t.widget(find.byKey(const Key('eng-word'))) as Text).data!;
    expect(first, wk.cards.firstWhere((c) => c.date == '2027-01-01').w);
    await t.tap(find.byKey(const Key('eng-say')));
    expect(sp.said, [first]);
    expect(find.byKey(const Key('eng-got')), findsNothing);
    await t.tap(find.byKey(const Key('eng-card')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('eng-def')), findsOneWidget);
    await t.tap(find.byKey(const Key('eng-got')));
    await t.pumpAndSettle();
    final c0 = wk.cards.firstWhere((c) => c.date == '2027-01-01');
    expect(s.get(engCol, cardDoc(c0.id))!['box'], 1);
    // Again keeps the card in the queue
    final second = (t.widget(find.byKey(const Key('eng-word'))) as Text).data!;
    await t.tap(find.byKey(const Key('eng-card')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('eng-again')));
    await t.pumpAndSettle();
    expect(find.text('Tap the card to flip · 22 left'), findsOneWidget);
    expect(second, isNot(first));
    // record
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('eng-mic'))));
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(seconds: 3));
    await g.up();
    await t.pumpAndSettle();
    expect(v.starts, 1);
    expect(s.get(engCol, recDoc('2027-01-01'))!['sec'], 42);
    expect(s.get(engCol, recDoc('2027-01-01'))!['cloud'], true);
    expect(v.uploads, ['2027-01-01']);
    expect(find.text('Today'), findsOneWidget);
    // Friday story
    expect(find.byKey(const Key('eng-story')), findsOneWidget);
    expect(find.byKey(const Key('eng-prompt')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('eng-chip-scope')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('eng-chip-scope')));
    await t.pump();
    expect(find.text('scope ✓'), findsOneWidget);
    expect(find.text('1 of 49 words'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(s.get(engCol, storyDoc('2026-12-28'))!['text'], 'scope ');
    // Say it: record the story and tick words by hand
    await t.ensureVisible(find.byKey(const Key('eng-say-it')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('eng-say-it')));
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('eng-chip-buy-in')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('eng-chip-buy-in')));
    await t.pump();
    expect(s.get(engCol, storyDoc('2026-12-28'))!['ticked'], ['buy-in']);
    await t.ensureVisible(find.byKey(const Key('eng-story-mic')));
    final g2 = await t.startGesture(t.getCenter(find.byKey(const Key('eng-story-mic'))));
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(seconds: 3));
    await g2.up();
    await t.pumpAndSettle();
    expect(v.uploads.last, 'story_2026-12-28');
    expect(find.text('Your story'), findsOneWidget);
    // review all words
    await t.scrollUntilVisible(find.byKey(const Key('eng-review-all')), -300);
    await t.tap(find.byKey(const Key('eng-review-all')));
    await t.pumpAndSettle();
    expect(find.text('1 of 2 · tap to flip, swipe for next'), findsOneWidget);
    await t.fling(find.byKey(const Key('rev-card')), const Offset(-400, 0), 1500);
    await t.pumpAndSettle();
    expect(find.text('2 of 2 · tap to flip, swipe for next'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  });

  testWidgets('release before the mic is ready still stops and saves', (t) async {
    t.view.physicalSize = const Size(900, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
    });
    final v = FakeVoice(delay: const Duration(seconds: 3));
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
          body: EnglishScreen(s,
              clock: () => DateTime(2026, 12, 28, 21), speaker: FakeSpeaker(), voice: v,
              weeks: (_) async => [wk])),
    ));
    await t.pumpAndSettle();
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('eng-mic'))));
    await t.pump(const Duration(milliseconds: 800));
    await g.up();
    await t.pump(const Duration(seconds: 4));
    expect(v.stops, 1);
    expect(find.textContaining('Recording'), findsNothing);
    expect(s.get(engCol, recDoc('2026-12-28'))!['sec'], 42);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  });

  test('offline recordings are marked and old weeks never drop', () {
    final w2 = EngWeek.fromJson({'week': '2027-01-04', 'days': []});
    final EngDocs eng = {cardDoc(wk.cards.first.id): answer(null, true, '2026-12-28')};
    final q = queueFor([wk, w2], eng, '2027-01-20');
    expect(q.review.any((c) => c.id == wk.cards.first.id), true);
    expect(learned([wk, w2], eng).keys, ['2026-12-28']);
  });

  testWidgets('Sunday before week 1 says cards come tomorrow', (t) async {
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
    });
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
          body: EnglishScreen(s,
              clock: () => DateTime(2026, 12, 27, 21), speaker: FakeSpeaker(), voice: FakeVoice(),
              weeks: (_) async => [wk])),
    ));
    await t.pumpAndSettle();
    expect(find.text('Your first cards come tomorrow'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('review reminder opens All words, record reminder scrolls to the mic', (t) async {
    t.view.physicalSize = const Size(900, 1000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
      await s.write(engCol, cardDoc(wk.cards.first.id), answer(null, true, '2026-12-28'));
    });
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
          body: EnglishScreen(s,
              clock: () => DateTime(2026, 12, 29, 17), speaker: FakeSpeaker(), voice: FakeVoice(),
              weeks: (_) async => [wk])),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('eng-mic')).hitTestable(), findsNothing);
    engIntent.value = 'eng_record';
    await t.pumpAndSettle();
    expect(find.byKey(const Key('eng-mic')).hitTestable(), findsOneWidget);
    engIntent.value = 'eng_review';
    await t.pumpAndSettle();
    expect(find.text('All words'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('reminder settings: turn one off, saved and rescheduled', (t) async {
    late Store s;
    await t.runAsync(() async {
      final db = await openPhoneDb(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
      s = Store(db, uid: () => 'u');
      await s.load();
    });
    final saved = <List<ReminderSlot>>[];
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
          body: EnglishScreen(s,
              clock: () => DateTime(2026, 12, 30, 10), speaker: FakeSpeaker(), voice: FakeVoice(),
              weeks: (_) async => [wk], onReminders: (x) async => saved.add(x))),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('eng-reminders')));
    await t.pumpAndSettle();
    expect(find.text('12:30 pm'), findsOneWidget);
    expect(find.text('5:00 pm'), findsOneWidget);
    expect(find.text('8:00 pm'), findsOneWidget);
    await t.tap(find.byKey(const Key('rem-on-2')));
    await t.pumpAndSettle();
    expect(find.text('Off'), findsOneWidget);
    expect(saved.last[2].on, false);
    expect((s.get(engCol, 'settings')!['reminders'] as List)[2]['on'], false);
    expect(slotsFrom(s.get(engCol, 'settings'))[0].h, 12);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  });
}
