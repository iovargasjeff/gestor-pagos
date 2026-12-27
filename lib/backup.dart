import 'dart:convert';
import 'domain.dart';
import 'repository.dart';

String backup(Ledger data, String currency) => jsonEncode({
  'format': 'gestor-pagos/1',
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
  'rates': [
    for (final e in data.rates.entries)
      for (final r in e.value) [e.key, keyDate(r.from), r.amount],
  ],
});

PaymentSnapshot parseBackup(String raw) {
  final doc = jsonDecode(raw) as Map<String, dynamic>;
  void check(bool ok) {
    if (!ok) throw const FormatException('Copia inválida');
  }

  check(doc['format'] == 'gestor-pagos/1');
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
    check(services[id]!.dates(day).contains(day));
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
  return (
    data: Ledger(services.values.toList(), payments, rates),
    currency: currency(doc['currency']),
  );
}
