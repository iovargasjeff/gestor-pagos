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

  static Future<void> _tables(Database db) async {
    await db.execute(
      '''CREATE TABLE services(
 id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, brand TEXT NOT NULL,
 category TEXT NOT NULL,start TEXT NOT NULL, price INTEGER CHECK(price>0),
 currency TEXT NOT NULL,period TEXT NOT NULL,status TEXT NOT NULL,sample INTEGER NOT NULL)''',
    );
    await db.execute(
      '''CREATE TABLE payments(
 service INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE, due TEXT NOT NULL,
 amount INTEGER NOT NULL CHECK(amount>0), paid INTEGER NOT NULL, PRIMARY KEY(service,due))''',
    );
    await db.execute(
      '''CREATE TABLE rates(
      service INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
      since TEXT NOT NULL, amount INTEGER CHECK(amount>0), PRIMARY KEY(service,since))''',
    );
  }

  static Future<void> _upgrade(Database db, int old, int version) async {
    if (old >= 2) return;
    // sqflite ejecuta la migración completa en una transacción.
    // SQLite requiere reconstruir la tabla para admitir importes sin definir.
    await db.execute('ALTER TABLE payments RENAME TO payments_v1');
    await db.execute('ALTER TABLE services RENAME TO services_v1');
    await _tables(db);
    await db.execute(
      '''INSERT INTO services(id,name,brand,category,start,price,currency,period,status,sample)
      SELECT id,name,brand,category,start,price,currency,period,status,sample FROM services_v1''',
    );
    await db.execute(
      'INSERT INTO payments SELECT service,due,amount,paid FROM payments_v1',
    );
    if ((await db.rawQuery('PRAGMA foreign_key_check')).isNotEmpty) {
      throw StateError('Se detectaron pagos sin servicio');
    }
    await db.execute('DROP TABLE payments_v1');
    await db.execute('DROP TABLE services_v1');
  }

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
        version: 2,
        onUpgrade: _upgrade,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await _tables(db);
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
      final rates = <int, List<Rate>>{};
      for (final row in await tx.query('rates', orderBy: 'since')) {
        (rates[row['service'] as int] ??= []).add((
          from: DateTime.parse(row['since'] as String),
          amount: row['amount'] as int?,
        ));
      }
      final settings = await tx.query(
        'settings',
        where: 'key=?',
        whereArgs: ['currency'],
      );
      return (
        Ledger(services, payments, rates),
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
  Future<void> add(Service s, {int? firstAmount}) => _write((tx) async {
    if (s.price == null && s.period == Period.once) {
      throw ArgumentError('El pago único requiere un monto');
    }
    final id = await tx.insert('services', s.row());
    if (s.price == null && firstAmount != null) {
      await tx.insert('payments', {
        'service': id,
        'due': keyDate(s.start),
        'amount': firstAmount,
        'paid': 0,
      });
    }
    await _select(tx, s.currency);
  });
  Future<void> changeRate(Charge c, int? amount) => _write((tx) async {
    if (c.service.period == Period.once) throw ArgumentError('Pago único');
    final date = keyDate(c.date);
    await tx.delete(
      'rates',
      where: 'service=? AND since>=?',
      whereArgs: [c.service.id, date],
    );
    await tx.insert('rates', {
      'service': c.service.id,
      'since': date,
      'amount': amount,
    });
  });
  Future<void> record(Charge c, {int? amount, bool? paid}) =>
      _write((tx) async {
        if (amount == null && c.amount == null) {
          throw ArgumentError('Falta el monto del recibo');
        }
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
