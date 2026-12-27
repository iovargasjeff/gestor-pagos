import 'package:flutter/services.dart';
import 'domain.dart';
import 'home_cards.dart';
import 'store.dart';

const device = MethodChannel('pagos/device');
// Android uses YYYYMM00 for a month and YYYYMMDD for a cell.
typedef CalendarTarget = ({DateTime date, bool showDay});

CalendarTarget? calendarTarget(int? value) {
  if (value == null || value < 19000100 || value > 22001231) return null;
  final year = value ~/ 10000;
  final month = value ~/ 100 % 100;
  final day = value % 100;
  final date = DateTime(year, month, day == 0 ? 1 : day);
  if (date.year != year || date.month != month) return null;
  return (date: date, showDay: day != 0);
}

const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

Map<String, Object> overview(
  Ledger ledger,
  String code,
  DateTime today,
  int days,
) {
  final target = DateTime(today.year, today.month, today.day + days);
  final pending = ledger.month(today, code).where((c) => !c.paid);
  final upcoming = <Charge>[];
  for (int i = 0; i <= 12 && upcoming.length < 3; i++) {
    upcoming.addAll(
      ledger
          .month(monthOf(today, i), code)
          .where((c) => !c.paid && !c.date.isBefore(today)),
    );
  }
  final alerts = [
    for (final currency in currencies)
      for (final c in ledger.month(target, currency))
        if (!c.paid && c.date == target)
          '${c.service.name} · ${c.displayAmount}',
  ];
  final when = days == 0
      ? 'hoy'
      : days == 1
      ? 'mañana'
      : 'en $days días';
  return {
    'balance': pending.isEmpty ? money(0, code) : pending.subtotal,
    'count':
        '${pending.length} pendientes · ${_months[today.month - 1]} ${today.year}',
    'upcoming': [
      for (final c in upcoming.take(3))
        '${c.date.day} ${_months[c.date.month - 1]}   ${c.service.name} · ${c.displayAmount}',
    ],
    'alerts': alerts,
    'title': '${alerts.length == 1 ? "Vence" : "Vencen"} $when',
  };
}

Future<void> publish(PaymentStore store, {bool background = false}) async {
  try {
    final days = background ? await device.invokeMethod<int>('days') ?? 0 : 0;
    final result = overview(
      store.data,
      store.currency,
      dateOnly(DateTime.now()),
      days,
    );
    final plan = await device.invokeMapMethod<String, dynamic>('widgetPlan');
    if (plan != null) {
      try {
        final months = (plan['months'] as List).cast<int>();
        final previous = plan['turnFrom'] as int?;
        final cards = await renderCards(
          store.data,
          store.currency,
          dateOnly(DateTime.now()),
          months: {...months, ?previous},
          includeAgenda: plan['agenda'] as bool,
        );
        if (previous != null && months.length == 1) {
          final old = cards.remove('calendar:$previous');
          final target = months.single;
          final next = cards['calendar:$target'];
          if (old != null && next != null) {
            try {
              await animateWidgetPage(old, next, target < previous, (
                pixels,
              ) async {
                return await device.invokeMethod<bool>('turnFrame', {
                      'month': target,
                      'pixels': pixels,
                    }) ??
                    false;
              });
            } catch (_) {
              // An interrupted transition must not suppress the final page.
            }
          }
        }
        result.addAll(cards);
      } catch (_) {
        // Un fallo gráfico no debe impedir la entrega de un aviso.
      }
    }
    await device.invokeMethod(background ? 'deliver' : 'update', result);
  } on PlatformException {
    if (background) rethrow;
  }
}
