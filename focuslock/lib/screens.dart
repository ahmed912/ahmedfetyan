import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'logic.dart';
import 'native.dart';
import 'theme.dart';

class LockedScreen extends StatelessWidget {
  final int remaining;
  final List<AppInfo> apps;
  final void Function(String) onLaunch;
  const LockedScreen({super.key, required this.remaining, required this.apps, required this.onLaunch});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const Spacer(),
            Text(fmt(remaining),
                style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w300, color: C.ink, fontFeatures: [FontFeature.tabularFigures()])),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Wrap(spacing: 24, runSpacing: 24, alignment: WrapAlignment.center, children: [
                for (final a in apps)
                  GestureDetector(
                    onTap: () => onLaunch(a.package),
                    child: SizedBox(
                      width: 80,
                      child: Column(children: [
                        Image.memory(a.icon, width: 56, height: 56),
                        const SizedBox(height: 6),
                        Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
                      ]),
                    ),
                  ),
              ]),
            ),
            TextButton(
              key: const Key('dial'),
              onPressed: () => Native.dial(),
              child: const Text('اتصال طوارئ', style: TextStyle(color: C.muted, fontSize: 14)),
            ),
            const SizedBox(height: 16),
          ]),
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
            const Text('الوقت خلص', style: TextStyle(fontSize: 32, color: C.ink)),
            const SizedBox(height: 24),
            FilledButton(onPressed: onBack, child: const Text('رجوع')),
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

  Future<void> _go() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.surface,
        content: const Text('مش هتقدر تلغيه قبل ما الوقت يخلص. تبدأ؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('ابدأ')),
        ],
      ),
    );
    if (ok == true) await widget.onStart((h * 60 + m) * 60000, sel);
  }

  Widget _picker(String label, int v, int max, int step, ValueChanged<int> on) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(color: C.muted)),
          SizedBox(
            height: 90,
            child: ListWheelScrollView.useDelegate(
              itemExtent: 36,
              physics: const FixedExtentScrollPhysics(),
              controller: FixedExtentScrollController(initialItem: v ~/ step),
              onSelectedItemChanged: (i) => on(i * step),
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: max ~/ step + 1,
                builder: (_, i) => Center(child: Text('${i * step}'.padLeft(2, '0'), style: const TextStyle(fontSize: 22))),
              ),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final list = widget.apps.where((a) => a.label.toLowerCase().contains(q.toLowerCase())).toList();
    final canStart = sel.isNotEmpty && (h > 0 || m > 0);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        title: const Text('Focus'),
        actions: [IconButton(onPressed: widget.onStatus, icon: const Icon(Icons.shield_outlined))],
      ),
      body: Column(children: [
        Row(children: [
          _picker('ساعات', h, 9999, 1, (v) => h = v),
          _picker('دقائق', m, 55, 5, (v) => m = v),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            onChanged: (v) => setState(() => q = v),
            decoration: InputDecoration(hintText: 'بحث', filled: true, fillColor: C.surface, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
          ),
        ),
        Padding(padding: const EdgeInsets.all(8), child: Text('${sel.length}/$maxApps', style: const TextStyle(color: C.muted))),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final a = list[i];
              final on = sel.contains(a.package);
              return ListTile(
                leading: Image.memory(a.icon, width: 36, height: 36),
                title: Text(a.label),
                trailing: Icon(on ? Icons.check_circle : Icons.circle_outlined, color: on ? C.accent : C.muted),
                onTap: () => setState(() => sel = toggleApp(sel, a.package)),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(width: double.infinity, height: 52, child: FilledButton(onPressed: canStart ? _go : null, child: const Text('ابدأ'))),
        ),
      ]),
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
    'accessibility': 'Accessibility',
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
    ['accessibility', 'خدمة إمكانية الوصول', 'عشان نمنع فتح تطبيقات غير مختارة.'],
    ['admin', 'مسؤول الجهاز', 'عشان نقاوم الحذف أثناء القفل.'],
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
