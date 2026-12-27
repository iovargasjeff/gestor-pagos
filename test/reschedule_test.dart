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
    'Cerrar la lectura de los widgets deja abierta la conexión del calendario',
    () async {
      final dir = await Directory.systemTemp.createTemp('pagos_background');
      final path = '${dir.path}/pagos.sqlite';
      final foreground = await openPaymentStore(
        factory: databaseFactoryFfi,
        path: path,
      );
      addTearDown(() async {
        await foreground.close();
        await dir.delete(recursive: true);
      });
      await foreground.add(service(Period.monthly), firstAmount: 3100);
      final background = await openPaymentStore(
        factory: databaseFactoryFfi,
        path: path,
        singleInstance: false,
      );
      await background.close();
      final original = foreground.data.month(jan, 'PEN').single;
      expect(background.data.month(jan, 'PEN').single.key, original.key);
      await foreground.rescheduleMonthly(original, DateTime(2028, 1, 20));
      expect(foreground.data.month(feb, 'PEN').single.date.day, 20);
    },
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
      await old.execute('DROP TABLE monthly_days');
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
    'Una fecha mensual conserva el historial, las excepciones y la copia',
    () async {
      final dir = await Directory.systemTemp.createTemp('pagos_mensuales');
      final path = '${dir.path}/pagos.sqlite';
      Future<PaymentStore> open() =>
          openPaymentStore(factory: databaseFactoryFfi, path: path);
      var db = await open();
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      Charge bill(int month) =>
          db.data.month(DateTime(2028, month), 'PEN').single;
      await db.add(service(Period.monthly), firstAmount: 3100);
      await db.record(bill(1), paid: true);
      await db.changeRate(bill(2), 2900);
      await db.record(bill(3), amount: 3550);
      await db.record(bill(5), paid: true);
      await db.reschedule(bill(3), DateTime(2028, 3, 20));
      await db.reschedule(bill(6), DateTime(2028, 6, 18));
      await db.close();
      final old = await databaseFactoryFfi.openDatabase(path);
      await old.execute('DROP TABLE monthly_days');
      await old.setVersion(3);
      await old.close();
      db = await open();
      final original = bill(3);
      final edit = await db.rescheduleMonthly(original, original.date);
      expect(edit, isNotNull);
      await db.close();
      db = await open();
      expect(bill(1).date, jan);
      expect(bill(1).paid, isTrue);
      expect(bill(1).amount, 3100);
      expect(bill(2).date, feb);
      expect(bill(3).date.day, 20);
      expect(bill(3).key, original.key);
      expect(bill(3).amount, 3550);
      expect(bill(4).date.day, 20);
      expect(bill(4).amount, 2900);
      expect(bill(5).date.day, 31);
      expect(bill(5).paid, isTrue);
      expect(bill(6).date.day, 18);
      expect(bill(7).date.day, 20);
      expect(bill(7).amount, 2900);
      expect(
        overview(db.data, 'PEN', DateTime(2028, 4, 19), 1)['alerts'],
        hasLength(1),
      );
      expect(
        overview(db.data, 'PEN', DateTime(2028, 4, 29), 1)['alerts'],
        isEmpty,
      );

      final file = backup(db.data, db.currency);
      final malformed = jsonDecode(file) as Map<String, dynamic>;
      (malformed['monthlyDays'] as List).add([
        bill(3).service.id,
        '2028-04-30',
        32,
      ]);
      expect(() => parseBackup(jsonEncode(malformed)), throwsFormatException);
      await db.delete(bill(3).service);
      expect(db.data.monthlyDays, isEmpty);
      await db.restore(parseBackup(file));
      expect(bill(4).date.day, 20);
      expect(bill(5).date.day, 31);
      expect(await db.undoMonthlyDate(edit!), isTrue);
      expect(bill(3).date.day, 20);
      expect(bill(4).date.day, 30);
      expect(bill(6).date.day, 18);
      expect(db.data.monthlyDays, isEmpty);
    },
  );

  test(
    'El día 31 se recupera y deshacer restablece las reglas posteriores',
    () async {
      final db = await openPaymentStore(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await db.add(
        Service(
          name: 'Internet',
          brand: 'personal',
          category: 'Servicios',
          start: DateTime(2028, 1, 15),
          price: 5000,
          currency: 'PEN',
          period: Period.monthly,
        ),
      );
      Charge bill(int month) =>
          db.data.month(DateTime(2028, month), 'PEN').single;
      await db.rescheduleMonthly(bill(1), jan);
      expect(bill(2).date, feb);
      expect(bill(3).date, mar);
      expect(await db.rescheduleMonthly(bill(2), feb), isNull);
      await db.rescheduleMonthly(bill(4), DateTime(2028, 4, 8));
      final change = await db.rescheduleMonthly(bill(3), DateTime(2028, 3, 10));
      expect(bill(2).date, feb);
      expect(bill(4).date.day, 10);
      expect(bill(12).date.day, 10);
      expect(await db.undoMonthlyDate(change!), isTrue);
      expect(bill(3).date, mar);
      expect(bill(4).date.day, 8);
      expect(bill(12).date.day, 8);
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
