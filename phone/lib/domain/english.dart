import 'dart:convert';
import 'dates.dart';

/// One word or idiom card.
class EngCard {
  final String id; // <week>_<day>_<i>, idiom i = 'i'
  final String week; // Monday, yyyy-mm-dd
  final int day; // 0..6 from Monday
  final String w, pos, def, ex, syn, use, pic;
  final bool idiom;
  EngCard(this.id, this.week, this.day, this.w, this.pos, this.def, this.ex,
      this.syn, this.use, this.pic, this.idiom);

  /// Date this card is first shown.
  String get date => addDays(week, day);
}

/// A week of content: 7 days x (7 words + 1 idiom).
class EngShadow {
  final String url, title, channel;
  final int start;
  EngShadow(this.url, this.title, this.channel, this.start);
}

class EngWeek {
  final String week;
  final String theme, prompt;
  final List<EngCard> cards;
  final List<String> dayTitles;
  final List<EngShadow?> shadows;
  EngWeek(this.week, this.cards,
      {this.theme = '', this.prompt = '', this.dayTitles = const [], this.shadows = const []});

  String dayTitle(int d) => d < dayTitles.length ? dayTitles[d] : '';
  EngShadow? shadow(int d) => d < shadows.length ? shadows[d] : null;

  factory EngWeek.fromJson(Map j) {
    final week = j['week'] as String;
    final out = <EngCard>[];
    final days = j['days'] as List;
    final titles = <String>[];
    final shadows = <EngShadow?>[];
    for (var d = 0; d < days.length; d++) {
      final day = (days[d] as Map);
      titles.add('${day['title'] ?? ''}');
      final sh = day['shadow'] as Map?;
      final url = '${sh?['url'] ?? ''}';
      shadows.add(url.startsWith('https://')
          ? EngShadow(url, '${sh!['title'] ?? ''}', '${sh['channel'] ?? ''}',
              (sh['start'] as num?)?.toInt() ?? 0)
          : null);
      final ws = day['words'] as List? ?? [];
      for (var i = 0; i < ws.length; i++) {
        final w = ws[i] as Map;
        out.add(EngCard('${week}_${d}_$i', week, d, '${w['w']}', '${w['pos'] ?? ''}', '${w['def'] ?? ''}',
            '${w['ex'] ?? ''}', '${w['syn'] ?? ''}', '${w['use'] ?? ''}', '${w['pic'] ?? ''}', false));
      }
      final idm = day['idiom'] as Map?;
      if (idm != null) {
        out.add(EngCard('${week}_${d}_i', week, d, '${idm['w']}', 'idiom', '${idm['def'] ?? ''}',
            '${idm['ex'] ?? ''}', '${idm['syn'] ?? ''}', '${idm['use'] ?? ''}', '${idm['pic'] ?? ''}', true));
      }
    }
    return EngWeek(week, out,
        theme: '${j['theme'] ?? ''}', prompt: '${j['prompt'] ?? ''}', dayTitles: titles, shadows: shadows);
  }

  static EngWeek parse(String s) => EngWeek.fromJson(jsonDecode(s) as Map);
}

typedef EngDocs = Map<String, Map<String, dynamic>>;

/// Leitner gaps in days for box 1..5.
const engGaps = [1, 3, 7, 14, 30];

/// Most review cards in one session, so a day stays about 10 minutes.
const engReviewCap = 15;

String cardDoc(String id) => 'c_$id';
String dayDoc(String date) => 'd_$date';
String storyDoc(String week) => 's_$week';
String recDoc(String key) => 'r_$key';
String storyRecKey(String week) => 'story_$week';
String shadowDoc(String date) => 'sh_$date';

/// The week holding [d], if loaded.
EngWeek? weekOf(List<EngWeek> weeks, String d) {
  final m = mondayOf(d);
  for (final w in weeks) {
    if (w.week == m) return w;
  }
  return null;
}

/// Cards already met (have progress), grouped by week, newest week first.
Map<String, List<EngCard>> learned(List<EngWeek> weeks, EngDocs eng) {
  final out = <String, List<EngCard>>{};
  for (final w in weeks.reversed) {
    final cs = [for (final c in w.cards) if (eng.containsKey(cardDoc(c.id))) c];
    if (cs.isNotEmpty) out[w.week] = cs;
  }
  return out;
}

Map<String, dynamic>? progressOf(EngDocs eng, String id) => eng[cardDoc(id)];

/// Today's queue: today's new cards first, then due reviews and
/// missed earlier cards, capped at [engReviewCap].
class EngQueue {
  final List<EngCard> fresh;
  final List<EngCard> review;
  EngQueue(this.fresh, this.review);
  List<EngCard> get all => [...fresh, ...review];
}

EngQueue queueFor(List<EngWeek> weeks, EngDocs eng, String today) {
  final fresh = <EngCard>[];
  final due = <EngCard>[];
  final missed = <EngCard>[];
  for (final wk in weeks) {
    for (final c in wk.cards) {
      final p = progressOf(eng, c.id);
      final d = c.date;
      if (d.compareTo(today) > 0) continue;
      if (p == null) {
        (d == today ? fresh : missed).add(c);
      } else if ((p['due'] as String? ?? today).compareTo(today) <= 0) {
        due.add(c);
      }
    }
  }
  due.sort((a, b) => (progressOf(eng, a.id)!['due'] as String)
      .compareTo(progressOf(eng, b.id)!['due'] as String));
  missed.sort((a, b) => b.date.compareTo(a.date)); // newest missed first
  final review = [...due, ...missed].take(engReviewCap).toList();
  return EngQueue(fresh, review);
}

/// New progress doc after an answer.
Map<String, dynamic> answer(Map<String, dynamic>? p, bool got, String today) {
  final box = (p?['box'] as num?)?.toInt() ?? 0;
  final nb = got ? (box + 1).clamp(1, engGaps.length) : 0;
  return {
    'box': nb,
    'due': got ? addDays(today, engGaps[nb - 1]) : today,
    'seen': today,
    'n': ((p?['n'] as num?)?.toInt() ?? 0) + 1,
  };
}

/// Days in a row studied, ending today or yesterday.
int streak(EngDocs eng, String today) {
  var d = eng.containsKey(dayDoc(today)) ? today : addDays(today, -1);
  var n = 0;
  while (eng.containsKey(dayDoc(d))) {
    n++;
    d = addDays(d, -1);
  }
  return n;
}

/// Monday of the week holding [d].
String mondayOf(String d) {
  final wd = parseIso(d).weekday; // 1 = Monday
  return addDays(d, -(wd - 1));
}

/// Words of the week (no idioms), for the Friday story chips.
List<String> weekWords(List<EngWeek> weeks, String d) {
  final m = mondayOf(d);
  for (final w in weeks) {
    if (w.week == m) return [for (final c in w.cards) if (!c.idiom) c.w];
  }
  return [];
}

/// Which chips appear in the story text (case-insensitive, whole word).
Set<String> usedWords(String text, List<String> words) {
  final t = text.toLowerCase();
  return {
    for (final w in words)
      if (RegExp('(^|[^a-z])${RegExp.escape(w.toLowerCase())}([^a-z]|\$)').hasMatch(t)) w
  };
}
