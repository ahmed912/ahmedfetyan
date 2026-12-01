import 'package:material_ui/material_ui.dart';
import '../data/store.dart';
import '../domain/dates.dart';
import '../domain/money.dart';
import 'sheet.dart';
import 'theme.dart';
import 'toast.dart';

/// Everything the Money sheets need: the store, a clock and the local flags.
class MoneyCtx {
  final Store store;
  final DateTime Function() clock;
  final bool Function() hide;
  final Map<String, dynamic>? Function() fx;
  MoneyCtx(this.store, {DateTime Function()? clock, bool Function()? hide, Map<String, dynamic>? Function()? fx})
      : clock = clock ?? DateTime.now,
        hide = hide ?? (() => false),
        fx = fx ?? (() => null);

  int get ms => clock().millisecondsSinceEpoch;

  MoneyData data() => MoneyData(
        fin: store.all('fin'),
        flog: store.all('finlog'),
        buy: store.all('buy'),
        acc: store.all('acct'),
        cfg: store.get('settings', 'finance') ?? const {},
        fx: fx(),
        now: clock(),
        hide: hide(),
      );

  Future<void> put(String col, String id, Map<String, dynamic> doc) =>
      store.write(col, id, doc);
  Future<void> del(String col, String id) => store.remove(col, id);
  Future<void> putAll(List<MoneyWrite> ws) async {
    for (final w in ws) {
      await store.write(w.col, w.id, w.doc);
    }
  }

  void saveCfg(Map<String, dynamic> v) {
    final old = store.get('settings', 'finance') ?? {};
    store.write('settings', 'finance', {...old, ...v, 'at': ms});
  }
}

// ---------- small shared widgets ----------
Widget _lbl(String t, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: bodyStyle(size: 12, color: C.muted)),
        const SizedBox(height: 4),
        child,
      ]),
    );

Widget _tf(TextEditingController c,
        {String? hint, Key? k, bool num = false, bool ro = false}) =>
    TextField(
      key: k,
      controller: c,
      readOnly: ro,
      keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : null,
      style: bodyStyle(),
      decoration: InputDecoration(hintText: hint, isDense: true),
    );

Widget _hint(String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(t, style: bodyStyle(size: 13, color: C.muted)));

Widget _sec(String t) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 4),
    child: Text(t, style: bodyStyle(size: 12, color: C.muted)));

Widget _chip(String t, bool on, VoidCallback f) => InkWell(
      onTap: f,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? C.accent : C.line),
        ),
        child: Text(t, style: bodyStyle(size: 14, color: on ? C.accent : C.ink)),
      ),
    );

Widget _chips(List<String> opts, String sel, void Function(String) f,
        {String Function(String)? label}) =>
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final o in opts) _chip(label == null ? o : label(o), o == sel, () => f(o))
    ]);

Widget _main(String t, VoidCallback f, {Key? k}) =>
    FilledButton(key: k, onPressed: f, child: Text(t));

Widget _ghost(String t, VoidCallback f) => OutlinedButton(
      onPressed: f,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: C.ink,
        side: const BorderSide(color: C.line),
      ),
      child: Text(t),
    );

Widget _row(String main, String sub, String right, VoidCallback f,
        {Color? rightColor, Widget? trailing}) =>
    InkWell(
      onTap: f,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(main, style: bodyStyle(w: FontWeight.w600)),
              if (sub.isNotEmpty) Text(sub, style: bodyStyle(size: 12, color: C.muted)),
            ]),
          ),
          Text(right, style: bodyStyle(color: rightColor ?? C.ink)),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ]),
      ),
    );

Widget _head(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(t, style: headStyle(size: 20)));

/// Opens a glass sheet whose body rebuilds when the store changes.
Future<void> _open(BuildContext c, MoneyCtx m, String title,
    Widget Function(BuildContext ctx, MoneyData d) build) {
  return showGlassSheet<void>(c, builder: (ctx) {
    return ListenableBuilder(
      listenable: m.store,
      builder: (ctx, _) => SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _head(title),
          build(ctx, m.data()),
        ]),
      ),
    );
  });
}

Future<void> _later(BuildContext c, VoidCallback f) async {
  Navigator.of(c).pop();
  await Future<void>.delayed(const Duration(milliseconds: 150));
  f();
}

Future<String?> _pickDate(BuildContext c, String? cur, DateTime now) async {
  final init = (cur != null && cur.isNotEmpty) ? parseIso(cur) : parseIso(iso(now));
  final d = await showDatePicker(
    context: c,
    initialDate: DateTime(init.year, init.month, init.day),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  return d == null ? null : iso(d);
}

class _DateF extends StatelessWidget {
  final String value;
  final DateTime now;
  final void Function(String) onPick;
  const _DateF(this.value, this.now, this.onPick);
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final r = await _pickDate(context, value, now);
          if (r != null) onPick(r);
        },
        child: Container(
          height: 48,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
              border: Border.all(color: C.line),
              borderRadius: BorderRadius.circular(10)),
          child: Text(value.isEmpty ? 'Pick a date' : value,
              style: bodyStyle(color: value.isEmpty ? C.muted : C.ink)),
        ),
      );
}

