import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../data/store.dart';
import '../domain/dates.dart';
import '../domain/money.dart';
import 'glass.dart';
import 'money_sheets.dart';
import 'theme.dart';

typedef FxLoader = Future<Map<String, dynamic>?> Function();

Future<Map?> _getJson(String url) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 10));
    final body = await r.transform(utf8.decoder).join();
    return jsonDecode(body) as Map;
  } catch (_) {
    return null;
  } finally {
    c.close(force: true);
  }
}

/// Live rates (open.er-api.com and coingecko). Null when offline.
Future<Map<String, dynamic>?> fetchFxLive() async {
  final r = await Future.wait([
    _getJson('https://open.er-api.com/v6/latest/USD'),
    _getJson('https://api.coingecko.com/api/v3/simple/price?ids=tether&vs_currencies=usd'),
  ]);
  return buildFx(r[0], r[1], DateTime.now().millisecondsSinceEpoch);
}

/// Money tab: hero, chart, four cards and the Add button. LTR, English.
class MoneyScreen extends StatefulWidget {
  final Store store;
  final DateTime Function()? clock;
  final FxLoader? fxLoader;
  const MoneyScreen(this.store, {super.key, this.clock, this.fxLoader});

  @override
  State<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends State<MoneyScreen> {
  bool _hide = false;
  Map<String, dynamic>? _fx;
  String? _selM;
  late final MoneyCtx _m = MoneyCtx(widget.store,
      clock: widget.clock, hide: () => _hide, fx: () => _fx);

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    final h = await widget.store.getMeta('finhide');
    final fxs = await widget.store.getMeta('fx');
    Map<String, dynamic>? fx;
    if (fxs != null) {
      try {
        fx = (jsonDecode(fxs) as Map).cast<String, dynamic>();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _hide = h == '1';
      _fx = fx;
    });
    final stale = fx == null || _now.millisecondsSinceEpoch - num0(fx['t']) > 3 * 3600e3;
    if (stale) {
      final n = await (widget.fxLoader ?? fetchFxLive)();
      if (n != null) {
        await widget.store.setMeta('fx', jsonEncode(n));
        if (mounted) setState(() => _fx = n);
      }
    }
  }

  void _toggleHide() {
    setState(() => _hide = !_hide);
    widget.store.setMeta('finhide', _hide ? '1' : '0');
  }

  Map<String, dynamic> get _prefs => widget.store.get('settings', 'prefs') ?? const {};

