import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'logic.dart';
import 'native.dart';
import 'theme.dart';

/// Glass card, same as Ninja: radius 14, blur 16, surface 82%, 1px line.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(14)});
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
          : Image.memory(a.icon, width: size, height: size, gaplessPlayback: true,
              errorBuilder: (_, _, _) => Container(width: size, height: size, color: C.line)),
    );

class LockedScreen extends StatelessWidget {
  final int remaining;
  final List<AppInfo> apps;
  final void Function(String) onLaunch;
  const LockedScreen({super.key, required this.remaining, required this.apps, required this.onLaunch});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              const Spacer(flex: 2),
              const Text('باقي', style: TextStyle(color: C.muted, fontSize: 14, letterSpacing: 1)),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(fmt(remaining),
                    style: const TextStyle(fontSize: 60, fontWeight: FontWeight.w200, color: C.ink, fontFeatures: [FontFeature.tabularFigures()])),
              ),
              const Spacer(flex: 2),
              if (apps.isNotEmpty)
                Glass(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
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
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            appIcon(a, 52),
                            const SizedBox(height: 8),
                            Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.ink, fontSize: 12)),
                          ]),
                        ),
                    ],
                  ),
                ),
              const Spacer(),
              TextButton(
                key: const Key('dial'),
                onPressed: () => Native.dial(),
                child: const Text('اتصال طوارئ', style: TextStyle(color: C.muted, fontSize: 13)),
              ),
              const SizedBox(height: 12),
            ]),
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
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('الوقت خلص', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300, color: C.ink)),
            const SizedBox(height: 28),
            SizedBox(width: 180, height: 50, child: FilledButton(onPressed: onBack, child: const Text('رجوع'))),
          ]),
        ),
      );
}

class SetupScreen extends StatefulWidget {
  final List<AppInfo> apps;
  final bool owner;
  final Future<void> Function(int ms, List<String> pkgs) onStart;
  final VoidCallback onStatus;
  const SetupScreen({super.key, required this.apps, required this.owner, required this.onStart, required this.onStatus});
  @override
  State<SetupScreen> createState() => _SetupState();
}

class _SetupState extends State<SetupScreen> {
  int h = 1, m = 0;
  String q = '';
  List<String> sel = [];
  final hc = FixedExtentScrollController(initialItem: 1);
  final mc = FixedExtentScrollController(initialItem: 0);

