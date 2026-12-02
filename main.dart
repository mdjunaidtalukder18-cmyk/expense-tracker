import 'package:flutter/material.dart';
import 'db.dart';

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);
String taka(double v) => '৳${v.toStringAsFixed(2)}';
String two(int n) => n.toString().padLeft(2, '0');
String fmtDate(DateTime d) => '${two(d.day)}-${two(d.month)}-${d.year}';
String fmtTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Db.init();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, m, __) => MaterialApp(
            title: "Junaid's Daily Expense Tracker",
            debugShowCheckedModeBanner: false,
            themeMode: m,
            theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
            darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark, useMaterial3: true),
            home: const Home(),
          ));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  void changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      Dashboard(onChanged: changed),
      History(onChanged: changed),
      const Reports(),
      SettingsPage(onChanged: changed),
    ];
    const items = [
      ('Dashboard', Icons.dashboard),
      ('History', Icons.table_rows),
      ('Reports', Icons.bar_chart),
      ('Settings', Icons.settings),
    ];
    final width = MediaQuery.of(context).size.width;
    final wide = width >= 800;
    return Scaffold(
      appBar: AppBar(title: const Text("Junaid's Daily Expense Tracker")),
      body: wide
          ? Row(children: [
              NavigationRail(
                selectedIndex: tab,
                extended: width >= 1100,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: [
                  for (final it in items)
                    NavigationRailDestination(icon: Icon(it.$2), label: Text(it.$1)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: pages[tab]),
            ])
          : pages[tab],
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () async { if (await showTxnDialog(context) == true) changed(); },
          icon: const Icon(Icons.add), label: const Text('Add')),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [
                for (final it in items) NavigationDestination(icon: Icon(it.$2), label: it.$1),
              ],
            ),
    );
  }
}

Widget bar(double h, Color c) => Container(
    width: 12, height: h < 2 ? 2 : h,
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)));

/// Small bar chart: income (green) and expense (red) for the last 7 days.
Widget last7(List<Txn> all) {
  final now = DateTime.now();
  final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
  final ins = <double>[], outs = <double>[];
  for (final d in days) {
    double a = 0, b = 0;
    for (final t in all) {
      if (t.at.year == d.year && t.at.month == d.month && t.at.day == d.day) {
        if (t.isIn) { a += t.amount; } else { b += t.amount; }
      }
    }
    ins.add(a);
    outs.add(b);
  }
  final mx = [...ins, ...outs, 1.0].reduce((x, y) => x > y ? x : y);
  const names = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
  return Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Last 7 days', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SizedBox(height: 120, child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < 7; i++)
                Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    bar(ins[i] / mx * 90, Colors.green),
                    const SizedBox(width: 3),
                    bar(outs[i] / mx * 90, Colors.red),
                  ]),
                  const SizedBox(height: 4),
                  Text(names[days[i].weekday - 1], style: const TextStyle(fontSize: 11)),
                ]),
            ])),
      ])));
}

class Dashboard extends StatelessWidget {
  final VoidCallback onChanged;
  const Dashboard({super.key, required this.onChanged});

  Widget card(String title, double v, Color c) => SizedBox(
      width: 170,
      child: Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            Text(taka(v), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: c)),
          ]))));

  Future<(Summary, List<Txn>)> load() async => (await Db.summary(), await Db.all());

  @override
  Widget build(BuildContext context) => FutureBuilder<(Summary, List<Txn>)>(
      future: load(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final s = snap.data!.$1;
        final all = snap.data!.$2;
        final h = DateTime.now().hour;
        final greet = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
        const g = Colors.green, r = Colors.red;
        return Align(alignment: Alignment.topCenter, child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(padding: const EdgeInsets.all(12), children: [
              Text('$greet, Junaid', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Text(fmtDate(DateTime.now())),
              const SizedBox(height: 8),
              Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(padding: const EdgeInsets.all(20), child: Center(child: Column(children: [
                    const Text('Current Balance'),
                    Text(taka(s.balance), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                  ])))),
              Row(children: [
                Expanded(child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: g),
                    onPressed: () async { if (await showTxnDialog(context, presetType: 'in') == true) onChanged(); },
                    icon: const Icon(Icons.arrow_downward), label: const Text('Cash In'))),
                const SizedBox(width: 8),
                Expanded(child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: r),
                    onPressed: () async { if (await showTxnDialog(context, presetType: 'out') == true) onChanged(); },
                    icon: const Icon(Icons.arrow_upward), label: const Text('Expense'))),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                card('Total Cash In', s.cashIn, g), card('Total Expenses', s.expense, r),
                card("Today's Income", s.todayIn, g), card("Today's Expenses", s.todayOut, r),
                card('Monthly Income', s.monthIn, g), card('Monthly Expenses', s.monthOut, r),
              ]),
              last7(all),
              const SizedBox(height: 8),
              const Text('Recent Transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if (s.recent.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No transactions yet. Tap Add.')),
              for (final t in s.recent) TxnTile(t: t),
              const SizedBox(height: 80),
            ])));
      });
}

