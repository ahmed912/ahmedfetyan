import 'dates.dart';

typedef DietDocs = Map<String, Map<String, dynamic>>;

const normalKeys = ['breakfast', 'lunch', 'dinner'];
const fastKeys = ['suhoor', 'iftar'];

String mealId(String date) => 'm_$date';

/// Fasting by default on Monday and Thursday unless the doc says otherwise.
bool isFast(DietDocs diet, String date) {
  final f = diet[mealId(date)]?['fast'];
  if (f is bool) return f;
  final wd = parseIso(date).weekday;
  return wd == DateTime.monday || wd == DateTime.thursday;
}

List<String> keysFor(bool fast) => fast ? fastKeys : normalKeys;

Map<String, dynamic> mealsOf(DietDocs diet, String date) {
  final m = diet[mealId(date)]?['meals'];
  return m is Map ? m.cast<String, dynamic>() : <String, dynamic>{};
}

Map<String, dynamic>? mealOf(DietDocs diet, String date, String key) {
  final m = mealsOf(diet, date)[key];
  return m is Map ? m.cast<String, dynamic>() : null;
}

Map<String, dynamic> withFast(DietDocs diet, String date, bool fast) => {
      ...(diet[mealId(date)] ?? {}),
      'fast': fast,
      'meals': mealsOf(diet, date),
    };

Map<String, dynamic> withMeal(
    DietDocs diet, String date, String key, Map<String, dynamic> meal) {
  final fast = isFast(diet, date);
  return {
    ...(diet[mealId(date)] ?? {}),
    'fast': fast,
    'meals': {...mealsOf(diet, date), key: meal},
  };
}

/// One gym visit for the report.
class GymVisit {
  final String title;
  final int done, planned;
  const GymVisit(this.title, this.done, this.planned);
}

class DietReport {
  final int days, logged, expected, fastDays;
  final List<String> dates; // newest first: days with a meal or a gym visit
  final Map<String, List<GymVisit>> gym; // date -> visits in range
  final double? wFrom, wTo; // body weight at start and end of range
  const DietReport(this.days, this.logged, this.expected, this.fastDays, this.dates,
      {this.gym = const {}, this.wFrom, this.wTo});
  int get percent => expected == 0 ? 0 : (logged * 100 / expected).round();
  int get gymDays => gym.length;
  int get gymSets => gym.values.fold(0, (a, v) => a + v.fold(0, (b, x) => b + x.done));
}

/// Days from [from] to [today] (inclusive). Logged meals count only for the
/// keys of that day's mode. [gym] is every visit by date; [weights] is
/// [date, kg] ascending.
DietReport report(DietDocs diet, String from, String today,
    {Map<String, List<GymVisit>> gym = const {},
    List<MapEntry<String, double>> weights = const []}) {
  var days = 0, logged = 0, expected = 0, fastDays = 0;
  final dates = <String>[];
  final g = <String, List<GymVisit>>{};
  for (var d = today; d.compareTo(from) >= 0; d = addDays(d, -1)) {
    final fast = isFast(diet, d);
    final keys = keysFor(fast);
    expected += keys.length;
    if (fast) fastDays++;
    final n = keys.where((k) => mealOf(diet, d, k) != null).length;
    logged += n;
    if (n > 0) days++;
    final v = gym[d];
    if (v != null && v.isNotEmpty) g[d] = v;
    if (n > 0 || g.containsKey(d)) dates.add(d);
  }
  double? wFrom, wTo;
  for (final e in weights) {
    if (e.key.compareTo(today) > 0) break;
    if (e.key.compareTo(from) < 0) {
      wFrom = e.value;
      continue;
    }
    wFrom ??= e.value;
    wTo = e.value;
  }
  return DietReport(days, logged, expected, fastDays, dates,
      gym: g, wFrom: wFrom, wTo: wTo ?? wFrom);
}

