import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_pagos/domain.dart';
import 'package:gestor_pagos/bootstrap.dart';
import 'package:gestor_pagos/store.dart';
import 'package:gestor_pagos/report.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'Migrar v1 conserva pagos y admite cambios de monto desde una fecha',
    () async {
      sqfliteFfiInit();
      final dir = await Directory.systemTemp.createTemp('v1_pagos');
      final path = '${dir.path}/pagos.sqlite';
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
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
            await db.execute("INSERT INTO settings VALUES ('currency','USD')");
            await db.execute(
              "INSERT INTO services VALUES (14,'Luz','luz','Servicios','2026-12-31',4800,'USD','monthly','active',0)",
            );
            await db.execute(
              "INSERT INTO payments VALUES(14,'2026-12-31',5100,1)",
            );
          },
        ),
      );
      await old.close();
      Future<PaymentStore> open() =>
          openPaymentStore(factory: databaseFactoryFfi, path: path);
      var db = await open();
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      Charge bill(int month) =>
          db.data.month(DateTime(2027, month), db.currency).single;
      expect(db.currency, 'USD');
      expect(bill(0).paid, isTrue);
      expect(bill(0).amount, 5100);
      expect(bill(1).amount, 4800);
      await db.changeRate(bill(2), null);
      expect(bill(2).amount, isNull);
      expect(bill(2).date.day, 28);
      await expectLater(db.record(bill(2), paid: true), throwsArgumentError);
      await db.record(bill(2), amount: 3710, paid: true);
      await db.changeRate(bill(4), 6255);
      await db.close();
      db = await open();
      expect(bill(0).paid, isTrue);
      expect(bill(1).amount, 4800);
      expect(bill(2).amount, 3710);
      expect(bill(2).paid, isTrue);
      expect(bill(3).amount, isNull);
      expect(bill(4).amount, 6255);
      expect(bill(5).amount, 6255);
      await db.delete(bill(1).service);
      expect(db.data.rates, isEmpty);
      expect(db.data.payments, isEmpty);
    },
  );

  test('El controlador publica solo escrituras confirmadas', () async {
    sqfliteFfiInit();
    final db = await openPaymentStore(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    final seen = <(String, int)>[];
    db.addListener(() => seen.add((db.currency, db.data.services.length)));
    final start = DateTime(2027, 1);
    Service once(int? amount) => Service(
      name: 'Taller',
      brand: 'personal',
      category: 'Otros',
      start: start,
      currency: 'USD',
      period: Period.once,
      price: amount,
    );
    await expectLater(db.add(once(null)), throwsArgumentError);
    expect(seen, isEmpty);
    expect(db.currency, 'PEN');
    await db.add(once(720));
    expect(seen, [('USD', 1)]);
    expect(db.data.month(start, db.currency).total, 720);
  });

  test('La proyección separa monedas, excepciones y montos pendientes', () {
    final start = DateTime(2027, 1, 31);
    Service item(int id, int? price, String code) => Service(
      id: id,
      name: 'Servicio $id',
      brand: 'personal',
      category: 'Otros',
      start: start,
      currency: code,
      period: Period.monthly,
      price: price,
    );
    final ledger = Ledger(
      [item(1, 1200, 'PEN'), item(2, null, 'PEN'), item(3, 700, 'USD')],
      {(2, keyDate(start)): (price: 600, paid: true)},
    );
    final report = PaymentReport(ledger, start, 'PEN');
    expect(report.total, 1800);
    expect(report.series[9].total, report.total);
    expect(report.annual, 15000);
    expect(report.average, 1250);
    expect(report.forecast.missing, 11);
    expect(report.prior, 0);
    expect(report.grouped(byService: false).single.amount, 1800);
    expect(report.grouped(byService: true).map((e) => e.amount), [1200, 600]);
    expect(PaymentReport(ledger, start, 'USD').annual, 8400);
  });

  test('El primer recibo no se traslada al siguiente mes', () async {
    sqfliteFfiInit();
    final db = await openPaymentStore(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    final start = DateTime(2027, 1, 10);
    for (final (name, price, period) in [
      ('Luz', null, Period.monthly),
      ('Fijo', 4500, Period.monthly),
      ('Una vez', 300, Period.once),
    ]) {
      await db.add(
        Service(
          name: name,
          brand: 'personal',
          category: 'Otros',
          start: start,
          currency: 'PEN',
          period: period,
          price: price,
        ),
        firstAmount: price == null ? 8630 : null,
      );
    }
    expect(db.data.month(start, 'PEN').total, 13430);
    final next = db.data.month(monthOf(start, 1), 'PEN');
    expect(next.length, 2);
    expect(next.missing, 1);
    expect(next.total, 4500);
    expect(next.first.displayAmount, 'Por definir');
  });
  test('Céntimos y recurrencia conservan el día original', () {
    expect(parsePrice('9,9'), 990);
    expect(parsePrice('10.999'), isNull);
    final end = Service(
      name: 'Luz',
      brand: 'luz',
      category: 'Servicios',
      price: 3200,
      start: DateTime(2024, 1, 31),
      currency: 'PEN',
      period: Period.monthly,
    );
    expect(end.dates(DateTime(2024, 2)).single.day, 29);
    expect(end.dates(DateTime(2024, 3)).single.day, 31);
    expect(end.dates(DateTime(2025, 2)).single.day, 28);
  });
  test(
    'SQLite real conserva recibos variables, grupos y pagos al reabrir',
    () async {
      sqfliteFfiInit();
      final dir = await Directory.systemTemp.createTemp('pagos_sql');
      final path = '${dir.path}/local.db';
      Future<PaymentStore> open() =>
          openPaymentStore(factory: databaseFactoryFfi, path: path);
      var db = await open();
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      final month = DateTime(2026, 12);
      for (final (i, price) in [1200, 299, 1299, 1600, 1799, 1199].indexed) {
        await db.add(
          Service(
            name: 'Pago $i',
            brand: 'agua',
            category: 'Servicios',
            start: DateTime(2026, 12, [2, 6, 24, 24, 24, 28][i]),
            price: price,
            currency: 'USD',
            period: Period.monthly,
          ),
        );
      }
      for (final c in db.data.month(month, 'USD').take(2)) {
        await db.record(c, paid: true);
      }
      final pending = db.data.month(month, 'USD').where((c) => !c.paid);
      expect(pending.total, 5897);
      expect(pending.grouped[24]!.total, 4698);
      expect(db.data.month(DateTime(2027, 1), 'USD').total, 7396);
      await db.record(pending.first, amount: 8499, paid: true);
      await db.status(pending.first.service, Status.canceled);
      await db.close();
      db = await open();
      expect(db.currency, 'USD');
      expect(db.data.month(month, 'PEN'), isEmpty);
      expect(db.data.month(month, 'USD').where((c) => c.paid).total, 9998);
      expect(db.data.month(DateTime(2027, 1), 'USD').total, 7396 - 1299);
      await db.delete(db.data.services[2]);
      expect(db.data.payments.length, 2);
    },
  );
}
