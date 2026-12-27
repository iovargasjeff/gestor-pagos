import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'calendar.dart' show calendarRows;
import 'controls.dart';
import 'domain.dart';
import 'design.dart';

typedef PaymentDate = ({DateTime date, bool monthly});

Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String helpText = 'Próximo pago',
}) async {
  final selection = await panel<PaymentDate>(
    context,
    (_) => _DateSheet(initialDate, firstDate, lastDate, helpText),
  );
  return selection?.date;
}

Future<PaymentDate?> pickPaymentDate(BuildContext context, Charge charge) =>
    panel<PaymentDate>(
      context,
      (_) => _DateSheet(
        charge.date,
        DateTime(1900),
        DateTime(2200, 12, 31),
        'Editar fecha',
        monthlyPeriod: charge.canChangeMonthlyDay
            ? monthOf(charge.scheduled)
            : null,
      ),
    );

class _DateSheet extends StatefulWidget {
  final DateTime initial, first, last;
  final String title;
  final DateTime? monthlyPeriod;
  const _DateSheet(
    this.initial,
    this.first,
    this.last,
    this.title, {
    this.monthlyPeriod,
  });
  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late DateTime selected = widget.initial, month = monthOf(selected);
  bool years = false;
  bool repeatMonthly = true;
  final now = dateOnly(DateTime.now());
  bool allowed(DateTime d) =>
      !d.isBefore(widget.first) && !d.isAfter(widget.last);
  void move(int step) => setState(() => month = monthOf(month, step));
  @override
  Widget build(BuildContext context) {
    final blanks = month.weekday - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetTitle(widget.title),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => years = !years),
                child: Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            text: monthName(month),
                            style: type(19, weight: w6),
                            children: [
                              TextSpan(
                                text: ' ${month.year}',
                                style: type(19, color: secondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: years ? .5 : 0,
                      duration: motion(context, 180),
                      child: const Glyph(
                        'desplegar',
                        size: 16,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!years)
              for (final d in [-1, 1])
                IconButton(
                  tooltip: d < 0 ? 'Mes anterior' : 'Mes siguiente',
                  onPressed:
                      monthOf(month, d).isBefore(monthOf(widget.first)) ||
                          monthOf(month, d).isAfter(monthOf(widget.last))
                      ? null
                      : () => move(d),
                  icon: Glyph(
                    d < 0 ? 'atras' : 'siguiente',
                    size: 19,
                    color: secondary,
                  ),
                ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedSize(
          duration: motion(context, 180),
          child: years
              ? SizedBox(
                  height: 246,
                  child: YearPicker(
                    firstDate: widget.first,
                    lastDate: widget.last,
                    selectedDate: month,
                    onChanged: (d) => setState(() {
                      final m = DateTime(d.year, month.month);
                      month = m.isBefore(monthOf(widget.first))
                          ? monthOf(widget.first)
                          : m.isAfter(monthOf(widget.last))
                          ? monthOf(widget.last)
                          : m;
                      years = false;
                    }),
                  ),
                )
              : Column(
                  children: [
                    Row(
                      children: [
                        for (final day in const [
                          'Lun',
                          'Mar',
                          'Mié',
                          'Jue',
                          'Vie',
                          'Sáb',
                          'Dom',
                        ])
                          Expanded(
                            child: Center(
                              child: Text(
                                day,
                                style: type(12, color: secondary),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    GestureDetector(
                      onHorizontalDragEnd: (details) {
                        final v = details.primaryVelocity ?? 0;
                        if (v.abs() < 100) return;
                        final step = v < 0 ? 1 : -1;
                        final m = monthOf(month, step);
                        if (!m.isBefore(monthOf(widget.first)) &&
                            !m.isAfter(monthOf(widget.last))) {
                          move(step);
                        }
                      },
                      child: AnimatedSwitcher(
                        duration: motion(context, 170),
                        child: Column(
                          key: ValueKey(month),
                          children: [
                            for (int r = 0; r < calendarRows; r++)
                              Row(
                                children: [
                                  for (int col = 0; col < 7; col++)
                                    Expanded(
                                      child: dayCell(1 + r * 7 + col - blanks),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                capital(DateFormat('EEE, d MMM y', 'es').format(selected)),
                style: type(14, weight: w5),
              ),
            ),
            if (allowed(now))
              Capsule(
                'Hoy',
                () => setState(() {
                  selected = now;
                  month = monthOf(now);
                  years = false;
                }),
              ),
          ],
        ),
        if (widget.monthlyPeriod == monthOf(selected)) ...[
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Aplicar a los próximos meses',
              style: type(14, weight: w5),
            ),
            value: repeatMonthly,
            onChanged: (value) => setState(() => repeatMonthly = value),
          ),
        ] else if (widget.monthlyPeriod != null) ...[
          const SizedBox(height: 8),
          Text(
            'Solo cambia este vencimiento',
            style: type(13, color: secondary),
          ),
        ],
        const SizedBox(height: 14),
        Capsule(
          'Confirmar fecha',
          () => Navigator.pop(context, (
            date: selected,
            monthly: repeatMonthly && widget.monthlyPeriod == monthOf(selected),
          )),
          dark: true,
        ),
      ],
    );
  }

  Widget dayCell(int day) {
    final d = DateTime(month.year, month.month, day);
    final enabled = d.month == month.month && allowed(d);
    final active = selected == d;
    return SizedBox(
      height: 43,
      child: Semantics(
        button: true,
        selected: active,
        enabled: enabled,
        child: GestureDetector(
          key: ValueKey('date-${keyDate(d)}'),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => setState(() => selected = d) : null,
          child: Center(
            child: AnimatedContainer(
              duration: motion(context, 160),
              height: 34,
              width: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? ink
                    : d == now && enabled
                    ? chip
                    : Colors.transparent,
              ),
              child: Text(
                '${d.day}',
                style: type(
                  15,
                  weight: w5,
                  color: active
                      ? Colors.white
                      : enabled
                      ? ink
                      : const Color(0xffc5c5ca),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