Widget _accPick(MoneyData d, String cur, void Function(String) f) {
  final ids = d.acc.keys.toList();
  return Wrap(spacing: 8, runSpacing: 8, children: [
    _chip('No account', cur.isEmpty, () => f('')),
    for (final id in ids)
      _chip('${d.acc[id]!['name']} (${d.acc[id]!['cur'] ?? 'EGP'})', cur == id,
          () => f(id)),
  ]);
}

// ---------- Add and More ----------
void showAddSheet(BuildContext c, MoneyCtx m) {
  final opts = [
    ['rec', 'Recurring payment', 'Subscription or bill that repeats'],
    ['due', 'Payment to make', 'One time, with a date'],
    ['out', 'Money out', 'Already spent'],
    ['in', 'Money in', 'Income or payment received'],
    ['buy', 'To buy', 'Remember it for when you have money'],
  ];
  _open(c, m, 'Add', (ctx, d) {
    return Column(children: [
      for (final o in opts)
        _row(o[1], o[2], '', () {
          _later(ctx, () {
            if (!c.mounted) return;
            if (o[0] == 'buy') {
              showBuyForm(c, m);
            } else if (o[0] == 'out' || o[0] == 'in') {
              showMoneyForm(c, m, o[0]);
            } else {
              showPayForm(c, m, null, o[0]);
            }
          });
        }),
    ]);
  });
}

void showMoreSheet(BuildContext c, MoneyCtx m) {
  _open(c, m, 'More', (ctx, d) {
    return Column(children: [
      _row('Payments', '', '', () => _later(ctx, () => c.mounted ? showPaymentsSheet(c, m) : null)),
      _row('To buy', '', '', () => _later(ctx, () => c.mounted ? showBuySheet(c, m) : null)),
    ]);
  });
}

// ---------- Accounts ----------
void showAccountsSheet(BuildContext c, MoneyCtx m) {
  _open(c, m, 'Accounts', (ctx, d) {
    final base = d.base, tot = d.accTotal(base);
    final other = base == 'EGP' ? 'USD' : 'EGP';
    final ox = d.conv(tot.t, base, other);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Your budget', style: bodyStyle(size: 12, color: C.muted)),
      Text(d.fmt(tot.t.roundToDouble(), base), style: headStyle(size: 26)),
      if (ox != null)
        Text('≈ ${d.fmt(ox.roundToDouble(), other)}${tot.miss > 0 ? ' · some not converted' : ''}',
            style: bodyStyle(size: 13, color: C.muted)),
      const SizedBox(height: 10),
      _chips(['EGP', 'USD'], base, (v) => m.saveCfg({'cur': v})),
      const SizedBox(height: 8),
      for (final e in d.acc.entries)
        _row(
            (e.value['name'] ?? '').toString(),
            '${e.value['kind'] ?? 'Account'} · ${e.value['cur'] ?? 'EGP'}',
            d.fmt((d.accBal(e.key) * 100).round() / 100, e.value['cur']?.toString()),
            () => showAccountForm(c, m, e.key)),
      const SizedBox(height: 10),
      _ghost('Add account', () => showAccountForm(c, m, null)),
      _hint(
          'Set each balance once. After that, money in, money out and paid items linked to an account update it by themselves.'),
    ]);
  });
}

void showAccountForm(BuildContext c, MoneyCtx m, String? id) {
  final d = m.data();
  final a = id == null ? null : d.acc[id];
  showGlassSheet<void>(c, builder: (ctx) => SingleChildScrollView(child: _AccForm(m, id, a, d)));
}

class _AccForm extends StatefulWidget {
  final MoneyCtx m;
  final String? id;
  final Map<String, dynamic>? a;
  final MoneyData d;
  const _AccForm(this.m, this.id, this.a, this.d);
  @override
  State<_AccForm> createState() => _AccFormState();
}

class _AccFormState extends State<_AccForm> {
  late final name = TextEditingController(text: (widget.a?['name'] ?? '').toString());
  late final kind = TextEditingController(text: (widget.a?['kind'] ?? 'Bank').toString());
  late final bal = TextEditingController(
      text: widget.id == null
          ? ''
          : '${(widget.d.accBal(widget.id!) * 100).round() / 100}');
  late String cur = (widget.a?['cur'] ?? 'EGP').toString();

  @override
  void dispose() {
    name.dispose();
    kind.dispose();
    bal.dispose();
    super.dispose();
  }

