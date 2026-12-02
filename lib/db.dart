import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// One transaction. type: 'in' (Cash In) or 'out' (Expense).
class Txn {
  final String id;
  String type, category, note;
  double amount;
  DateTime at;
  final DateTime createdAt;
  double running = 0; // balance after this transaction
  Txn({required this.id, required this.type, required this.category,
      required this.note, required this.amount, required this.at, DateTime? createdAt})
      : createdAt = createdAt ?? DateTime.now();
  bool get isIn => type == 'in';
  factory Txn.fromMap(Map<String, Object?> m) => Txn(
      id: m['id'] as String, type: m['type'] as String, category: m['category'] as String,
      note: m['note'] as String, amount: (m['amount'] as num).toDouble(),
      at: DateTime.parse(m['at'] as String), createdAt: DateTime.parse(m['created_at'] as String));
}

class Summary {
  double balance = 0, cashIn = 0, expense = 0, todayIn = 0, todayOut = 0, monthIn = 0, monthOut = 0;
  List<Txn> recent = [];
}

/// Local SQLite database (works offline). Every row has sync_state so cloud sync can be added.
class Db {
  static late Database _db;
  static String newId() => const Uuid().v4();

  static Future<void> init() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationDocumentsDirectory();
    _db = await openDatabase(p.join(dir.path, 'expense_tracker.db'), version: 1,
        onCreate: (d, v) async {
      await d.execute('''CREATE TABLE transactions(
        id TEXT PRIMARY KEY, at TEXT NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '', amount REAL NOT NULL, created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL, deleted INTEGER NOT NULL DEFAULT 0,
        sync_state TEXT NOT NULL DEFAULT 'pending')''');
      await d.execute('CREATE INDEX idx_tx_at ON transactions(at)');
      await d.execute('CREATE TABLE categories(name TEXT NOT NULL, type TEXT NOT NULL, PRIMARY KEY(name,type))');
      await d.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      for (final c in ['Salary', 'Business', 'Received Money', 'Other Income']) {
        await d.insert('categories', {'name': c, 'type': 'in'});
      }
      for (final c in ['Food', 'Transport', 'Shopping', 'Bills', 'Mobile Recharge', 'Medical', 'Personal', 'Other Expenses']) {
        await d.insert('categories', {'name': c, 'type': 'out'});
      }
      await d.insert('settings', {'key': 'starting_balance', 'value': '0'});
    });
  }

  static Future<double> startingBalance() async {
    final r = await _db.query('settings', where: "key='starting_balance'");
    return r.isEmpty ? 0 : double.tryParse(r.first['value'] as String) ?? 0;
  }

  /// Balance is always computed (Starting + In - Out), so changing the starting balance can never corrupt it.
  static Future<void> setStartingBalance(double v) => _db.insert(
      'settings', {'key': 'starting_balance', 'value': v.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace);

  static Future<List<String>> categories(String type) async =>
      (await _db.query('categories', where: 'type=?', whereArgs: [type], orderBy: 'name'))
          .map((e) => e['name'] as String).toList();

  static Future<void> addCategory(String name, String type) => _db.insert(
      'categories', {'name': name, 'type': type}, conflictAlgorithm: ConflictAlgorithm.ignore);

  static Future<void> save(Txn t) => _db.insert('transactions', {
        'id': t.id, 'at': t.at.toIso8601String(), 'type': t.type, 'category': t.category,
        'note': t.note, 'amount': t.amount, 'created_at': t.createdAt.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(), 'deleted': 0, 'sync_state': 'pending'
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Soft delete (kept so it can be synced to the cloud later).
  static Future<void> delete(String id) => _db.update('transactions',
      {'deleted': 1, 'sync_state': 'pending', 'updated_at': DateTime.now().toIso8601String()},
      where: 'id=?', whereArgs: [id]);

  /// Newest first, each with its running balance.
  static Future<List<Txn>> all({String q = '', String? type}) async {
    final rows = await _db.query('transactions', where: 'deleted=0', orderBy: 'at ASC');
    var bal = await startingBalance();
    final list = <Txn>[];
    for (final r in rows) {
      final t = Txn.fromMap(r);
      bal += t.isIn ? t.amount : -t.amount;
      t.running = bal;
      list.add(t);
    }
    final ql = q.toLowerCase();
    return list.where((t) =>
        (type == null || t.type == type) &&
        (ql.isEmpty || t.note.toLowerCase().contains(ql) || t.category.toLowerCase().contains(ql))
    ).toList().reversed.toList();
  }

  static Future<Summary> summary() async {
    final s = Summary();
    final list = await all();
    final now = DateTime.now();
    for (final t in list) {
      final a = t.amount;
      if (t.isIn) { s.cashIn += a; } else { s.expense += a; }
      if (t.at.year == now.year && t.at.month == now.month) {
        if (t.isIn) { s.monthIn += a; } else { s.monthOut += a; }
        if (t.at.day == now.day) {
          if (t.isIn) { s.todayIn += a; } else { s.todayOut += a; }
        }
      }
    }
    s.balance = await startingBalance() + s.cashIn - s.expense;
    s.recent = list.take(5).toList();
    return s;
  }
}
