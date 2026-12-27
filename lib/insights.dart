import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'domain.dart';
import 'store.dart';
import 'design.dart';

class Insights extends StatefulWidget {
  final PaymentStore store;
  final DateTime month;
  const Insights(this.store, this.month, {super.key});
  @override
  State<Insights> createState() => _InsightsState();
}

typedef Bar = ({String title, String? brand, int amount});

class _InsightsState extends State<Insights> {
  int segment = 0;
  static const colors = [
    0xff911b57,
    0xffe97c15,
    0xffcb0022,
    0xff2ecced,
    0xff2658b7,
    0xff48ed64,
    0xffc41fb2,
  ];
  static const icons = [
    Icons.play_circle,
    Icons.desktop_windows,
    Icons.theater_comedy,
    Icons.handyman,
    Icons.checklist,
    Icons.eco,
    Icons.library_books,
  ];
  @override
  Widget build(BuildContext context) {
    final ledger = widget.store.data, currency = widget.store.currency;
    final charges = ledger.month(widget.month, currency);
    final groups = <String, Bar>{};
    for (final c in charges) {
      final title = segment == 0 ? c.service.name : c.service.category;
      groups[title] = (
        title: title,
        brand: segment == 0 ? c.service.brand : null,
        amount: (groups[title]?.amount ?? 0) + c.amount,
      );
    }
    final list = groups.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    final months = <Bar>[
      for (int i = -9; i < 3; i++)
        (
          title: monthName(monthOf(widget.month, i)),
          brand: null,
          amount: ledger.month(monthOf(widget.month, i), currency).total,
        ),
    ];
    final bars = segment == 2 ? months : list.take(8).toList();
    final maxValue = bars.fold<int>(1, (n, b) => math.max(n, b.amount));
    final total = charges.total;
    String percent(int n) => '${(n * 100 / math.max(1, total)).round()}%';
    return Scaffold(
      appBar: AppBar(
        title: Text('Estadísticas', style: type(18, weight: w6)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RollingAmount(money(total, currency)),
                Text(
                  'Total de ${monthName(widget.month).toLowerCase()} de ${widget.month.year}',
                  textAlign: TextAlign.center,
                  style: type(14, color: secondary),
                ),
                Text(
                  '${money(charges.where((c) => c.paid).total, currency)} pagados',
                  textAlign: TextAlign.center,
                  style: type(14, color: secondary),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  height: 214,
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: motion(context, 320),
                      transitionBuilder: (child, a) => AnimatedBuilder(
                        animation: a,
                        builder: (_, __) => FractionalTranslation(
                          translation: Offset(
                            0,
                            (1 - a.value) *
                                (a.status == AnimationStatus.reverse ? -1 : 1),
                          ),
                          child: child,
                        ),
                      ),
                      child: bars.isEmpty
                          ? const Center(
                              child: Text('Aún no hay pagos en este mes'),
                            )
                          : Row(
                              key: ValueKey(segment),
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (final (i, b) in bars.indexed)
                                  Flexible(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: segment == 2 ? 42 : 63,
                                      ),
                                      child: LayoutBuilder(
                                        builder: (context, box) {
                                          final radius = math.min(
                                            49.0,
                                            box.maxWidth - 4,
                                          );
                                          return TweenAnimationBuilder<double>(
                                            tween: Tween(begin: 0, end: 1),
                                            duration: motion(
                                              context,
                                              400 + i * 38,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            builder: (ctx, v, _) => Container(
                                              height:
                                                  radius +
                                                  (190 - radius) *
                                                      v *
                                                      b.amount /
                                                      maxValue,
                                              width: radius,
                                              clipBehavior: Clip.antiAlias,
                                              decoration: BoxDecoration(
                                                color: segment == 2 && i > 9
                                                    ? Colors.white
                                                    : chip,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      radius / 2,
                                                    ),
                                                border: Border.all(
                                                  color: line,
                                                  width: .5,
                                                ),
                                              ),
                                              child: Column(
                                                children: [
                                                  SizedBox.square(
                                                    dimension: radius - 1,
                                                    child: b.brand != null
                                                        ? ClipOval(
                                                            child: Mark(
                                                              b.brand!,
                                                              size: radius - 1,
                                                            ),
                                                          )
                                                        : CircleAvatar(
                                                            backgroundColor:
                                                                segment == 2
                                                                ? (i == 9
                                                                      ? ink
                                                                      : i > 9
                                                                      ? line
                                                                      : secondary)
                                                                : Color(
                                                                    colors[i %
                                                                        colors
                                                                            .length],
                                                                  ),
                                                            child: segment == 2
                                                                ? Text(
                                                                    b.title[0],
                                                                    style: type(
                                                                      13,
                                                                      color:
                                                                          i > 9
                                                                          ? ink
                                                                          : Colors.white,
                                                                    ),
                                                                  )
                                                                : Icon(
                                                                    icons[i %
                                                                        icons
                                                                            .length],
                                                                    size:
                                                                        radius *
                                                                        .48,
                                                                    color: Colors
                                                                        .white,
                                                                  ),
                                                          ),
                                                  ),
                                                  if (segment != 2)
                                                    Expanded(
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              3,
                                                            ),
                                                        child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: RotatedBox(
                                                            quarterTurns: 3,
                                                            child: Text(
                                                              segment == 1
                                                                  ? percent(
                                                                      b.amount,
                                                                    )
                                                                  : b.title,
                                                              style: type(
                                                                13,
                                                                weight: w6,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  decoration: BoxDecoration(
                    color: chip,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    children: [
                      for (final (i, label) in [
                        'Servicios',
                        'Categorías',
                        'Meses',
                      ].indexed)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => segment = i),
                            child: AnimatedContainer(
                              duration: motion(context, 210),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: segment == i ? Colors.white : chip,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: FittedBox(
                                child: Text(label, style: type(13, weight: w5)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                Text(
                  [
                    'Mayor importe',
                    'Distribución',
                    'Histórico y previsión',
                  ][segment],
                  style: type(18, weight: w6),
                ),
                const SizedBox(height: 10),
                for (final (i, b) in (segment == 2 ? months : list).indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: b.brand != null
                        ? Mark(b.brand!)
                        : segment == 1
                        ? CircleAvatar(
                            radius: 7,
                            backgroundColor: Color(colors[i % colors.length]),
                          )
                        : null,
                    title: Text(b.title, style: type(15, weight: w5)),
                    subtitle: segment == 2
                        ? Text('${monthOf(widget.month, i - 9).year}')
                        : null,
                    trailing: Text(
                      '${segment == 1 ? "${percent(b.amount)}  " : ""}${money(b.amount, currency)}',
                      style: type(14, weight: w6),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
