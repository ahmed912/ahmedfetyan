import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'logic.dart';
import 'native.dart';
import 'theme.dart';

/// Glass card, same as Ninja: radius 14, blur 16, surface 82%, 1px line.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: C.surface.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.line),
        ),
        child: child,
      ),
    ),
  );
}

Widget appIcon(AppInfo a, double size) => ClipRRect(
  borderRadius: BorderRadius.circular(size * 0.28),
  child: a.icon.isEmpty
      ? Container(width: size, height: size, color: C.line)
      : Image.memory(
          a.icon,
          width: size,
          height: size,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              Container(width: size, height: size, color: C.line),
        ),
);

class LockedScreen extends StatelessWidget {
  final int remaining;
  final List<AppInfo> apps;
  final void Function(String) onLaunch;
  const LockedScreen({
    super.key,
    required this.remaining,
    required this.apps,
    required this.onLaunch,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            const Spacer(flex: 2),
            const Text(
              'باقي',
              style: TextStyle(color: C.muted, fontSize: 14, letterSpacing: 1),
            ),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                fmt(remaining),
                style: const TextStyle(
                  fontSize: 60,
                  fontWeight: FontWeight.w200,
                  color: C.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const Spacer(flex: 2),
            if (apps.isNotEmpty)
              Glass(
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 8,
                ),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.05,
                  children: [
                    for (final a in apps)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onLaunch(a.package),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            appIcon(a, 52),
                            const SizedBox(height: 8),
                            Text(
                              a.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: C.ink,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const Spacer(),
            TextButton(
              key: const Key('dial'),
              onPressed: () => Native.dial(),
              child: const Text(
                'اتصال طوارئ',
                style: TextStyle(color: C.muted, fontSize: 13),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );
}

class DoneScreen extends StatelessWidget {
  final VoidCallback onBack;
  const DoneScreen({super.key, required this.onBack});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'الوقت خلص',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w300,
              color: C.ink,
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: 180,
            height: 50,
            child: FilledButton(onPressed: onBack, child: const Text('رجوع')),
          ),
        ],
      ),
    ),
  );
}

/// Simple timer: big readout, minus and plus, presets, optional apps.
class SetupScreen extends StatefulWidget {
  final List<AppInfo>? apps;
  final Future<void> Function(int ms, List<String> pkgs) onStart;
  final VoidCallback onPerms;
  const SetupScreen({
    super.key,
    required this.apps,
    required this.onStart,
    required this.onPerms,
  });
  @override
  State<SetupScreen> createState() => _SetupState();
}

class _SetupState extends State<SetupScreen> {
  int mins = 60;
  List<String> sel = [];
  String? err;
  bool busy = false;

  void _add(int d) => setState(() => mins = (mins + d).clamp(5, 100000));

  String get _label {
    final h = mins ~/ 60, m = mins % 60;
    if (h == 0) return '$m دقيقة';
    if (m == 0) return h == 1 ? 'ساعة' : '$h ساعات';
    return '$h س و $m د';
  }