class Reports extends StatefulWidget {
  const Reports({super.key});
  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  static const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December'];
  void shift(int d) => setState(() => month = DateTime(month.year, month.month + d));

  Widget box(String t, double v, Color c) => Expanded(child: Card(child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text(taka(v), style: TextStyle(fontWeight: FontWeight.bold, color: c)),
      ]))));

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Txn>>(
      future: Db.all(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final list = snap.data!.where((t) => t.at.year == month.year && t.at.month == month.month).toList();
        double inc = 0, exp = 0;
        final cat = <String, double>{};
        final day = <int, List<double>>{};
        for (final t in list) {
          final d = day.putIfAbsent(t.at.day, () => [0.0, 0.0]);
          if (t.isIn) {
            inc += t.amount;
            d[0] += t.amount;
          } else {
            exp += t.amount;
            d[1] += t.amount;
            cat[t.category] = (cat[t.category] ?? 0) + t.amount;
          }
        }
        final cats = cat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final days = day.keys.toList()..sort((a, b) => b.compareTo(a));
        return Align(alignment: Alignment.topCenter, child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(padding: const EdgeInsets.all(12), children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => shift(-1)),
                Text('${names[month.month - 1]} ${month.year}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => shift(1)),
              ]),
              Row(children: [
                box('Income', inc, Colors.green),
                box('Expenses', exp, Colors.red),
                box('Savings', inc - exp, inc - exp >= 0 ? Colors.teal : Colors.red),
              ]),
              const SizedBox(height: 12),
              const Text('Expenses by category', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if (cats.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No expenses this month')),
              for (final e in cats) Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [Text(e.key), Text(taka(e.value))]),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: exp == 0 ? 0 : e.value / exp, minHeight: 8),
                  ])),
              const SizedBox(height: 12),
              const Text('Daily report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              for (final d in days) ListTile(
                  dense: true,
                  title: Text('${two(d)}-${two(month.month)}-${month.year}'),
                  trailing: Text('+${taka(day[d]![0])}   -${taka(day[d]![1])}')),
              const SizedBox(height: 80),
            ])));
      });
}

class TxnTile extends StatelessWidget {
  final Txn t;
  final VoidCallback? onTap, onDelete;
  const TxnTile({super.key, required this.t, this.onTap, this.onDelete});
  @override
  Widget build(BuildContext context) {
    final c = t.isIn ? Colors.green : Colors.red;
    return Card(child: ListTile(
      onTap: onTap,
      leading: CircleAvatar(backgroundColor: c.withOpacity(0.15),
          child: Icon(t.isIn ? Icons.arrow_downward : Icons.arrow_upward, color: c)),
      title: Text(t.note.isEmpty ? t.category : t.note),
      subtitle: Text('${t.category} • ${fmtDate(t.at)} ${fmtTime(t.at)}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${t.isIn ? '+' : '-'}${taka(t.amount)}', style: TextStyle(color: c, fontWeight: FontWeight.bold)),
          Text('Bal ${taka(t.running)}', style: const TextStyle(fontSize: 11)),
        ]),
        if (onDelete != null) IconButton(icon: const Icon(Icons.delete_outline), onPressed: onDelete),
      ]),
    ));
  }
}

class History extends StatefulWidget {
  final VoidCallback onChanged;
  const History({super.key, required this.onChanged});
  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  String q = '';
  String? type;

