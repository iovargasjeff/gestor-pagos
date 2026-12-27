import 'dart:convert';
import 'domain.dart';
import 'repository.dart';

String backup(Ledger data, String currency) => jsonEncode({
  'format': data.monthlyDays.isNotEmpty
      ? 'gestor-pagos/3'
      : data.moves.isNotEmpty
      ? 'gestor-pagos/2'
      : 'gestor-pagos/1',
  'created': DateTime.now().toUtc().toIso8601String(),
  'currency': currency,
  'services': [
    for (final s in data.services)
      {
        'id': s.id,
        'name': s.name,
        'brand': s.brand,
        'category': s.category,
        'start': keyDate(s.start),
        'price': s.price,
        'currency': s.currency,
        'period': s.period.name,
        'status': s.status.name,
        'sample': s.sample,
      },
  ],
  'payments': [
    for (final e in data.payments.entries)
      [e.key.$1, e.key.$2, e.value.price, e.value.paid],
  ],
  if (data.moves.isNotEmpty || data.monthlyDays.isNotEmpty)
    'moves': [
      for (final e in data.moves.entries)
        [e.key.$1, e.key.$2, keyDate(e.value)],
    ],
  'rates': [
    for (final e in data.rates.entries)
      for (final r in e.value) [e.key, keyDate(r.from), r.amount],
  ],
  if (data.monthlyDays.isNotEmpty)
    'monthlyDays': [
      for (final entry in data.monthlyDays.entries)
        for (final rule in entry.value)
          [entry.key, keyDate(rule.from), rule.day],
    ],
});

PaymentSnapshot parseBackup(String raw) {
  final doc = jsonDecode(raw) as Map<String, dynamic>;
  void check(bool ok) {
    if (!ok) throw const FormatException('Copia inválida');
  }

  final hasMonthlyDays = doc['format'] == 'gestor-pagos/3';
  final hasMoves = hasMonthlyDays || doc['format'] == 'gestor-pagos/2';
  check(hasMoves || doc['format'] == 'gestor-pagos/1');
  String currency(String c) {
    check(currencies.contains(c));
    return c;
  }

  DateTime date(String d) {
    final v = DateTime.parse(d);
    check(keyDate(v) == d && v.year >= 1900 && v.year <= 2200);
    return v;
  }

  int amount(int n) {
    check(n > 0 && n <= 99999999999);
    return n;
  }

  final services = <int, Service>{};
  for (final r in doc['services'] as List) {
    final int id = r['id'];
    check(
      id > 0 &&
          !services.containsKey(id) &&
          (r['name'] as String).trim().isNotEmpty,
    );
    final period = Period.values.byName(r['period']);
    check(period != Period.once || r['price'] != null);
    services[id] = Service(
      id: id,
      name: r['name'],
      brand: r['brand'],
      category: r['category'],
      start: date(r['start']),
      price: r['price'] == null ? null : amount(r['price']),
      currency: currency(r['currency']),
      period: period,
      status: Status.values.byName(r['status']),
      sample: r['sample'],
    );
  }
  final payments = <ChargeKey, Payment>{};
  final rates = <int, List<Rate>>{};
  void valid(int id, String d) {
    final day = date(d);
    check(services[id]?.dates(day).contains(day) ?? false);
  }

  for (final r in doc['payments'] as List) {
    valid(r[0], r[1]);
    final ChargeKey key = (r[0], r[1]);
    check(!payments.containsKey(key));
    payments[key] = (price: amount(r[2]), paid: r[3] as bool);
  }
  for (final r in doc['rates'] as List) {
    valid(r[0], r[1]);
    final list = rates[r[0]] ??= [];
    final from = date(r[1]);
    check(list.isEmpty || list.last.from.isBefore(from));
    list.add((from: from, amount: r[2] == null ? null : amount(r[2])));
  }
  final moves = <ChargeKey, DateTime>{};
  if (hasMoves) {
    check(doc['moves'] is List);
    for (final r in doc['moves'] as List) {
      check(
        r is List &&
            r.length == 3 &&
            r[0] is int &&
            r[1] is String &&
            r[2] is String,
      );
      valid(r[0], r[1]);
      final ChargeKey key = (r[0], r[1]);
      check(!moves.containsKey(key) && (hasMonthlyDays || r[1] != r[2]));
      moves[key] = date(r[2]);
    }
  }
  final monthlyDays = <int, List<MonthlyDay>>{};
  if (hasMonthlyDays) {
    check(doc['monthlyDays'] is List);
    for (final row in doc['monthlyDays'] as List) {
      check(
        row is List &&
            row.length == 3 &&
            row[0] is int &&
            row[1] is String &&
            row[2] is int,
      );
      final int id = row[0];
      final int day = row[2];
      valid(id, row[1]);
      check(services[id]?.period == Period.monthly && day >= 1 && day <= 31);
      final from = date(row[1]);
      final rules = monthlyDays[id] ??= [];
      check(rules.isEmpty || rules.last.from.isBefore(from));
      rules.add((from: from, day: day));
    }
  }
  return (
    data: Ledger(services.values.toList(), payments, rates, moves, monthlyDays),
    currency: currency(doc['currency']),
  );
}