  void _save() {
    if (name.text.trim().isEmpty) return;
    final nid = widget.id ?? 'a${b36(widget.m.ms)}';
    widget.m.put('acct', nid, {
      'name': name.text.trim(),
      'kind': kind.text.trim(),
      'cur': cur,
      'bal': num0(bal.text),
      'asOf': widget.m.ms,
    });
    Navigator.of(context).pop();
    toast('Saved');
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(widget.id == null ? 'New account' : (widget.a?['name'] ?? '').toString()),
      _lbl('Account name', _tf(name, hint: 'e.g. CIB, Payoneer, Cash', k: const Key('f-name'))),
      _lbl('Type', _tf(kind)),
      _chips(['Bank', 'Wallet', 'Cash', 'Payoneer', 'InstaPay', 'Crypto'], kind.text,
          (v) => setState(() => kind.text = v)),
      const SizedBox(height: 10),
      _lbl('Currency', _chips(curs, cur, (v) => setState(() => cur = v))),
      _lbl('Balance now', _tf(bal, num: true, k: const Key('f-bal'))),
      Row(children: [
        Expanded(child: _main('Save', _save)),
        if (widget.id != null) ...[
          const SizedBox(width: 8),
          _ghost('Delete', () {
            widget.m.del('acct', widget.id!);
            Navigator.of(context).pop();
            toast('Deleted');
          }),
        ],
      ]),
    ]);
  }
}

// ---------- Payment form (payForm) ----------
void showPayForm(BuildContext c, MoneyCtx m, String? id, String? kind) {
  showGlassSheet<void>(c,
      builder: (ctx) => SingleChildScrollView(child: _PayForm(m, id, kind)));
}

class _PayForm extends StatefulWidget {
  final MoneyCtx m;
  final String? id;
  final String? kind;
  const _PayForm(this.m, this.id, this.kind);
  @override
  State<_PayForm> createState() => _PayFormState();
}

class _PayFormState extends State<_PayForm> {
  late Map<String, dynamic> f;
  late final name = TextEditingController();
  late final type = TextEditingController();
  late final amt = TextEditingController();
  late final days = TextEditingController();
  late String cur, rep, lastPaid, next, acct;
  late bool excl;

  @override
  void initState() {
    super.initState();
    final d = widget.m.data();
    final rec = widget.kind == 'rec';
    f = widget.id != null
        ? {...?d.fin[widget.id]}
        : {
            'name': '',
            'type': rec ? 'Subscription' : '',
            'amount': '',
            'cur': 'EGP',
            'dir': 'out',
            'rep': rec ? 1 : 0,
            'repDays': 0,
            'lastPaid': '',
            'next': '',
          };
    name.text = (f['name'] ?? '').toString();
    type.text = (f['type'] ?? '').toString();
    final a = num0(f['amount']);
    amt.text = a == 0 ? '' : '${a == a.roundToDouble() ? a.toInt() : a}';
    final rd = num0(f['repDays']).toInt();
    days.text = rd > 0 ? '$rd' : '';
    cur = (f['cur'] ?? 'EGP').toString();
    rep = rd > 0 ? 'd' : num0(f['rep']).toInt().toString();
    lastPaid = (f['lastPaid'] ?? '').toString();
    next = (f['next'] ?? '').toString();
    acct = (f['acct'] ?? '').toString();
    excl = truthy(f['excl']);
  }

  @override
  void dispose() {
    name.dispose();
    type.dispose();
    amt.dispose();
    days.dispose();
    super.dispose();
  }

  (int, int) _per() => rep == 'd'
      ? (0, num0(days.text).toInt())
      : (num0(rep).toInt(), 0);

  void _sync(String from) {
    final (a, b) = _per();
    if (from == 'last' && lastPaid.isNotEmpty) {
      final n = finShift(lastPaid, a, b, 1);
      if (n.isNotEmpty) next = n;
    } else if (from == 'next' && next.isNotEmpty) {
      final l = finShift(next, a, b, -1);
      if (l.isNotEmpty) lastPaid = l;
    }
  }

