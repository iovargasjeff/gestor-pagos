import 'dart:io' show Platform;

import 'repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'domain.dart';

class SqlitePaymentRepository implements PaymentRepository {
  SqlitePaymentRepository._(this._db);
  final Database _db;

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

  static Future<void> _moves(Database db) => db.execute(
    '''CREATE TABLE moves(
      service INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
      due TEXT NOT NULL, destination TEXT NOT NULL, PRIMARY KEY(service,due))''',
  );

  static Future<void> _monthlyDays(Database db) =>
      db.execute('''CREATE TABLE monthly_days(
      service INTEGER NOT NULL REFERENCES services(id) ON DELETE CASCADE,
      since TEXT NOT NULL, day INTEGER NOT NULL CHECK(day BETWEEN 1 AND 31),
      PRIMARY KEY(service,since))''');

  static Future<void> _upgrade(Database db, int old, int version) async {
    if (old < 2) await _migrateAmounts(db);
    if (old < 3) await _moves(db);
    if (old < 4) await _monthlyDays(db);
  }

  static Future<void> _migrateAmounts(Database db) async {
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

  static Future<SqlitePaymentRepository> open({
    DatabaseFactory? factory,
    String? path,
    bool singleInstance = true,
  }) async {
    if (factory == null && Platform.isAndroid) {
      // Sqflite comparte el ejecutor entre motores. Con un solo hilo, una
      // conexión que espere un bloqueo puede impedir que la otra lo libere.
      // ignore: deprecated_member_use
      final options = SqfliteOptions()..androidThreadCount = 2;
      // ignore: deprecated_member_use
      await Sqflite.devSetOptions(options);
    }
    final engine = factory ?? databaseFactory;
    final file =
        path ?? p.join(await engine.getDatabasesPath(), 'pagos.sqlite');
    final db = await engine.openDatabase(
      file,
      options: OpenDatabaseOptions(
        version: 4,
        singleInstance: singleInstance,
        onUpgrade: _upgrade,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await _tables(db);
          await _moves(db);
          await _monthlyDays(db);
          await db.execute(
            'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
        },
      ),
    );
    return SqlitePaymentRepository._(db);
  }

  @override
  Future<PaymentSnapshot> read() => _db.transaction((tx) async {
    final services = (await tx.query(
      'services',
      orderBy: 'id',
    )).map(_readService).toList();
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
    final moves = <ChargeKey, DateTime>{
      for (final r in await tx.query('moves'))
        (r['service'] as int, r['due'] as String): DateTime.parse(
          r['destination'] as String,
        ),
    };
    final monthlyDays = <int, List<MonthlyDay>>{};
    for (final row in await tx.query('monthly_days', orderBy: 'since')) {
      (monthlyDays[row['service'] as int] ??= []).add(_monthlyDay(row));
    }
    final settings = await tx.query(
      'settings',
      where: 'key=?',
      whereArgs: ['currency'],
    );
    return (
      data: Ledger(services, payments, rates, moves, monthlyDays),
      currency: settings.isEmpty ? 'PEN' : settings.single['value'] as String,
    );
  });

  Future<void> _select(Transaction tx, String code) async {
    await tx.insert('settings', {
      'key': 'currency',
      'value': code,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> select(String code) =>
      _db.transaction<void>((tx) => _select(tx, code));

  @override
  Future<void> add(Service s, {int? firstAmount}) =>
      _db.transaction<void>((tx) async {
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

  @override
  Future<void> reschedule(Charge c, DateTime date) =>
      _db.transaction((tx) async {
        final rules = await _rules(tx, c.service.id);
        final planned = monthlyDate(c.scheduled, rules);
        await _setMove(tx, c.key, date == planned ? null : date);
      });

  @override
  Future<MonthlyDateEdit?> rescheduleMonthly(Charge c, DateTime date) =>
      _db.transaction((tx) async {
        final (id, since) = c.key;
        final rules = await _rules(tx, id);
        final previousMove = await _readMove(tx, c.key);
        if (previousMove == null && date == monthlyDate(c.scheduled, rules)) {
          return null;
        }

        // Conservar la fecha de otros recibos ya pagados, aunque coincida
        // con su vencimiento original.
        final preservedDates = <String, DateTime>{};
        final paid = await tx.rawQuery(
          '''SELECT p.due FROM payments p
          LEFT JOIN moves m ON m.service=p.service AND m.due=p.due
          WHERE p.service=? AND p.due>? AND p.paid=1 AND m.due IS NULL''',
          [id, since],
        );
        for (final row in paid) {
          final due = row['due'] as String;
          final scheduled = DateTime.parse(due);
          final oldDate = monthlyDate(scheduled, rules);
          final newDate = monthlyDate(scheduled, [
            (from: c.scheduled, day: date.day),
          ]);
          if (oldDate != newDate) {
            await _setMove(tx, (id, due), oldDate);
            preservedDates[due] = oldDate;
          }
        }
        await _replaceRules(tx, c.key, [(from: c.scheduled, day: date.day)]);
        await _setMove(tx, c.key, null);
        return (
          key: c.key,
          day: date.day,
          previousRules: rules
              .where((rule) => !rule.from.isBefore(c.scheduled))
              .toList(),
          previousMove: previousMove,
          preservedDates: preservedDates,
        );
      });

  @override
  Future<bool> undoMonthlyDate(MonthlyDateEdit edit) => _db.transaction((
    tx,
  ) async {
    final (id, since) = edit.key;
    final from = DateTime.parse(since);
    final rules = await _rules(tx, id);
    final affected = rules.where((rule) => !rule.from.isBefore(from)).toList();
    if (affected.length != 1 ||
        affected.single != (from: from, day: edit.day) ||
        await _readMove(tx, edit.key) != null) {
      return false;
    }
    for (final entry in edit.preservedDates.entries) {
      if (await _readMove(tx, (id, entry.key)) != entry.value) return false;
    }
    await _replaceRules(tx, edit.key, edit.previousRules);
    await _setMove(tx, edit.key, edit.previousMove);
    for (final due in edit.preservedDates.keys) {
      await _setMove(tx, (id, due), null);
    }
    return true;
  });

  Future<List<MonthlyDay>> _rules(Transaction tx, int id) async =>
      (await tx.query(
        'monthly_days',
        where: 'service=?',
        whereArgs: [id],
        orderBy: 'since',
      )).map(_monthlyDay).toList();

  Future<void> _replaceRules(
    Transaction tx,
    ChargeKey key,
    List<MonthlyDay> rules,
  ) async {
    final (id, since) = key;
    await tx.delete(
      'monthly_days',
      where: 'service=? AND since>=?',
      whereArgs: [id, since],
    );
    for (final rule in rules) {
      await tx.insert('monthly_days', {
        'service': id,
        'since': keyDate(rule.from),
        'day': rule.day,
      });
    }
  }

  Future<DateTime?> _readMove(Transaction tx, ChargeKey key) async {
    final rows = await tx.query(
      'moves',
      columns: ['destination'],
      where: 'service=? AND due=?',
      whereArgs: [key.$1, key.$2],
    );
    return rows.isEmpty
        ? null
        : DateTime.parse(rows.single['destination'] as String);
  }

  Future<void> _setMove(Transaction tx, ChargeKey key, DateTime? date) async {
    final (id, due) = key;
    if (date == null) {
      await tx.delete(
        'moves',
        where: 'service=? AND due=?',
        whereArgs: [id, due],
      );
      return;
    }
    await tx.insert('moves', {
      'service': id,
      'due': due,
      'destination': keyDate(date),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> changeRate(Charge c, int? amount) =>
      _db.transaction<void>((tx) async {
        if (c.service.period == Period.once) throw ArgumentError('Pago único');
        final date = c.key.$2;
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

  @override
  Future<void> record(Charge c, {int? amount, bool? paid}) =>
      _db.transaction<void>((tx) async {
        if (amount == null && c.amount == null) {
          throw ArgumentError('Falta el monto del recibo');
        }
        await tx.insert('payments', {
          'service': c.service.id,
          'due': c.key.$2,
          'amount': amount ?? c.amount,
          'paid': (paid ?? c.paid) ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      });

  @override
  Future<void> status(Service s, Status target) =>
      _db.transaction<void>((tx) async {
        await tx.update(
          'services',
          {'status': target.name},
          where: 'id=?',
          whereArgs: [s.id],
        );
      });

  @override
  Future<void> delete(Service s) => _db.transaction<void>((tx) async {
    await tx.delete('services', where: 'id=?', whereArgs: [s.id]);
  });

  @override
  Future<void> clearSamples() => _db.transaction<void>((tx) async {
    await tx.delete('services', where: 'sample=1');
  });

  @override
  Future<void> examples(DateTime today) => _db.transaction<void>((tx) async {
    if ((await tx.query('services', limit: 1)).isNotEmpty) return;
    for (final c in previewCharges(today)) {
      final id = await tx.insert('services', c.service.row());
      if (c.paid) {
        await tx.insert('payments', {
          'service': id,
          'due': c.key.$2,
          'amount': c.amount,
          'paid': 1,
        });
      }
    }
    await _select(tx, 'USD');
  });

  @override
  Future<void> replace(PaymentSnapshot snapshot) => _db.transaction((tx) async {
    await tx.delete('services');
    for (final s in snapshot.data.services) {
      await tx.insert('services', {'id': s.id, ...s.row()});
    }
    for (final e in snapshot.data.payments.entries) {
      await tx.insert('payments', {
        'service': e.key.$1,
        'due': e.key.$2,
        'amount': e.value.price,
        'paid': e.value.paid ? 1 : 0,
      });
    }
    for (final e in snapshot.data.moves.entries) {
      await tx.insert('moves', {
        'service': e.key.$1,
        'due': e.key.$2,
        'destination': keyDate(e.value),
      });
    }
    for (final e in snapshot.data.rates.entries) {
      for (final r in e.value) {
        await tx.insert('rates', {
          'service': e.key,
          'since': keyDate(r.from),
          'amount': r.amount,
        });
      }
    }
    for (final entry in snapshot.data.monthlyDays.entries) {
      for (final rule in entry.value) {
        await tx.insert('monthly_days', {
          'service': entry.key,
          'since': keyDate(rule.from),
          'day': rule.day,
        });
      }
    }
    await _select(tx, snapshot.currency);
  });

  @override
  Future<void> close() => _db.close();
}

MonthlyDay _monthlyDay(Map<String, Object?> row) =>
    (from: DateTime.parse(row['since'] as String), day: row['day'] as int);

extension _Rows on Service {
  Map<String, Object?> row() => {
    'name': name,
    'brand': brand,
    'category': category,
    'start': keyDate(start),
    'price': price,
    'currency': currency,
    'period': period.name,
    'status': status.name,
    'sample': sample ? 1 : 0,
  };
}

Service _readService(Map<String, Object?> r) => Service(
  id: r['id'] as int,
  name: r['name'] as String,
  brand: r['brand'] as String,
  category: r['category'] as String,
  start: DateTime.parse(r['start'] as String),
  price: r['price'] as int?,
  currency: r['currency'] as String,
  period: Period.values.byName(r['period'] as String),
  status: Status.values.byName(r['status'] as String),
  sample: r['sample'] == 1,
);