  Future<void> _go() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.surface,
        content: Text(
          'هيتقفل الموبايل $_label.\nمش هتقدر تلغيه قبل ما الوقت يخلص.',
          style: const TextStyle(height: 1.7, fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('رجوع', style: TextStyle(color: C.muted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('ابدأ'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      busy = true;
      err = null;
    });
    try {
      await widget.onStart(mins * 60000, sel);
    } catch (e) {
      setState(() => err = 'ما بدأش: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _pickApps() async {
    final r = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => AppsScreen(apps: widget.apps, selected: sel),
      ),
    );
    if (r != null) setState(() => sel = r);
  }

  Widget _round(String t, VoidCallback on, Key k) => SizedBox(
    width: 64,
    height: 64,
    child: OutlinedButton(
      key: k,
      onPressed: on,
      style: OutlinedButton.styleFrom(
        shape: const CircleBorder(),
        side: const BorderSide(color: C.line),
        padding: EdgeInsets.zero,
      ),
      child: Text(t, style: const TextStyle(fontSize: 30, color: C.ink)),
    ),
  );

  Widget _preset(String t, int m) {
    final on = mins == m;
    return ChoiceChip(
      label: Text(t),
      selected: on,
      onSelected: (_) => setState(() => mins = m),
      selectedColor: C.accent,
      labelStyle: TextStyle(color: on ? C.bg : C.ink, fontSize: 15),
      backgroundColor: C.surface,
      side: const BorderSide(color: C.line),
      showCheckmark: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = [
      for (final p in sel)
        ...(widget.apps ?? []).where((a) => a.package == p).map((a) => a.label),
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text(
                    'Focus',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onPerms,
                    child: const Text(
                      'الصلاحيات',
                      style: TextStyle(color: C.muted),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              const Text(
                'مدة القفل',
                textAlign: TextAlign.center,
                style: TextStyle(color: C.muted, fontSize: 15),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _round('+', () => _add(5), const Key('plus')),
                  Expanded(
                    child: Text(
                      _label,
                      key: const Key('time'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                  ),
                  _round('−', () => _add(-5), const Key('minus')),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _preset('25 د', 25),
                  _preset('ساعة', 60),
                  _preset('2 س', 120),
                  _preset('4 س', 240),
                  _preset('8 س', 480),
                ],
              ),
              const Spacer(),
              Glass(
                padding: EdgeInsets.zero,
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    key: const Key('apps'),
                    onTap: _pickApps,
                    title: Text(
                      sel.isEmpty
                          ? 'التطبيقات المسموحة'
                          : 'التطبيقات المسموحة (${sel.length} من 6)',
                    ),
                    subtitle: Text(
                      sel.isEmpty
                          ? 'اختياري. التليفون والطوارئ شغالين دايمًا.'
                          : names.join('، '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: C.muted),
                    ),
                    trailing: const Icon(Icons.chevron_left, color: C.muted),
                  ),
                ),
              ),
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    err!,
                    style: const TextStyle(color: Color(0xFFFF6B6B)),
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(
                height: 58,
                child: FilledButton(
                  key: const Key('start'),
                  onPressed: busy ? null : _go,
                  style: FilledButton.styleFrom(
                    backgroundColor: C.accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'ابدأ القفل',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: C.bg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plain list with checkboxes, max 6.
class AppsScreen extends StatefulWidget {
  final List<AppInfo>? apps;
  final List<String> selected;
  const AppsScreen({super.key, required this.apps, required this.selected});
  @override
  State<AppsScreen> createState() => _AppsState();
}

class _AppsState extends State<AppsScreen> {
  late List<String> sel = [...widget.selected];
  String q = '';

  @override
  Widget build(BuildContext context) {
    final all = widget.apps;
    final list = (all ?? [])
        .where((a) => a.label.toLowerCase().contains(q.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        title: Text('اختار لحد 6  (${sel.length}/6)'),
        actions: [
          TextButton(
            key: const Key('done'),
            onPressed: () => Navigator.pop(context, sel),
            child: const Text('تم', style: TextStyle(fontSize: 17)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                hintText: 'بحث',
                filled: true,
                fillColor: C.surface,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: all == null
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                ? const Center(
                    child: Text(
                      'مفيش تطبيقات',
                      style: TextStyle(color: C.muted),
                    ),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final a = list[i];
                      final on = sel.contains(a.package);
                      return CheckboxListTile(
                        value: on,
                        onChanged: (!on && sel.length >= maxApps)
                            ? null
                            : (_) => setState(
                                () => sel = toggleApp(sel, a.package),
                              ),
                        secondary: appIcon(a, 40),
                        title: Text(a.label),
                        activeColor: C.accent,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// One button per permission. Required ones gate the start.
class PermsScreen extends StatelessWidget {
  static const required = ['usage', 'overlay'];
  static const items = [
    [
      'usage',
      'الوصول للاستخدام',
      'ضروري: عشان يعرف التطبيق المفتوح ويقفل الباقي.',
    ],
    ['overlay', 'الظهور فوق التطبيقات', 'ضروري: عشان يرجّع شاشة القفل.'],
    ['notifications', 'الإشعارات', 'عشان العداد يفضل ظاهر.'],
    ['battery', 'تجاهل توفير البطارية', 'عشان الموبايل ما يوقفش القفل.'],
    ['alarms', 'المنبهات الدقيقة', 'عشان القفل يخلص في ميعاده.'],
  ];
  final Map status;
  final VoidCallback onDone;
  const PermsScreen({super.key, required this.status, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final ready = required.every((k) => status[k] == true);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'الصلاحيات',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'دوس "اسمح" جنب كل واحدة، وفعّلها في الصفحة اللي هتفتح، وارجع.',
              style: TextStyle(color: C.muted, height: 1.5),
            ),
            const SizedBox(height: 20),
            for (final i in items) ...[
              Glass(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i[1], style: const TextStyle(fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(
                            i[2],
                            style: const TextStyle(
                              color: C.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    status[i[0]] == true
                        ? const Text(
                            'تم ✓',
                            style: TextStyle(
                              color: Color(0xFF51CF66),
                              fontSize: 15,
                            ),
                          )
                        : FilledButton(
                            key: Key('perm_${i[0]}'),
                            onPressed: () => Native.requestFallback(i[0]),
                            child: const Text('اسمح'),
                          ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 54,
              child: FilledButton(
                key: const Key('perms_done'),
                onPressed: ready ? onDone : null,
                style: FilledButton.styleFrom(
                  backgroundColor: C.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  ready ? 'كمّل' : 'فعّل الضروري الأول',
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