  void _save() {
    if (name.text.trim().isEmpty) return;
    final (a, b) = _per();
    final o = <String, dynamic>{
      ...f,
      'name': name.text.trim(),
      'type': type.text.trim(),
      'amount': num0(amt.text),
      'cur': cur,
      'dir': 'out',
      'rep': a,
      'repDays': b,
      'lastPaid': lastPaid,
      'next': next,
      'acct': acct,
      'excl': excl,
      'at': f['at'] ?? widget.m.ms,
    };
    if ((o['next'] as String).isEmpty && lastPaid.isNotEmpty) {
      o['next'] = finShift(lastPaid, a, b, 1);
    }
    if (lastPaid.isEmpty && (o['next'] as String).isNotEmpty && (a > 0 || b > 0)) {
      o['lastPaid'] = finShift(o['next'] as String, a, b, -1);
    }
    final nid = widget.id ?? 'f${b36(widget.m.ms)}';
    final d = widget.m.data();
    widget.m.put('fin', nid, o);
    widget.m.putAll(d.finSyncLog(nid, o, ms: widget.m.ms));
    Navigator.of(context).pop();
    toast('Saved');
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.m.data();
    final now = widget.m.clock();
    final rec = rep != '0';
    final hist = widget.id == null
        ? <MapEntry<String, Map<String, dynamic>>>[]
        : (d.flog.entries.where((e) => e.value['item'] == widget.id).toList()
          ..sort((a, b) => num0(b.value['at']).compareTo(num0(a.value['at']))));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(widget.id != null
          ? (f['name'] ?? '').toString()
          : (widget.kind == 'rec' ? 'New recurring payment' : 'New payment to make')),
      _lbl('Name', _tf(name, hint: 'Name', k: const Key('f-name'))),
      _lbl('Category', _tf(type, hint: 'Category, or type a new one')),
      _lbl('Amount', _tf(amt, num: true, k: const Key('f-amt'))),
      _lbl('Currency', _chips(curs, cur, (v) => setState(() => cur = v))),
      _lbl(
          'Repeats',
          _chips(repOpts.map((e) => e[0]).toList(), rep, (v) {
            setState(() {
              rep = v;
              _sync('last');
            });
          }, label: (k) => repOpts.firstWhere((e) => e[0] == k)[1])),
      if (rep == 'd')
        _lbl('Every how many days',
            TextField(
              controller: days,
              keyboardType: TextInputType.number,
              style: bodyStyle(),
              onChanged: (_) => setState(() => _sync('last')),
              decoration: const InputDecoration(hintText: 'Days', isDense: true),
            )),
      if (rec)
        _lbl('Last paid', _DateF(lastPaid, now, (v) => setState(() {
              lastPaid = v;
              _sync('last');
            }))),
      _lbl(rec ? 'Next pay' : 'Pay by', _DateF(next, now, (v) => setState(() {
            next = v;
            _sync('next');
          }))),
      _lbl('Pay from', _accPick(d, acct, (v) => setState(() => acct = v))),
      _budgetRow(excl, (v) => setState(() => excl = v)),
      _sec('Categories'),
      _chips(d.finTypes(), type.text, (v) => setState(() => type.text = v)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _main('Save', _save)),
        if (widget.id != null) ...[
          const SizedBox(width: 8),
          _ghost('Paid now', () {
            widget.m.putAll(d.payItem(widget.id!, ms: widget.m.ms));
            Navigator.of(context).pop();
            toast('${f['name']} logged as paid');
          }),
          const SizedBox(width: 8),
          _ghost('Delete', () {
            widget.m.del('fin', widget.id!);
            Navigator.of(context).pop();
            toast('Deleted');
          }),
        ],
      ]),
      if (hist.isNotEmpty) ...[
        _sec('Paid before'),
        for (final l in hist.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text((l.value['date'] ?? '').toString(), style: bodyStyle(size: 14)),
              Text(d.fmt(num0(l.value['amount']), l.value['cur']?.toString()),
                  style: bodyStyle(size: 14)),
            ]),
          ),
      ],
    ]);
  }
}

Widget _budgetRow(bool excl, void Function(bool) f) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Switch(value: !excl, onChanged: (v) => f(!v)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Count in budget', style: bodyStyle()),
            Text(
                excl
                    ? 'Not counted in your budget or account balance'
                    : 'Counted in your budget and account balance',
                style: bodyStyle(size: 12, color: C.muted)),
          ]),
        ),
      ]),
    );

// ---------- Money in / out (moneyForm) ----------
void showMoneyForm(BuildContext c, MoneyCtx m, String dir, [String? id]) {
  showGlassSheet<void>(c,
      builder: (ctx) => SingleChildScrollView(child: _MoneyForm(m, dir, id)));
}

class _It {
  final TextEditingController n, a;
  String d;
  _It(String n, this.d, String a)
      : n = TextEditingController(text: n),
        a = TextEditingController(text: a);
}

class _MoneyForm extends StatefulWidget {
  final MoneyCtx m;
  final String dir;
  final String? id;
  const _MoneyForm(this.m, this.dir, this.id);
  @override
  State<_MoneyForm> createState() => _MoneyFormState();
}

