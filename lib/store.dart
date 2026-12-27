import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'domain.dart';

class PaymentStore extends ChangeNotifier {
  PaymentStore._(this._db);
  final Database _db;
  Ledger data = const Ledger([], {});
  String currency = 'PEN';
  bool get hasSamples => data.services.any((s) => s.sample);

  static Future<PaymentStore> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final engine = factory ?? databaseFactory;
    final file =
        path ?? p.join(await engine.getDatabasesPath(), 'pagos.sqlite');
    final db = await engine.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute(
            '''CREATE TABLE services(
 id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, brand TEXT NOT NULL,
 category TEXT NOT NULL,start TEXT NOT NULL, price INTEGER NOT NULL CHECK(price>0),
 currency TEXT NOT NULL,period TEXT NOT NULL,status TEXT NOT NULL,sample INTEGER NOT NULL)''',
          );
          await db.execute(
            '''CREATE TABLE payments(
 service INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE, due TEXT NOT NULL,
 amount INTEGER NOT NULL CHECK(amount>0), paid INTEGER NOT NULL, PRIMARY KEY(service,due))''',
          );
          await db.execute(
            'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
        },
      ),
    );
    final store = PaymentStore._(db);
    await store._read();
    return store;
  }

  Future<void> _read() async {
    final snapshot = await _db.transaction((tx) async {
      final services = (await tx.query(
        'services',
        orderBy: 'id',
      )).map(Service.read).toList();
      final payments = <ChargeKey, Payment>{
        for (final r in await tx.query('payments'))
          (r['service'] as int, r['due'] as String): (
            price: r['amount'] as int,
            paid: r['paid'] == 1,
          ),
      };
      final settings = await tx.query(
        'settings',
        where: 'key=?',
        whereArgs: ['currency'],
      );
      return (
        Ledger(services, payments),
        settings.isEmpty ? 'PEN' : settings.single['value'] as String,
      );
    });
    data = snapshot.$1;
    currency = snapshot.$2;
    notifyListeners();
  }

  Future<void> _write(Future<void> Function(Transaction) body) async {
    await _db.transaction(body);
    await _read();
  }

  Future<void> _select(Transaction tx, String code) async {
    await tx.insert('settings', {
      'key': 'currency',
      'value': code,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> select(String code) => _write((tx) => _select(tx, code));
  Future<void> add(Service s) => _write((tx) async {
    await tx.insert('services', s.row());
    await _select(tx, s.currency);
  });
  Future<void> record(Charge c, {int? amount, bool? paid}) =>
      _write((tx) async {
        await tx.insert('payments', {
          'service': c.service.id,
          'due': keyDate(c.date),
          'amount': amount ?? c.amount,
          'paid': (paid ?? c.paid) ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      });
  Future<void> status(Service s, Status target) => _write((tx) async {
    await tx.update(
      'services',
      {'status': target.name},
      where: 'id=?',
      whereArgs: [s.id],
    );
  });
  Future<void> delete(Service s) => _write((tx) async {
    await tx.delete('services', where: 'id=?', whereArgs: [s.id]);
  });
  Future<void> clearSamples() => _write((tx) async {
    await tx.delete('services', where: 'sample=1');
  });
  Future<void> examples(DateTime today) => _write((tx) async {
    if ((await tx.query('services', limit: 1)).isNotEmpty) return;
    for (final c in previewCharges(today)) {
      final id = await tx.insert('services', c.service.row());
      if (c.paid) {
        await tx.insert('payments', {
          'service': id,
          'due': keyDate(c.date),
          'amount': c.amount,
          'paid': 1,
        });
      }
    }
    await _select(tx, 'USD');
  });
  Future<void> close() => _db.close();
}