  void _toggleChart() {
    final on = _prefs['chart'] == true;
    widget.store.write('settings', 'prefs',
        {..._prefs, 'chart': !on, 'at': _m.ms});
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (ctx, _) {
          final d = _m.data();
          return Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              children: [_hero(ctx, d), const SizedBox(height: 12), _cards(ctx, d)],
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: FilledButton(
                  onPressed: () => showAddSheet(ctx, _m), child: const Text('Add')),
            ),
          ]);
        },
      ),
    );
  }

  Widget _hero(BuildContext ctx, MoneyData d) {
    final st = d.finStats();
    final at = d.accTotal(st.base);
    final hasAcc = at.n > 0;
    final cash = hasAcc ? at.t : 0.0;
    final other = st.base == 'EGP' ? 'USD' : 'EGP';
    final x = d.conv(cash, st.base, other);
    final due = d.dueList();
    var need = 0.0;
    var unk = 0;
    for (final y in due.where((y) => (y['d'] as int) <= 30)) {
      final v = d.toBase(num0(y['amount']), y['cur']?.toString());
      if (v == null) {
        unk++;
      } else {
        need += v;
      }
    }
    final after = cash - need;
    final n = due.isEmpty ? null : due.first;
    final bl = !hasAcc
        ? 'Bottom line: add your bank accounts so the app can tell you if you can cover what is coming.'
        : '${after < 0 ? 'Bottom line: you are short ${d.fmt((-after).roundToDouble(), st.base)} for the next 30 days.' : 'Bottom line: after the next 30 days of payments you keep ${d.fmt(after.roundToDouble(), st.base)}.'}'
            '${n != null ? ' Next: ${n['name']}${(n['d'] as int) < 0 ? ', overdue' : n['d'] == 0 ? ', today' : ', in ${n['d']} days'}.' : ''}'
            '${unk > 0 ? ' $unk payment in another currency not counted.' : ''}';
    final chartOn = _prefs['chart'] == true;
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              onPressed: _toggleHide,
              child: Text(_hide ? 'Show amounts' : 'Hide amounts',
                  style: bodyStyle(size: 13, color: C.muted))),
        ),
        InkWell(
          onTap: () => showAccountsSheet(ctx, _m),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(hasAcc ? 'Your budget: all accounts now' : 'Add your bank accounts to start',
                    style: bodyStyle(size: 12, color: C.muted)),
                Text(hasAcc ? d.fmt(cash.roundToDouble(), st.base) : '--',
                    style: headStyle(size: 30, color: cash < 0 ? C.bad : C.ink)),
                if (hasAcc && x != null)
                  Text('≈ ${d.fmt(x.roundToDouble(), other)}',
                      style: bodyStyle(size: 13, color: C.muted)),
              ]),
            ),
            Text(hasAcc ? '${at.n} ${at.n == 1 ? 'account' : 'accounts'}' : 'Tap here',
                style: bodyStyle(size: 13, color: C.accent)),
          ]),
        ),
        const SizedBox(height: 8),
        Text(bl,
            style: bodyStyle(size: 14, color: hasAcc && after < 0 ? C.bad : C.ink)),
        if (chartOn) ...[const SizedBox(height: 10), _chart(ctx, d), _legend(d, st)],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
              onPressed: _toggleChart,
              child: Text(chartOn ? 'Hide chart' : 'Chart',
                  style: bodyStyle(size: 13, color: C.accent))),
        ),
      ]),
    );
  }

  Widget _chart(BuildContext ctx, MoneyData d) {
    final data = d.chartData();
    var mx = 1.0;
    for (final c in data) {
      mx = [mx, c.i, c.o].reduce((a, b) => a > b ? a : b);
    }
    final months = data.map((e) => e.m).toList();
    final sel = (_selM != null && months.contains(_selM)) ? _selM! : months.last;
    final s = data.firstWhere((e) => e.m == sel);
    final net = s.i - s.o;
    const h = 80.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: h + 24,
        child: Row(children: [
          for (final c in data)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _selM = c.m),
                child: Container(
                  decoration: BoxDecoration(
                    color: c.m == sel ? C.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(children: [
                    SizedBox(
                      height: h,
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(width: 10, height: (c.o / mx * h).clamp(2, h), color: C.bad),
                            const SizedBox(width: 3),
                            Container(width: 10, height: (c.i / mx * h).clamp(2, h), color: C.good),
                          ]),
                    ),
                    Text(DateFormatName.short(c.m), style: bodyStyle(size: 12, color: C.muted)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(DateFormatName.full(sel), style: bodyStyle(w: FontWeight.w600)),
        Text('In ${d.fmt(s.i.roundToDouble(), d.base)}', style: bodyStyle(size: 13)),
        Text('Out ${d.fmt(s.o.roundToDouble(), d.base)}', style: bodyStyle(size: 13)),
        Text('Net ${net < 0 ? '-' : '+'}${d.fmt(net.abs().roundToDouble(), d.base)}',
            style: bodyStyle(size: 13, color: net < 0 ? C.bad : C.ink)),
        TextButton(
            onPressed: () => showHistorySheet(ctx, _m, sel),
            child: Text(
                s.n > 0 ? 'See ${s.n} ${s.n == 1 ? 'entry' : 'entries'}' : 'Open history',
                style: bodyStyle(size: 13, color: C.accent))),
      ]),
    ]);
  }

  Widget _legend(MoneyData d, FinStats st) {
    final fx = d.fxRate();
    String t;
    if (fx > 0) {
      final eur = d.perUSD('EUR');
      final usdt = d.perUSD('USDT');
      t = '1 USD = ${fx.toStringAsFixed(2)} EGP'
          '${eur > 0 ? ' · 1 EUR = ${(1 / eur).toStringAsFixed(2)} USD' : ''}'
          ' · 1 USDT = ${usdt > 0 ? (1 / usdt).toStringAsFixed(3) : '1.000'} USD'
          '${d.fx != null ? ' · live' : ' · your rate'}';
    } else {
      t = 'Rates unavailable offline';
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 14, children: [
        Text('Out', style: bodyStyle(size: 12, color: C.bad)),
        Text('In', style: bodyStyle(size: 12, color: C.good)),
        Text(t, style: bodyStyle(size: 12, color: C.muted)),
        if (st.skipped > 0)
          Text('${st.skipped} not converted', style: bodyStyle(size: 12, color: C.muted)),
      ]),
    );
  }

  Widget _card(String t, String v, String sub, VoidCallback f, {bool warn = false}) {
    return Expanded(
      child: InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(14),
        child: Glass(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            height: 76,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: bodyStyle(w: FontWeight.w600, color: warn ? C.warn : C.ink)),
              if (v.isNotEmpty) Text(v, style: headStyle(size: 22)),
              if (sub.isNotEmpty)
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyStyle(size: 12, color: C.muted)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _cards(BuildContext ctx, MoneyData d) {
    final due = d.dueList();
    final next = due.isEmpty ? null : due.first;
    final mon = iso(_now).substring(0, 7);
    final mlogs = d.flog.values.where((l) => logParts(l).any((p) => monthKey(p.date) == mon)).length;
    final at = d.accTotal(d.base);
    return Column(children: [
      Row(children: [
        _card(
            'Upcoming',
            '${due.length}',
            next == null
                ? 'Nothing due'
                : '${next['name']}${(next['d'] as int) < 0 ? ' overdue' : next['d'] == 0 ? ' today' : ' in ${next['d']}d'}',
            () => showUpcomingSheet(ctx, _m),
            warn: due.any((x) => (x['d'] as int) <= 3)),
        const SizedBox(width: 10),
        _card('History', '$mlogs', 'This month', () => showHistorySheet(ctx, _m)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        _card('Accounts', '${at.n}', '', () => showAccountsSheet(ctx, _m)),
        const SizedBox(width: 10),
        _card('More', '', '', () => showMoreSheet(ctx, _m)),
      ]),
    ]);
  }
}