String _amtStr(dynamic a, dynamic a2) {
  String s(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
  if (a == null) return '';
  if (a2 != null && a2 != a) return '${s(a as num)}-${s(a2 as num)}';
  return s(a as num);
}

class _MoneyFormState extends State<_MoneyForm> {
  Map<String, dynamic>? L;
  late String dir = widget.dir;
  final name = TextEditingController();
  final type = TextEditingController();
  final amt = TextEditingController();
  late String cur, date, acct;
  late bool excl;
  final items = <_It>[];

  @override
  void initState() {
    super.initState();
    final d = widget.m.data();
    L = widget.id == null ? null : d.flog[widget.id];
    final l = L;
    if (l != null) {
      dir = l['dir'] == 'in' ? 'in' : 'out';
      name.text = (l['name'] ?? '').toString();
      type.text = (l['type'] ?? '').toString();
      amt.text = l['amount'] == null ? '' : _amtStr(l['amount'], l['amount2']);
      cur = (l['cur'] ?? 'EGP').toString();
      date = (l['date'] ?? iso(widget.m.clock())).toString();
      acct = (l['acct'] ?? '').toString();
      excl = truthy(l['excl']);
      for (final x in (l['items'] as List?) ?? const []) {
        final mx = x as Map;
        items.add(_It((mx['n'] ?? '').toString(), (mx['d'] ?? '').toString(),
            _amtStr(mx['a'], mx['a2'])));
      }
    } else {
      cur = d.base;
      date = iso(widget.m.clock());
      acct = d.acc.keys.isEmpty ? '' : d.acc.keys.first;
      excl = false;
    }
  }

  @override
  void dispose() {
    name.dispose();
    type.dispose();
    amt.dispose();
    for (final i in items) {
      i.n.dispose();
      i.a.dispose();
    }
    super.dispose();
  }

  ({double a, double? b}) _tot() {
    var a = 0.0, b = 0.0;
    var r = false;
    for (final x in items) {
      final p = parseAmt(x.a.text);
      a += p.a;
      b += p.b ?? p.a;
      if (p.b != null) r = true;
    }
    return (a: (a * 100).round() / 100, b: r ? (b * 100).round() / 100 : null);
  }

  ({String from, String to})? _span() {
    final ds = items.map((x) => x.d).where((x) => x.isNotEmpty).toList()..sort();
    return ds.isEmpty ? null : (from: ds.first, to: ds.last);
  }

  void _save() {
    final its = items
        .where((x) => x.n.text.trim().isNotEmpty || x.a.text.trim().isNotEmpty)
        .map((x) {
          final p = parseAmt(x.a.text);
          final o = <String, dynamic>{'n': x.n.text.trim(), 'a': p.a};
          if (p.b != null) o['a2'] = p.b;
          if (x.d.isNotEmpty) o['d'] = x.d;
          return o;
        })
        .toList()
      ..sort((p, q) => ((p['d'] ?? '9') as String).compareTo((q['d'] ?? '9') as String));
    double amount;
    double? amount2;
    if (its.isNotEmpty) {
      amount = (its.fold<double>(0, (s, x) => s + (x['a'] as double)) * 100).round() / 100;
      if (its.any((x) => x['a2'] != null)) {
        amount2 = (its.fold<double>(
                    0, (s, x) => s + ((x['a2'] ?? x['a']) as double)) *
                100)
            .round() /
            100;
      }
    } else {
      final p = parseAmt(amt.text);
      amount = p.a;
      amount2 = p.b;
    }
    final nm = name.text.trim().isNotEmpty
        ? name.text.trim()
        : (its.isNotEmpty ? (its.first['n'] ?? '').toString() : '');
    if (nm.isEmpty || !(amount != 0 || (amount2 ?? 0) != 0)) return;
    final ds = its.map((x) => (x['d'] ?? '') as String).where((x) => x.isNotEmpty).toList();
    final o = <String, dynamic>{
      ...?L,
      'date': ds.isNotEmpty ? ds.first : (date.isEmpty ? iso(widget.m.clock()) : date),
      'name': nm,
      'type': type.text.trim(),
      'amount': amount,
      'cur': cur,
      'dir': dir,
      'acct': acct,
      'at': L?['at'] ?? widget.m.ms,
    };
    if (amount2 != null) {
      o['amount2'] = amount2;
    } else {
      o.remove('amount2');
    }
    if (ds.length > 1 && ds.last != ds.first) {
      o['dateTo'] = ds.last;
    } else {
      o.remove('dateTo');
    }
    if (its.isNotEmpty) {
      o['items'] = its;
    } else {
      o.remove('items');
    }
    if (excl) {
      o['excl'] = true;
    } else {
      o.remove('excl');
    }
    widget.m.put('finlog', widget.id ?? 'l${b36(widget.m.ms)}', o);
    Navigator.of(context).pop();
    toast(L != null ? 'Saved' : 'Logged');
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.m.data();
    final split = items.isNotEmpty;
    final T = _tot(), S = _span();
    final now = widget.m.clock();
    final amtText = split ? (T.b != null ? '${T.a}-${T.b}' : '${T.a}') : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(L != null
          ? (L!['name'] ?? 'Entry').toString()
          : (dir == 'in' ? 'Money in' : 'Money out')),
      _lbl('What', _tf(name, hint: 'What', k: const Key('f-what'))),
      _lbl('Category', _tf(type, hint: 'Category')),
      _lbl(
          split ? 'Amount (sum of items)' : 'Amount',
          split
              ? Text(amtText!, style: bodyStyle())
              : _tf(amt, hint: 'e.g. 500 or 1000-2000', k: const Key('f-amt'), num: true)),
      _lbl('Currency', _chips(curs, cur, (v) => setState(() => cur = v))),
      _lbl(
          S != null ? 'Dates (from items)' : 'Date',
          S != null
              ? Text(S.from == S.to ? shortD(S.from) : '${shortD(S.from)} to ${shortD(S.to)}',
                  style: bodyStyle())
              : _DateF(date, now, (v) => setState(() => date = v))),
      _lbl(dir == 'in' ? 'Into account' : 'From account',
          _accPick(d, acct, (v) => setState(() => acct = v))),
      _budgetRow(excl, (v) => setState(() => excl = v)),
      if (split) ...[
        _sec('Items, by date'),
        for (var i = 0; i < items.length; i++) _itemRow(items[i], i, now),
        Row(children: [
          _ghost('Add item', () => setState(() => items.add(_It('', '', '')))),
          const Spacer(),
          Text('Total ${amtTxtFmt(T.a, T.b, cur)}', style: bodyStyle()),
        ]),
      ] else
        _ghost('Split into items', () {
          setState(() {
            if (amt.text.isNotEmpty) {
              items
                ..add(_It(name.text, date, amt.text))
                ..add(_It('', '', ''));
            } else {
              items.add(_It('', date, ''));
            }
          });
        }),
      _sec('Categories'),
      _chips(d.finTypes(), type.text, (v) => setState(() => type.text = v)),
      _hint('Items with a future date count when that date arrives. For a range, the lower amount is counted.'),
      Row(children: [
        Expanded(child: _main(L != null ? 'Save' : 'Log', _save, k: const Key('f-save'))),
        if (L != null) ...[
          const SizedBox(width: 8),
          _ghost('Delete', () {
            widget.m.del('finlog', widget.id!);
            Navigator.of(context).pop();
            toast('Deleted');
          }),
        ],
      ]),
    ]);
  }

  String amtTxtFmt(double a, double? b, String c) =>
      b != null && b != a ? '${money(a, c)} to ${money(b, c)}' : money(a, c);

  Widget _itemRow(_It x, int i, DateTime now) => Dismissible(
        key: ObjectKey(x),
        direction: DismissDirection.endToStart,
        background: Container(
            color: C.badSoft,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            child: Text('Remove', style: bodyStyle(color: C.bad))),
        onDismissed: (_) => setState(() => items.remove(x)),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(flex: 3, child: _tf(x.n, hint: 'Item')),
            const SizedBox(width: 6),
            Expanded(
                flex: 3,
                child: _DateF(x.d, now, (v) => setState(() {
                      x.d = v;
                      items.sort((p, q) =>
                          (p.d.isEmpty ? '9' : p.d).compareTo(q.d.isEmpty ? '9' : q.d));
                    }))),
            const SizedBox(width: 6),
            Expanded(
                flex: 3,
                child: TextField(
                    controller: x.a,
                    onChanged: (_) => setState(() {}),
                    style: bodyStyle(),
                    decoration: const InputDecoration(hintText: 'Amount', isDense: true))),
          ]),
        ),
      );
}