  Future<void> confirmDelete(Txn t) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text('${t.category}  ${taka(t.amount)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ]));
    if (ok == true) { await Db.delete(t.id); widget.onChanged(); }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => q = v))),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('All'), selected: type == null, onSelected: (_) => setState(() => type = null)),
          ChoiceChip(label: const Text('Cash In'), selected: type == 'in', onSelected: (_) => setState(() => type = 'in')),
          ChoiceChip(label: const Text('Expense'), selected: type == 'out', onSelected: (_) => setState(() => type = 'out')),
        ]),
        Expanded(child: FutureBuilder<List<Txn>>(
            future: Db.all(q: q, type: type),
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final list = snap.data!;
              if (list.isEmpty) return const Center(child: Text('No transactions'));
              return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: list.length,
                  itemBuilder: (_, i) => TxnTile(
                      t: list[i],
                      onTap: () async { if (await showTxnDialog(context, edit: list[i]) == true) widget.onChanged(); },
                      onDelete: () => confirmDelete(list[i])));
            })),
      ]);
}

Future<bool?> showTxnDialog(BuildContext context, {Txn? edit, String? presetType}) async {
  String type = edit?.type ?? presetType ?? 'out';
  String cat = edit?.category ?? '';
  DateTime at = edit?.at ?? DateTime.now();
  final amount = TextEditingController(text: edit == null ? '' : edit.amount.toString());
  final note = TextEditingController(text: edit?.note ?? '');
  String? err;
  var cats = await Db.categories(type);
  if (!cats.contains(cat)) cat = cats.first;
  if (!context.mounted) return null;
  return showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: Text(edit == null ? 'Add transaction' : 'Edit transaction'),
        content: SingleChildScrollView(child: SizedBox(width: 360, child: Column(mainAxisSize: MainAxisSize.min, children: [
          SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'in', label: Text('Cash In')),
                ButtonSegment(value: 'out', label: Text('Expense')),
              ],
              selected: {type},
              onSelectionChanged: (s) async {
                type = s.first;
                cats = await Db.categories(type);
                cat = cats.first;
                set(() {});
              }),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
              value: cat,
              decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
              items: [for (final c in cats) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => set(() => cat = v!)),
          const SizedBox(height: 12),
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Amount (৳)', errorText: err, border: const OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: note,
              decoration: const InputDecoration(labelText: 'Particulars', border: OutlineInputBorder())),
          TextButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text('${fmtDate(at)}  ${fmtTime(at)}'),
              onPressed: () async {
                final d = await showDatePicker(context: ctx, initialDate: at, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (d == null || !ctx.mounted) return;
                final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(at)) ?? TimeOfDay.fromDateTime(at);
                at = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                set(() {});
              }),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () async {
                final a = double.tryParse(amount.text.trim());
                if (a == null || a <= 0) { set(() => err = 'Enter a valid amount'); return; }
                await Db.save(Txn(id: edit?.id ?? Db.newId(), type: type, category: cat,
                    note: note.text.trim(), amount: a, at: at, createdAt: edit?.createdAt));
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Save')),
        ],
      )));
}

class SettingsPage extends StatefulWidget {
  final VoidCallback onChanged;
  const SettingsPage({super.key, required this.onChanged});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final start = TextEditingController();
  final cname = TextEditingController();
  String ctype = 'out';

  @override
  void initState() {
    super.initState();
    Db.startingBalance().then((v) => setState(() => start.text = v.toString()));
  }

  void msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Starting Balance', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: start, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(prefixText: '৳ ', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          FilledButton(onPressed: () async {
            final v = double.tryParse(start.text.trim());
            if (v == null) { msg('Enter a valid number'); return; }
            await Db.setStartingBalance(v);
            widget.onChanged();
            msg('Starting balance updated');
          }, child: const Text('Save')),
        ]),
        const Divider(height: 32),
        ValueListenableBuilder<ThemeMode>(valueListenable: themeMode, builder: (_, m, __) => SwitchListTile(
            title: const Text('Dark mode'), value: m == ThemeMode.dark,
            onChanged: (v) => themeMode.value = v ? ThemeMode.dark : ThemeMode.light)),
        const Divider(height: 32),
        const Text('Add Category', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'in', label: Text('Cash In')), ButtonSegment(value: 'out', label: Text('Expense'))],
            selected: {ctype}, onSelectionChanged: (s) => setState(() => ctype = s.first)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: cname, decoration: const InputDecoration(labelText: 'Category name', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          FilledButton(onPressed: () async {
            final n = cname.text.trim();
            if (n.isEmpty) return;
            await Db.addCategory(n, ctype);
            cname.clear();
            msg('Category added');
          }, child: const Text('Add')),
        ]),
        const SizedBox(height: 80),
      ]);
}