  @override
  void dispose() {
    hc.dispose();
    mc.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: C.line)),
        content: Text('القفل ${h > 0 ? '$h ساعة ' : ''}${m > 0 ? '$m دقيقة' : ''}\nمش هتقدر تلغيه قبل ما الوقت يخلص.', style: const TextStyle(height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا', style: TextStyle(color: C.muted))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('ابدأ')),
        ],
      ),
    );
    if (ok == true) await widget.onStart((h * 60 + m) * 60000, sel);
  }

  Widget _wheel(String label, FixedExtentScrollController c, int count, int step, ValueChanged<int> on) => Expanded(
        child: Column(children: [
          SizedBox(
            height: 132,
            child: Stack(alignment: Alignment.center, children: [
              Container(height: 44, decoration: BoxDecoration(color: C.bg.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(10))),
              ListWheelScrollView.useDelegate(
                controller: c,
                itemExtent: 44,
                diameterRatio: 1.6,
                perspective: 0.004,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (i) => setState(() => on(i * step)),
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: count,
                  builder: (_, i) => Center(
                    child: Text('${i * step}'.padLeft(2, '0'),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w300, fontFeatures: [FontFeature.tabularFigures()])),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  Widget _slots() {
    final chosen = [for (final p in sel) ...widget.apps.where((a) => a.package == p)];
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      for (var i = 0; i < maxApps; i++)
        i < chosen.length
            ? GestureDetector(
                onTap: () => setState(() => sel = toggleApp(sel, chosen[i].package)),
                child: appIcon(chosen[i], 40),
              )
            : Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: C.line, width: 1.2)),
              ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.apps.where((a) => a.label.toLowerCase().contains(q.toLowerCase())).toList();
    final canStart = sel.isNotEmpty && (h > 0 || m > 0);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
            child: Row(children: [
              const Text('Focus', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: C.ink)),
              const Spacer(),
              IconButton(onPressed: widget.onStatus, icon: const Icon(Icons.shield_outlined, color: C.muted)),
            ]),
          ),
          Expanded(
            child: CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverList.list(children: [
                  Glass(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Row(children: [
                      _wheel('ساعات', hc, 1000, 1, (v) => h = v),
                      const SizedBox(width: 12),
                      _wheel('دقائق', mc, 12, 5, (v) => m = v),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Glass(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Text('المسموح وقت القفل', style: TextStyle(color: C.ink, fontSize: 14)),
                        const Spacer(),
                        Text('${sel.length}/$maxApps', style: const TextStyle(color: C.muted, fontSize: 13)),
                      ]),
                      const SizedBox(height: 12),
                      _slots(),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (v) => setState(() => q = v),
                    decoration: InputDecoration(
                      hintText: 'بحث',
                      filled: true,
                      fillColor: C.surface,
                      isDense: true,
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.accent)),
                    ),
                  ),
                  const SizedBox(height: 8),
                ]),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, childAspectRatio: 0.82),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final a = list[i];
                    final on = sel.contains(a.package);
                    final full = !on && sel.length >= maxApps;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => sel = toggleApp(sel, a.package)),
                      child: Opacity(
                        opacity: full ? 0.35 : 1,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Stack(clipBehavior: Clip.none, children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(color: on ? C.accent : Colors.transparent, width: 2),
                              ),
                              child: appIcon(a, 46),
                            ),
                            if (on)
                              const Positioned(
                                top: -4,
                                left: -4,
                                child: CircleAvatar(radius: 9, backgroundColor: C.accent, child: Icon(Icons.check, size: 12, color: C.bg)),
                              ),
                          ]),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                                style: TextStyle(color: on ? C.ink : C.muted, fontSize: 11)),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: C.accent,
                  disabledBackgroundColor: C.surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: canStart ? _go : null,
                child: Text(canStart ? 'ابدأ القفل  ${h.toString()}:${m.toString().padLeft(2, '0')}' : (sel.isEmpty ? 'اختار تطبيق واحد على الأقل' : 'حدد المدة'),
                    style: TextStyle(fontSize: 16, color: canStart ? C.bg : C.muted, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class StatusScreen extends StatefulWidget {
  final bool owner;
  const StatusScreen({super.key, required this.owner});
  @override
  State<StatusScreen> createState() => _StatusState();
}

class _StatusState extends State<StatusScreen> {
  static const cmd = 'adb shell dpm set-device-owner com.ahmed.focuslock/.AdminReceiver';
  static const kinds = {
    'usage': 'Usage Access',
    'overlay': 'Display over other apps',
    'admin': 'Device Admin',
    'alarms': 'Exact alarms',
    'notifications': 'Notifications',
    'battery': 'Battery optimization',
  };

  Widget _copy(String t) => Row(children: [
        Expanded(child: SelectableText(t, textDirection: TextDirection.ltr, style: const TextStyle(color: C.muted, fontSize: 12))),
        IconButton(onPressed: () => Clipboard.setData(ClipboardData(text: t)), icon: const Icon(Icons.copy, size: 18)),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: C.bg, title: const Text('الوضع')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.owner)
            const Text('الوضع القوي شغال', style: TextStyle(fontSize: 20, color: C.accent))
          else ...[
            const Text('1. شيل كل الحسابات من الإعدادات (Google وغيره) مؤقتًا.'),
            const SizedBox(height: 8),
            const Text('2. فعّل خيارات المطور و USB debugging.'),
            const SizedBox(height: 8),
            const Text('3. وصّل الفون بالكمبيوتر وشغّل:'),
            _copy(cmd),
            const Text('4. رجّع الحسابات بعد كده.'),
            const Divider(height: 40),
            const Text('الوضع ده أضعف: ممكن يتلغي لو الفون اشتغل في Safe mode.', style: TextStyle(color: C.muted)),
            const SizedBox(height: 8),
            for (final e in kinds.entries)
              OutlinedButton(onPressed: () => Native.requestFallback(e.key), child: Text(e.value)),
          ],
        ]),
      );
}

class PermsScreen extends StatefulWidget {
  final VoidCallback onDone;
  const PermsScreen({super.key, required this.onDone});
  @override
  State<PermsScreen> createState() => _PermsState();
}

class _PermsState extends State<PermsScreen> with WidgetsBindingObserver {
  static const items = [
    ['notifications', 'الإشعارات', 'عشان العد التنازلي يفضل ظاهر.'],
    ['alarms', 'المنبهات الدقيقة', 'عشان القفل يخلص في ميعاده بالظبط.'],
    ['battery', 'تجاهل توفير البطارية', 'عشان النظام ما يقفلش التطبيق.'],
    ['overlay', 'العرض فوق التطبيقات', 'عشان الشاشة ترجع لو خرجت من التطبيقات المسموحة.'],
    ['usage', 'الوصول للاستخدام', 'عشان نعرف التطبيق اللي شغال دلوقتي.'],
  ];
  Map st = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    final s = await Native.fallbackStatus();
    if (mounted) setState(() => st = s);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _next() async {
    for (final i in items) {
      if (st[i[0]] != true) {
        await Native.requestFallback(i[0]);
        return;
      }
    }
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final all = items.every((i) => st[i[0]] == true);
    return Scaffold(
      appBar: AppBar(backgroundColor: C.bg, title: const Text('الصلاحيات')),
      body: Column(children: [
        Expanded(
          child: ListView(children: [
            for (final i in items)
              ListTile(
                leading: Icon(st[i[0]] == true ? Icons.check_circle : Icons.circle_outlined, color: st[i[0]] == true ? C.accent : C.muted),
                title: Text(i[1]),
                subtitle: Text(i[2], style: const TextStyle(color: C.muted)),
                onTap: () => Native.requestFallback(i[0]),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(onPressed: _next, child: Text(all ? 'تم' : 'التالي')),
          ),
        ),
        TextButton(onPressed: widget.onDone, child: const Text('لاحقًا')),
      ]),
    );
  }
}
