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
    final pages = [const Dashboard(), History(onChanged: changed), SettingsPage(onChanged: changed)];
    return Scaffold(
      appBar: AppBar(title: const Text("Junaid's Daily Expense Tracker")),
      body: pages[tab],
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () async { if (await showTxnDialog(context) == true) changed(); },
          icon: const Icon(Icons.add), label: const Text('Add')),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.table_rows), label: 'History'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});

  Widget card(String title, double v, Color c) => SizedBox(
      width: 170,
      child: Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            Text(taka(v), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: c)),
          ]))));

  @override
  Widget build(BuildContext context) => FutureBuilder<Summary>(
      future: Db.summary(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final s = snap.data!;
        const g = Colors.green, r = Colors.red;
        return ListView(padding: const EdgeInsets.all(12), children: [
          Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
                const Text('Current Balance'),
                Text(taka(s.balance), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              ]))),
          Wrap(spacing: 8, runSpacing: 4, children: [
            card('Total Cash In', s.cashIn, g), card('Total Expenses', s.expense, r),
            card("Today's Income", s.todayIn, g), card("Today's Expenses", s.todayOut, r),
            card('Monthly Income', s.monthIn, g), card('Monthly Expenses', s.monthOut, r),
          ]),
          const SizedBox(height: 12),
          const Text('Recent Transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          if (s.recent.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No transactions yet. Tap Add.')),
          for (final t in s.recent) TxnTile(t: t),
          const SizedBox(height: 80),
        ]);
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

Future<bool?> showTxnDialog(BuildContext context, {Txn? edit}) async {
  String type = edit?.type ?? 'out';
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