// ---------- To buy ----------
void showBuyForm(BuildContext c, MoneyCtx m) {
  showGlassSheet<void>(c, builder: (ctx) => SingleChildScrollView(child: _BuyForm(m)));
}

class _BuyForm extends StatefulWidget {
  final MoneyCtx m;
  const _BuyForm(this.m);
  @override
  State<_BuyForm> createState() => _BuyFormState();
}

class _BuyFormState extends State<_BuyForm> {
  final name = TextEditingController();
  final price = TextEditingController();
  int pri = 1;

  @override
  void dispose() {
    name.dispose();
    price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head('To buy'),
      _lbl('Item', _tf(name, hint: 'What you need', k: const Key('f-name'))),
      _lbl('Price (EGP)', _tf(price, num: true)),
      _chips(['1', '2'], '$pri', (v) => setState(() => pri = int.parse(v)),
          label: (k) => k == '1' ? 'Must have' : 'Nice to have'),
      const SizedBox(height: 12),
      _main('Add', () {
        if (name.text.trim().isEmpty) return;
        widget.m.put('buy', 'b${b36(widget.m.ms)}', {
          'name': name.text.trim(),
          'price': num0(price.text),
          'pri': pri,
          'at': widget.m.ms,
        });
        Navigator.of(context).pop();
        toast('Added');
      }),
    ]);
  }
}

Widget _swipeBg() => Container(
    color: C.badSoft,
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.only(right: 16),
    child: Text('Delete', style: bodyStyle(color: C.bad)));

void _swipeDelete(MoneyCtx m, String col, String id) {
  final old = m.store.get(col, id);
  if (old == null) return;
  final copy = Map<String, dynamic>.from(old);
  m.del(col, id);
  undoBar(() => m.put(col, id, copy));
}

