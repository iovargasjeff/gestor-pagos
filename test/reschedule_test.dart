import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_pagos/backup.dart';
import 'package:gestor_pagos/bootstrap.dart';
import 'package:gestor_pagos/device.dart';
import 'package:gestor_pagos/domain.dart';
import 'package:gestor_pagos/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  final jan = DateTime(2028, 1, 31);
  final feb = DateTime(2028, 2, 29);
  final mar = DateTime(2028, 3, 31);
  Service service(Period period) => Service(
    name: 'Luz',
    brand: 'luz',
    category: 'Servicios',
    start: jan,
    currency: 'PEN',
    period: period,
    price: period == Period.monthly ? null : 2000,
  );

  test(
    'SQLite v2 conserva el historial y distingue dos recibos del mismo día',
    () async {
      final dir = await Directory.systemTemp.createTemp('pagos_fecha');
      final path = '${dir.path}/pagos.sqlite';
      Future<PaymentStore> open() =>
          openPaymentStore(factory: databaseFactoryFfi, path: path);
      var db = await open();
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      List<Charge> month(DateTime day) => db.data.month(day, 'PEN');
      await db.add(service(Period.monthly), firstAmount: 3100);
      await db.record(month(jan).single, paid: true);
      await db.changeRate(month(feb).single, 4800);
      await db.close();
      // Reconstruir v2 con pagos y tarifas, antes de la tabla de cambios de fecha.
      final old = await databaseFactoryFfi.openDatabase(path);
      await old.execute('DROP TABLE moves');
      await old.setVersion(2);
      await old.close();
      db = await open();
      final first = month(jan).single;
      await db.reschedule(first, feb);
      expect(month(jan), isEmpty);
      expect(month(feb).map((c) => c.date), [feb, feb]);
      expect(month(feb).map((c) => c.amount), [3100, 4800]);
      expect(month(feb).first.paid, isTrue);
      expect(month(feb).last.paid, isFalse);
      expect(month(feb).first.key, first.key);
      expect(month(feb).last.key, isNot(first.key));
      await db.record(month(feb).first, amount: 3333);
      await db.close();
      db = await open();
      expect(month(feb).first.amount, 3333);
      expect(month(mar).single.amount, 4800);
      await db.reschedule(month(feb).first, mar);
      expect(month(feb).single.amount, 4800);
      expect(month(mar).first.amount, 3333);
      await db.reschedule(month(mar).first, jan);
      expect(db.data.moves, isEmpty);
      expect(month(jan).single.paid, isTrue);
      expect(month(mar).single.date, mar);
    },
  );

  test(
    'Un pago único cambia de año y se refleja en los avisos y la copia',
    () async {
      final db = await openPaymentStore(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await db.add(service(Period.once));
      final first = db.data.month(jan, 'PEN').single;
      final moved = DateTime(2027, 12, 31);
      await db.reschedule(first, moved);
      expect(overview(db.data, 'PEN', jan, 0)['alerts'], isEmpty);
      final info = overview(db.data, 'PEN', DateTime(2027, 12, 30), 1);
      expect(info['alerts'], hasLength(1));
      expect(info['upcoming'], [startsWith('31 dic')]);
      final file = backup(db.data, db.currency);
      await db.delete(first.service);
      expect(db.data.moves, isEmpty);
      await db.restore(parseBackup(file));
      expect(db.data.month(jan, 'PEN'), isEmpty);
      expect(db.data.month(moved, 'PEN').single.date, moved);
      final doc = jsonDecode(file);
      for (final row in [
        [first.service.id, '2028-01-30', '2028-01-02'],
        [first.service.id, '2028-01-31', '2028-02-31'],
        [first.service.id, '2028-01-31', '2027-12-31'],
        [1000, '2028-01-31', '2027-12-31'],
      ]) {
        final invalid = {
          ...doc as Map,
          'moves': [...doc['moves'] as List, row],
        };
        expect(() => parseBackup(jsonEncode(invalid)), throwsFormatException);
      }
    },
  );

  test('Cambiar una fecha semanal conserva la serie y su tarifa', () async {
    final db = await openPaymentStore(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await db.add(service(Period.weekly));
    final first = db.data.month(jan, 'PEN').single;
    await db.reschedule(first, DateTime(2028, 2, 15));
    List<Charge> bills() => db.data.month(feb, 'PEN');
    expect(bills().map((c) => c.date.day), [7, 14, 15, 21, 28]);
    await db.changeRate(bills()[2], 1500);
    expect(bills().map((c) => c.amount), everyElement(1500));
    expect(db.data.rates.values.single.single.from, jan);
  });
}
