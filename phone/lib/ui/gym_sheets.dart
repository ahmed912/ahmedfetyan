import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../domain/dates.dart';
import '../domain/gym.dart';
import 'sheet.dart';
import 'theme.dart';
import 'toast.dart';

Future<void> _open(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

Widget _link(String text, String url) => InkWell(
      onTap: () => _open(url),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(text,
            style: bodyStyle(size: 14, color: C.accent)
                .copyWith(decoration: TextDecoration.underline)),
      ),
    );

/// Hold on a row: details and the 3 alternatives.
Future<void> showExerciseSheet(BuildContext context,
    {required Docs gym,
    required GymProgram program,
    required int idx,
    required int slot,
    required WriteFn write}) {
  final sl = program.sl(idx)![slot] as Map;
  final exs = (sl['ex'] as List).cast<Map>();
  final cur = altIdx(gym, idx, slot).clamp(0, exs.length - 1);
  final e = exs[cur].cast<String, dynamic>();
  final musc = program.musc['${sl['m']}'] ?? '${sl['m']}';
  return showGlassSheet<void>(context, rtl: true, builder: (ctx) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${e['ar']}', style: headStyle(size: 20)),
          const SizedBox(height: 4),
          Text('العضلة: $musc · ${sl['s']} × ${sl['r']}',
              style: bodyStyle(size: 13, color: C.muted)),
          if ((e['cue'] as String?)?.isNotEmpty ?? false) ...[
            const SizedBox(height: 8),
            Text('${e['cue']}', style: bodyStyle(size: 14)),
          ],
          Row(children: [
            _link('صور الحركة', gymImgUrl('${e['en']}')),
            _link('فيديو', gymVidUrl('${e['en']}')),
          ]),
          const Divider(color: C.line),
          for (var j = 0; j < exs.length; j++)
            InkWell(
              key: Key('alt-$j'),
              onTap: () {
                chooseAlt(gym, idx, slot, j, write);
                Navigator.pop(ctx);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: j == cur ? C.accent : C.line),
                  color: j == cur ? C.accentSoft : null,
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${exs[j]['ar']}${j == 0 ? ' (الأساسي)' : ''}',
                            style: bodyStyle(size: 15, w: FontWeight.w500)),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text('${exs[j]['en']}',
                              style: bodyStyle(size: 12, color: C.muted)),
                        ),
                      ],
                    ),
                  ),
                  if (j == cur)
                    Text('مختار', style: bodyStyle(size: 12, color: C.accent)),
                ]),
              ),
            ),
        ],
      ),
    );
  });
}

Future<void> showGoalSheet(BuildContext context,
    {required Docs gym, required WriteFn write}) {
  final g = goalOf(gym);
  final pc = TextEditingController(
      text: g['proteinT'] is num ? '${(g['proteinT'] as num).toInt()}' : '');
  final kc = TextEditingController(
      text: g['kcalT'] is num ? '${(g['kcalT'] as num).toInt()}' : '');
  return showGlassSheet<void>(context, rtl: true, builder: (ctx) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('هدف الأكل اليومي', style: headStyle(size: 18)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('goal-protein'),
          controller: pc,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'بروتين (جرام)'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('goal-kcal'),
          controller: kc,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'سعرات'),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () {
            int? n(String s) {
              final v = int.tryParse(s.trim());
              return v != null && v > 0 ? v : null;
            }

            saveGoal(gym, n(pc.text), n(kc.text), write);
            Navigator.pop(ctx);
            toast('اتحفظ');
          },
          child: Text('احفظ', style: bodyStyle(color: C.bg, w: FontWeight.w600)),
        ),
      ],
    );
  });
}

Future<void> showWeightSheet(BuildContext context,
    {required Docs gym, required DateTime now, required WriteFn write}) {
  final today = iso(now);
  var kg = defaultKg(gym, today);
  var date = today;
  final tc = TextEditingController(text: kgTxt(kg));
  return showGlassSheet<void>(context, rtl: true, builder: (ctx) {
    return StatefulBuilder(builder: (ctx, set) {
      void bump(double d) {
        kg = roundKg(kg + d);
        tc.text = kgTxt(kg);
        set(() {});
      }

      Widget step(String t, double d) => Expanded(
            child: InkWell(
              onTap: () => bump(d),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.line),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(t, style: bodyStyle(size: 16)),
                ),
              ),
            ),
          );

      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('الوزن', style: headStyle(size: 18)),
            const SizedBox(height: 12),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                step('−1', -1),
                step('−.1', -0.1),
                step('+.1', 0.1),
                step('+1', 1),
              ]),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('kg-field'),
              controller: tc,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'كجم'),
              onChanged: (v) {
                final p = double.tryParse(v.trim());
                if (p != null) kg = p;
              },
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () async {
                final p = parseIso(date);
                final d = await showDatePicker(
                  context: ctx,
                  initialDate: DateTime(p.year, p.month, p.day),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(now.year, now.month, now.day),
                );
                if (d != null) {
                  date = iso(d);
                  final ex = weights(gym).where((e) => e.key == date);
                  if (ex.isNotEmpty) {
                    kg = ex.first.value;
                    tc.text = kgTxt(kg);
                  }
                  set(() {});
                }
              },
              child: Container(
                height: 48,
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.line),
                ),
                child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(date, style: bodyStyle())),
              ),
            ),
            const SizedBox(height: 8),
            Text('أحسن وقت: الصبح بعد الحمام وقبل الأكل، كل يوم بنفس الطريقة.',
                style: bodyStyle(size: 12, color: C.muted)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                final v = roundKg(double.tryParse(tc.text.trim()) ?? kg);
                saveWeight(date, v, now.millisecondsSinceEpoch, write);
                Navigator.pop(ctx);
                toast('اتسجّل ${kgTxt(v)} كجم');
              },
              child: Text('احفظ الوزن',
                  style: bodyStyle(color: C.bg, w: FontWeight.w600)),
            ),
          ],
        ),
      );
    });
  });
}