void showBuySheet(BuildContext c, MoneyCtx m) {
  _open(c, m, 'To buy', (ctx, d) {
    final list = d.buy.entries.where((e) => !truthy(e.value['done'])).toList()
      ..sort((a, b) {
        final p = num0(a.value['pri']).compareTo(num0(b.value['pri']));
        return p != 0 ? p : num0(a.value['at']).compareTo(num0(b.value['at']));
      });
    final must = list
        .where((e) => num0(e.value['pri']) == 1)
        .fold<double>(0, (s, e) => s + num0(e.value['price']));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _hint(list.isNotEmpty ? 'Must haves: ${d.fmt(must, 'EGP')}' : 'Your list is empty.'),
      for (final e in list)
        Dismissible(
          key: ValueKey('buy-${e.key}'),
          direction: DismissDirection.endToStart,
          background: _swipeBg(),
          onDismissed: (_) => _swipeDelete(m, 'buy', e.key),
          child: _row(
            (e.value['name'] ?? '').toString(),
            num0(e.value['pri']) == 1 ? 'Must have' : 'Nice to have',
            num0(e.value['price']) > 0 ? d.fmt(num0(e.value['price']), 'EGP') : '',
            () {
              m.put('buy', e.key,
                  {...e.value, 'done': true, 'doneAt': iso(m.clock())});
              toast('Bought');
            },
          ),
        ),
      _hint('Tap an item when bought. Swipe it to delete.'),
      _ghost('Add item', () => showBuyForm(c, m)),
    ]);
  });
}

// ---------- Upcoming ----------
void showUpcomingSheet(BuildContext c, MoneyCtx m) {
  _open(c, m, 'Upcoming', (ctx, d) {
    final due = d.dueList();
    final nd = d.fin.entries
        .where((e) => !truthy(e.value['done']) && !truthy(e.value['next']))
        .toList();
    final need = <String, double>{};
    for (final x in due.where((x) => (x['d'] as int) <= 30)) {
      final k = (truthy(x['cur']) ? x['cur'] : 'EGP').toString();
      need[k] = (need[k] ?? 0) + num0(x['amount']);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _hint(
          'Next 30 days: ${need.isEmpty ? 'nothing' : need.entries.map((e) => d.fmt(e.value, e.key)).join(' + ')}'),
      if (due.isEmpty) _hint('Nothing scheduled.'),
      for (final x in due)
        _row(
          (x['name'] ?? '').toString(),
          '${truthy(x['type']) ? x['type'] : finKind(x)} · ${(x['d'] as int) < 0 ? '${-(x['d'] as int)} days overdue' : x['d'] == 0 ? 'today' : x['d'] == 1 ? 'tomorrow' : x['next']}',
          d.fmt(num0(x['amount']), x['cur']?.toString()),
          () => showPayForm(c, m, x['id'] as String, null),
          rightColor: (x['d'] as int) < 0 ? C.bad : ((x['d'] as int) <= 3 ? C.warn : null),
          trailing: FilledButton(
            onPressed: () {
              final dd = m.data();
              m.putAll(dd.payItem(x['id'] as String, ms: m.ms));
              toast('${x['name']} logged as paid');
            },
            child: const Text('Paid'),
          ),
        ),
      if (nd.isNotEmpty) ...[
        _sec('Needs a date'),
        for (final e in nd)
          _row((e.value['name'] ?? '').toString(),
              (e.value['type'] ?? finKind(e.value)).toString(),
              d.fmt(num0(e.value['amount']), e.value['cur']?.toString()),
              () => showPayForm(c, m, e.key, null)),
      ],
    ]);
  });
}

// ---------- Payments ----------
void showPaymentsSheet(BuildContext c, MoneyCtx m) {
  showGlassSheet<void>(c, builder: (ctx) => _PaymentsList(c, m));
}

class _PaymentsList extends StatefulWidget {
  final BuildContext host;
  final MoneyCtx m;
  const _PaymentsList(this.host, this.m);
  @override
  State<_PaymentsList> createState() => _PaymentsListState();
}

class _PaymentsListState extends State<_PaymentsList> {
  String cat = 'All';
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.m.store,
      builder: (ctx, _) {
        final d = widget.m.data();
        final all = d.fin.entries.where((e) => !truthy(e.value['done'])).toList();
        final cats = [
          'All',
          ...{for (final e in all) truthy(e.value['type']) ? e.value['type'].toString() : 'Other'}
        ];
        final list = all
            .where((e) =>
                cat == 'All' ||
                (truthy(e.value['type']) ? e.value['type'].toString() : 'Other') == cat)
            .toList()
          ..sort((a, b) => (a.value['next'] ?? '9')
              .toString()
              .compareTo((b.value['next'] ?? '9').toString()));
        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _head('Payments'),
            _chips(cats, cat, (v) => setState(() => cat = v)),
            const SizedBox(height: 8),
            if (list.isEmpty) _hint('Nothing here. Use Add.'),
            for (final e in list)
              _row(
                  (e.value['name'] ?? '').toString(),
                  '${truthy(e.value['type']) ? e.value['type'] : 'Other'} · ${repLabel(e.value)}${truthy(e.value['next']) ? ' · next ${e.value['next']}' : ''}',
                  d.fmt(num0(e.value['amount']), e.value['cur']?.toString()),
                  () => showPayForm(widget.host, widget.m, e.key, null)),
          ]),
        );
      },
    );
  }
}

// ---------- History ----------
void showHistorySheet(BuildContext c, MoneyCtx m, [String? mk]) {
  showGlassSheet<void>(c, builder: (ctx) => _HistoryList(c, m, mk));
}

