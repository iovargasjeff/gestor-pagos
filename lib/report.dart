import 'dart:math' as math;
import 'domain.dart';

typedef Bar = ({String title, String? brand, String category, int amount});

class PaymentReport {
  PaymentReport(this.ledger, this.month, this.code);
  final Ledger ledger;
  final DateTime month;
  final String code;
  final _months = <int, List<Charge>>{};
  late final difference = ((annual - prior) / 12).round();
  List<Charge> at(int offset) => _months.putIfAbsent(
    offset,
    () => ledger.month(monthOf(month, offset), code),
  );
  late final charges = at(0);
  late final series = List.generate(12, (i) => at(i - 9));
  // La proyección conserva el coste real de las excepciones ya registradas.
  late final forecast = List.generate(12, at).expand((x) => x).toList();
  late final annual = forecast.total;
  late final prior = List.generate(
    12,
    (i) => at(i - 12).total,
  ).fold<int>(0, (a, b) => a + b);
  late final average = (annual / 12).round();
  late final total = charges.total;
  String percent(int value) => '${(value * 100 / math.max(1, total)).round()}%';

  List<Bar> grouped({required bool byService}) {
    final map = <Object, Bar>{};
    for (final c in charges) {
      if (c.amount == null) continue;
      final s = c.service;
      final category = s.brand == 'chatgpt' ? 'IA' : s.category;
      final key = byService ? s.id : category;
      map[key] = (
        title: byService ? s.name : category,
        brand: byService ? s.brand : null,
        category: category,
        amount: (map[key]?.amount ?? 0) + c.amount!,
      );
    }
    return map.values.toList()..sort((a, b) => b.amount.compareTo(a.amount));
  }
}
