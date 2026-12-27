import 'dart:math' as math;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime monthOf(DateTime d, [int offset = 0]) =>
    DateTime(d.year, d.month + offset);
int monthDistance(DateTime a, DateTime b) =>
    (b.year - a.year) * 12 + b.month - a.month;
String keyDate(DateTime d) => d.toIso8601String().substring(0, 10);
int daysIn(DateTime month) => DateTime(month.year, month.month + 1, 0).day;
const currencies = ['PEN', 'USD'];
String money(int cents, String currency) =>
    '${currency == 'PEN' ? 'S/ ' : r'$'}${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

int? parsePrice(String text) {
  final match = RegExp(
    r'^(\d{1,9})(?:[.,](\d{0,2}))?$',
  ).firstMatch(text.trim());
  if (match == null) return null;
  final n =
      int.parse(match[1]!) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return n > 0 ? n : null;
}

enum Period {
  once('Una vez'),
  weekly('Semanal'),
  monthly('Mensual'),
  yearly('Anual');

  const Period(this.label);
  final String label;
}

enum Status { active, paused, canceled }

class Service {
  const Service({
    this.id = 0,
    required this.name,
    required this.brand,
    required this.category,
    required this.start,
    required this.price,
    required this.currency,
    required this.period,
    this.status = Status.active,
    this.sample = false,
  });
  final int id;
  // Un importe nulo deja cada vencimiento por definir.
  final int? price;
  final String name, brand, currency, category;
  final Period period;
  final DateTime start;
  final Status status;
  final bool sample;
  Iterable<DateTime> dates(DateTime month) sync* {
    final offset = monthDistance(start, month);
    if (offset < 0) return;
    switch (period) {
      case Period.once:
        if (offset == 0) yield start;
      case Period.yearly:
      case Period.monthly:
        if (period == Period.monthly || offset % 12 == 0) {
          yield DateTime(
            month.year,
            month.month,
            math.min(start.day, daysIn(month)),
          );
        }
      case Period.weekly:
        final first = 1 + (start.weekday - monthOf(month).weekday) % 7;
        for (var i = first; i <= daysIn(month); i += 7) {
          final d = DateTime(month.year, month.month, i);
          if (!d.isBefore(start)) yield d;
        }
    }
  }
}

typedef ChargeKey = (int, String);
typedef Payment = ({int price, bool paid});

// C415 y C854. Solo se escriben si se solicita cargar el ejemplo.
List<Charge> previewCharges(DateTime today) {
  const demo = [
    ('Google One', 'google-one', 'Nube', 6, 299),
    ('Dropbox', 'dropbox', 'Nube', 24, 1199),
    ('Spotify', 'spotify', 'Música', 18, 1299),
    ('Figma', 'figma', 'Software', 21, 1600),
    ('Notion', 'notion', 'Productividad', 2, 1200),
    ('iCloud+', 'icloud', 'Nube', 26, 299),
    ('Netflix', 'netflix', 'Streaming', 28, 1799),
    ('YouTube Premium', 'youtube', 'Streaming', 15, 1399),
    ('Audible', 'audible', 'Lectura', 8, 1495),
    ('ChatGPT', 'chatgpt', 'Software', 11, 2000),
    ('Disney+', 'disney', 'Streaming', 4, 1899),
  ];
  return demo.map((e) {
    final d = DateTime(today.year, today.month, e.$4);
    final s = Service(
      name: e.$1,
      brand: e.$2,
      category: e.$3,
      start: d,
      price: e.$5,
      currency: 'USD',
      period: Period.monthly,
      sample: true,
    );
    return Charge(s, d, s.price, d.isBefore(today));
  }).toList();
}

class Charge {
  final Service service;
  // La identidad del recibo se conserva aunque cambie de mes.
  final DateTime date, scheduled, planned;
  final int? amount;
  final bool variable;
  final bool paid;
  const Charge(
    this.service,
    this.date,
    this.amount,
    this.paid, {
    this.variable = false,
    DateTime? scheduled,
    DateTime? planned,
  }) : scheduled = scheduled ?? date,
       planned = planned ?? scheduled ?? date;
  String get displayAmount =>
      amount == null ? 'Por definir' : money(amount!, service.currency);
  ChargeKey get key => (service.id, keyDate(scheduled));

  bool get canChangeMonthlyDay =>
      service.period == Period.monthly && service.status == Status.active;

  bool canChangeMonthlyDayOn(DateTime target) =>
      canChangeMonthlyDay && monthDistance(scheduled, target) == 0;
}

extension Charges on Iterable<Charge> {
  int get total => fold(0, (v, c) => v + (c.amount ?? 0));
  int get missing => where((c) => c.amount == null).length;
  String get subtotal {
    if (missing == length) return 'Por definir';
    final value = money(total, first.service.currency);
    return missing == 0 ? value : '$value + $missing por definir';
  }

  Map<int, List<Charge>> get grouped {
    final result = <int, List<Charge>>{};
    for (final c in this) {
      (result[c.date.day] ??= []).add(c);
    }
    return result;
  }
}

typedef Rate = ({DateTime from, int? amount});
typedef MonthlyDay = ({DateTime from, int day});

DateTime monthlyDate(DateTime scheduled, List<MonthlyDay> rules) {
  var day = scheduled.day;
  for (final rule in rules) {
    if (rule.from.isAfter(scheduled)) break;
    day = rule.day;
  }
  return DateTime(
    scheduled.year,
    scheduled.month,
    math.min(day, daysIn(scheduled)),
  );
}

class Ledger {
  final List<Service> services;
  final Map<ChargeKey, Payment> payments;
  final Map<int, List<Rate>> rates;
  final Map<ChargeKey, DateTime> moves;
  final Map<int, List<MonthlyDay>> monthlyDays;
  const Ledger(
    this.services,
    this.payments, [
    this.rates = const {},
    this.moves = const {},
    this.monthlyDays = const {},
  ]);

  DateTime dateOf(Charge c) =>
      moves[c.key] ??
      monthlyDate(c.scheduled, monthlyDays[c.service.id] ?? const []);

  List<Charge> month(DateTime date, String currency) {
    final result = <Charge>[];
    final incoming = <int, List<DateTime>>{};
    for (final e in moves.entries) {
      if (monthDistance(date, e.value) == 0) {
        (incoming[e.key.$1] ??= []).add(DateTime.parse(e.key.$2));
      }
    }
    for (final s in services) {
      if (s.currency != currency) continue;
      final regular = s
          .dates(date)
          .where((d) => !moves.containsKey((s.id, keyDate(d))));
      for (final d in regular.followedBy(incoming[s.id] ?? const [])) {
        final key = (s.id, keyDate(d));
        final entry = payments[key];
        if (s.status != Status.active && entry?.paid != true) continue;
        int? price = s.price;
        for (final rule in rates[s.id] ?? const <Rate>[]) {
          if (rule.from.isAfter(d)) break;
          price = rule.amount;
        }
        final planned = monthlyDate(d, monthlyDays[s.id] ?? const []);
        result.add(
          Charge(
            s,
            moves[key] ?? planned,
            entry?.price ?? price,
            entry?.paid ?? false,
            scheduled: d,
            planned: planned,
            variable: price == null,
          ),
        );
      }
    }
    result.sort((a, b) {
      final diff = a.date.compareTo(b.date);
      if (diff != 0) return diff;
      final service = a.service.id.compareTo(b.service.id);
      return service == 0 ? a.scheduled.compareTo(b.scheduled) : service;
    });
    return result;
  }
}
