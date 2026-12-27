import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_pagos/backup.dart';
import 'package:gestor_pagos/bootstrap.dart';
import 'package:gestor_pagos/device.dart';
import 'package:gestor_pagos/domain.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final day = DateTime(2027, 1, 1);
  Service bill(int id, String currency) => Service(
    id: id,
    name: 'Pago $id',
    brand: 'personal',
    category: 'Otros',
    start: day,
    price: 1300,
    currency: currency,
    period: Period.monthly,
  );
  test('Aviso cruza de año, descarta pagados y separa moneda del widget', () {
    final ledger = Ledger(
      [bill(1, 'PEN'), bill(2, 'USD'), bill(3, 'USD')],
      {(2, keyDate(day)): (price: 1300, paid: true)},
    );
    final data = overview(ledger, 'PEN', DateTime(2026, 12, 30), 2);
    expect(data['alerts'], hasLength(2));
    expect(data['upcoming'], everyElement(contains('Pago 1')));
    expect(overview(ledger, 'USD', day, 0)['balance'], money(1300, 'USD'));
    expect(overview(ledger, 'USD', day, 0)['alerts'], data['alerts']);
  });
  test(
    'Una copia recupera reglas, historial, moneda y servicios en SQLite',
    () async {
      sqfliteFfiInit();
      final db = await openPaymentStore(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await db.add(bill(1, 'USD'));
      final charge = db.data.month(day, 'USD').single;
      await db.record(charge, paid: true, amount: 1320);
      await db.changeRate(db.data.month(monthOf(day, 1), 'USD').single, null);
      final file = backup(db.data, db.currency);
      await db.delete(charge.service);
      await db.select('PEN');
      await db.restore(parseBackup(file));
      expect(db.currency, 'USD');
      expect(db.data.month(day, 'USD').single.paid, isTrue);
      expect(db.data.month(day, 'USD').single.amount, 1320);
      expect(db.data.month(monthOf(day, 1), 'USD').missing, 1);
      expect(
        () => parseBackup(file.replaceFirst('gestor-pagos/1', 'bad')),
        throwsFormatException,
      );
      await expectLater(
        db.restore((
          currency: 'PEN',
          data: Ledger([bill(1, 'PEN'), bill(1, 'USD')], {}),
        )),
        throwsA(anything),
      );
      expect(db.currency, 'USD');
      await db.select('USD');
      expect(db.data.month(day, 'USD').single.paid, isTrue);
    },
  );
}
