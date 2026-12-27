import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_pagos/domain.dart';
import 'package:gestor_pagos/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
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
          PaymentStore.open(factory: databaseFactoryFfi, path: path);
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