class _HistoryList extends StatefulWidget {
  final BuildContext host;
  final MoneyCtx m;
  final String? mk;
  const _HistoryList(this.host, this.m, this.mk);
  @override
  State<_HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends State<_HistoryList> {
  String cat = 'All';
  bool all = false;

  String _dt(Map<String, dynamic> l, String year) {
    if (truthy(l['dateTo'])) return '${shortD(l['date']?.toString())} to ${shortD(l['dateTo'].toString())}';
    final dd = (l['date'] ?? '').toString();
    return dd.length >= 4 && dd.substring(0, 4) == year ? shortD(dd) : dd;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.m.store,
      builder: (ctx, _) {
        final d = widget.m.data();
        final curM = iso(d.now).substring(0, 7);
        final mon = widget.mk ?? curM;
        final monName = DateFormatName.month(mon);
        final logs = d.flog.entries
            .where((e) => all || logParts(e.value).any((p) => monthKey(p.date) == mon))
            .toList();
        String ty(Map l) => truthy(l['type']) ? l['type'].toString() : 'Other';
        final cats = ['All', ...{for (final e in logs) ty(e.value)}];
        final shown = logs.where((e) => cat == 'All' || ty(e.value) == cat).toList()
          ..sort((a, b) {
            final x = (b.value['dateTo'] ?? b.value['date'] ?? '').toString();
            final y = (a.value['dateTo'] ?? a.value['date'] ?? '').toString();
            final r = x.compareTo(y);
            return r != 0 ? r : num0(b.value['at']).compareTo(num0(a.value['at']));
          });
        final byCat = <String, double>{};
        for (final e in logs) {
          final l = e.value;
          if (l['dir'] == 'in') continue;
          for (final p in logParts(l)) {
            if (!all && monthKey(p.date) != mon) continue;
            final v = d.toBase(p.a, l['cur']?.toString());
            if (v == null) continue;
            byCat[ty(l)] = (byCat[ty(l)] ?? 0) + v;
          }
        }
        final tot = byCat.values.fold<double>(0, (a, b) => a + b);
        final bars = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final year = iso(d.now).substring(0, 4);
        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _head('History'),
            Row(children: [
              _chip(widget.mk != null && widget.mk != curM ? monName : 'This month', !all,
                  () => setState(() {
                        all = false;
                        cat = 'All';
                      })),
              const SizedBox(width: 8),
              _chip('All time', all, () => setState(() {
                    all = true;
                    cat = 'All';
                  })),
            ]),
            if (bars.isNotEmpty) ...[
              _sec('Spent by category · ${d.fmt(tot.roundToDouble(), d.base)}'),
              for (final b in bars)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 90, child: Text(b.key, style: bodyStyle(size: 13))),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                            value: tot == 0 ? 0 : b.value / tot,
                            minHeight: 6,
                            backgroundColor: C.line,
                            color: C.accent),
                      ),
                    ),
                    SizedBox(
                        width: 44,
                        child: Text('${tot == 0 ? 0 : (b.value / tot * 100).round()}%',
                            textAlign: TextAlign.right, style: bodyStyle(size: 13))),
                  ]),
                ),
            ],
            const SizedBox(height: 8),
            _chips(cats, cat, (v) => setState(() => cat = v)),
            const SizedBox(height: 8),
            if (shown.isEmpty) _hint('Nothing logged yet.'),
            for (final e in shown)
              Dismissible(
                key: ValueKey('log-${e.key}'),
                direction: DismissDirection.endToStart,
                background: _swipeBg(),
                onDismissed: (_) => _swipeDelete(widget.m, 'finlog', e.key),
                child: _row(
                  (e.value['name'] ?? '').toString(),
                  '${_dt(e.value, year)} · ${ty(e.value)}${truthy(e.value['auto']) ? ' · from Last paid' : ''}${truthy(e.value['excl']) ? ' · not in budget' : ''}',
                  '${e.value['dir'] == 'in' ? '+' : '-'}${_amt(d, e.value)}',
                  () => showMoneyForm(widget.host, widget.m,
                      e.value['dir'] == 'in' ? 'in' : 'out', e.key),
                  rightColor: e.value['dir'] == 'in' ? C.good : null,
                ),
              ),
          ]),
        );
      },
    );
  }

  String _amt(MoneyData d, Map l) {
    final a = num0(l['amount']);
    final b = l['amount2'] == null ? null : num0(l['amount2']);
    final c = l['cur']?.toString();
    return b != null && b != a ? '${d.fmt(a, c)} to ${d.fmt(b, c)}' : d.fmt(a, c);
  }
}

/// Month names without a locale init (English only).
class DateFormatName {
  static const _m = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December'
  ];
  static String month(String mk) => _m[int.parse(mk.substring(5, 7)) - 1];
  static String short(String mk) => month(mk).substring(0, 3);
  static String full(String mk) => '${month(mk)} ${mk.substring(0, 4)}';
}
