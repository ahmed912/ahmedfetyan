import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'native.dart';
import 'screens.dart';
import 'theme.dart';

void main() => runApp(const FocusApp());

class FocusApp extends StatelessWidget {
  const FocusApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Focus',
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Root(),
      );
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> with WidgetsBindingObserver {
  Map st = {};
  List<AppInfo> apps = [];
  bool owner = false, ready = false;
  Timer? t;
  int remaining = 0;
  final sw = Stopwatch();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
    t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _init() async {
    try { owner = await Native.isDeviceOwner(); } catch (_) {}
    try { apps = await Native.listApps(); } catch (_) {}
    try { await _refresh(); } catch (_) { if (mounted) setState(() => ready = true); }
    final ps = await Native.fallbackStatus();
    if (ps['seen'] != true && mounted) {
      await Native.permsSeen();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || st['locked'] == true) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => PermsScreen(onDone: () {
              Navigator.pop(context);
              if (!owner) _status();
            })));
      });
    }
  }

  Future<void> _refresh() async {
    st = await Native.state();
    remaining = (st['remaining'] as num?)?.toInt() ?? 0;
    sw..reset()..start();
    if (mounted) setState(() => ready = true);
  }

  int _base = 0;
  Future<void> _tick() async {
    if (st['locked'] == true) {
      if (_base == 0) _base = remaining;
      final r = (remaining - sw.elapsedMilliseconds);
      if (r <= 0) {
        await _refresh();
      } else if (mounted) {
        setState(() => _base = r);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh();
  }

  void _status() => Navigator.push(context, MaterialPageRoute(builder: (_) => StatusScreen(owner: owner)));

  @override
  void dispose() {
    t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Scaffold();
    if (st['locked'] == true) {
      final pk = (st['packages'] as List).cast<String>();
      final r = (remaining - sw.elapsedMilliseconds).clamp(0, 1 << 40);
      return LockedScreen(remaining: r, apps: apps.where((a) => pk.contains(a.package)).toList(), onLaunch: Native.launch);
    }
    if (st['done'] == true) {
      return DoneScreen(onBack: () async {
        await Native.ack();
        await _refresh();
      });
    }
    return SetupScreen(
      apps: apps,
      owner: owner,
      onStatus: _status,
      onStart: (ms, pk) async {
        await Native.start(ms, pk);
        await _refresh();
      },
    );
  }
}