/// Daily habits: one plain check each, docs col habits, id `h_<date>`.
const habitKeys = ['fajr', 'craft', 'biz', 'market'];
const habitLabels = <String, String>{
  'fajr': 'صحيت للفجر',
  'craft': 'قريت ١٥ صفحة craft + تمرين واحد',
  'biz': 'قريت ١٥ صفحة business',
  'market': 'خطوة سوق واحدة (رسالة أو بوست)',
};
String habitId(String date) => 'h_$date';
bool habitDone(DietDocs habits, String date, String k) =>
    habits[habitId(date)]?[k] == true;

class HabitStat {
  final int done, days, streak, best;
  const HabitStat(this.done, this.days, this.streak, this.best);
  int get percent => days == 0 ? 0 : (done * 100 / days).round();
}

/// Per habit for [from]..[to]: days done, current streak (ending [to], or the
/// day before if [to] is not ticked yet), best streak in the range.
Map<String, HabitStat> habitStats(DietDocs habits, String from, String to) {
  final out = <String, HabitStat>{};
  for (final k in habitKeys) {
    var done = 0, days = 0, run = 0, best = 0;
    for (var d = from; d.compareTo(to) <= 0; d = addDays(d, 1)) {
      days++;
      if (habitDone(habits, d, k)) {
        done++;
        run++;
        if (run > best) best = run;
      } else {
        run = 0;
      }
    }
    var streak = 0;
    var d = habitDone(habits, to, k) ? to : addDays(to, -1);
    while (habitDone(habits, d, k)) {
      streak++;
      d = addDays(d, -1);
    }
    out[k] = HabitStat(done, days, streak, best);
  }
  return out;
}

class MealPlan {
  final String title;
  final List<String> lines;
  final String? muted;
  const MealPlan(this.title, this.lines, [this.muted]);
}

const plans = <String, MealPlan>{
  'breakfast': MealPlan('الفطار · بعد الفجر', [
    '٣ بيضات مسلوقين',
    '٢٠٠ جرام بطاطا مسلوقة',
    'فاكهة واحدة',
  ], 'بدل البطاطا: ٥٠ جرام شوفان · بدل البيض: ١٧٠ جرام قريش · لو جعان: ٢٠ جرام سوداني'),
  'lunch': MealPlan('الغدا · ١ الضهر · طبق واحد', [
    '١. ٢٠٠ جرام فراخ نيّة، ٧٠ جرام رز ني، سلطة ومعلقة زيت زيتون',
    '٢. ٢٠٠ جرام فراخ نيّة، ٨٠ جرام مكرونة نيّة بالصلصة، سلطة',
    '٣. ٣٠٠ جرام لحمة مطبوخة، ٥٠ جرام رز ني، سلطة (يومين في الأسبوع)',
  ], 'بدل الرز: ٢٥٠ جرام بطاطا أو رغيف بلدي · بدل الفراخ: ٤ بيضات و١٠٠ جرام قريش · يوم المحشي: ١٢ لـ ١٦ صابع وسلطة'),
  'dinner': MealPlan('العشا · بعد الجيم', [
    '٣ بيضات',
    '٢٠٠ جرام قريش',
    'خضار أو سلطة',
    '١٥٠ جرام بطاطا (يوم الجيم بس)',
  ], 'يوم الراحة: من غير بطاطا ومشي ٣٠ لـ ٤٥ دقيقة · يوم لحمة أو محشي: ٣ بيضات وخضار بس'),
  'suhoor': MealPlan('السحور · قبل الفجر', [
    '٣ بيضات',
    '٢٠٠ جرام بطاطا أو ٥٠ جرام شوفان',
    '١٠٠ جرام قريش وخيار',
    'مية كتير',
  ]),
  'iftar': MealPlan('الفطار · المغرب مع الأسرة', [
    'تمرتين ومية وشوربة',
    'طبق واحد: ٣٠٠ جرام لحمة مطبوخة و٥٠ جرام رز ني، أو ١٢ لـ ١٦ صابع محشي، أو ٢٠٠ جرام فراخ نيّة و٨٠ جرام مكرونة نيّة',
    'سلطة كبيرة، وفاكهة في الآخر',
  ], 'من غير زيت سلطة ولا سوداني ولا سمنة زيادة · جيم: راحة أو الساعة ٨ بالليل'),
};
