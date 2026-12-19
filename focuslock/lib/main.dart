import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'native.dart';
import 'screens.dart';
import 'theme.dart';

void main() => runApp(const FocusApp());

class FocusApp extends StatelessWidget {
  final Widget home;
  const FocusApp({super.key, this.home = const Root()});
  // No Arabic locale: the default Material strings only ship for English and
  // a missing locale turns TextField and BackButton into grey error boxes.
  // RTL comes from the Directionality wrapper instead.
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Focus',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (c, w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: home,
      );
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> with WidgetsBindingObserver {
  Map st = {};
  Map perms = {};
  List<AppInfo>? apps;
  bool owner = false, ready = false, skipPerms = false;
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
    try {
      owner = await Native.isDeviceOwner();
    } catch (_) {}
    await _loadPerms();
    try {
      await _refresh();
    } catch (_) {}
    if (mounted) setState(() => ready = true);
    try {
      apps = await Native.listApps();
    } catch (_) {
      apps = [];
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadPerms() async {
    try {
      perms = await Native.fallbackStatus();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    st = await Native.state();
    remaining = (st['remaining'] as num?)?.toInt() ?? 0;
    sw
      ..reset()
      ..start();
    if (mounted) setState(() {});
  }

  Future<void> _tick() async {
    if (st['locked'] != true) return;
    if (remaining - sw.elapsedMilliseconds <= 0) {
      await _refresh();
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _refresh();
      _loadPerms();
    }
  }

  @override
  void dispose() {
    t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool get _needPerms =>
      !owner && !skipPerms && PermsScreen.required.any((k) => perms[k] != true);

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (st['locked'] == true) {
      final pk = (st['packages'] as List).cast<String>();
      final r = (remaining - sw.elapsedMilliseconds).clamp(0, 1 << 40);
      return LockedScreen(
        remaining: r,
        apps: (apps ?? []).where((a) => pk.contains(a.package)).toList(),
        onLaunch: Native.launch,
      );
    }
    if (st['done'] == true) {
      return DoneScreen(
        onBack: () async {
          await Native.ack();
          await _refresh();
        },
      );
    }
    if (_needPerms) {
      return PermsScreen(
        status: perms,
        onDone: () => setState(() => skipPerms = true),
      );
    }
    return SetupScreen(
      apps: apps,
      onPerms: () => setState(() => skipPerms = false),
      onStart: (ms, pk) async {
        await Native.start(ms, pk);
        await _refresh();
      },
    );
  }
}
