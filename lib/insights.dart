import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'domain.dart';
import 'store.dart';
import 'design.dart';

typedef Bar = ({String title, String? brand, String category, int amount});

const labels = ['Servicios', 'Categorías', 'Meses'];
const accents = <String, (String, Color)>{
  'Streaming': ('reproducir', Color(0xff911b57)),
  'Software': ('monitor', Color(0xffe97c15)),
  'Música': ('ocio', Color(0xffcb0022)),
  'Juegos': ('ocio', Color(0xffcb0022)),
  'Nube': ('herramientas', Color(0xff2cbcdf)),
  'Productividad': ('lista', Color(0xff2658b7)),
  'Deporte': ('hoja', Color(0xff37ba59)),
  'Lectura': ('publicacion', Color(0xffc41fb2)),
  'Educación': ('publicacion', Color(0xff7446ce)),
  'Servicios': ('herramientas', Color(0xff1685e9)),
  'Bancos': ('lista', Color(0xff373841)),
  'Vivienda': ('hoja', Color(0xff169270)),
};
(String, Color) accent(String key) => accents[key] ?? ('lista', secondary);

class Insights extends StatefulWidget {
  final PaymentStore store;
  final DateTime month;
  const Insights(this.store, this.month, {super.key});
  @override
  State<Insights> createState() => _InsightsState();
}

class _InsightsState extends State<Insights> {
  int segment = 0, selected = 9;
  String get code => widget.store.currency;
  List<Charge> at(int offset) =>
      widget.store.data.month(monthOf(widget.month, offset), code);
  late final charges = at(0);
  late final series = List.generate(12, (i) => at(i - 9));
  // La proyección conserva el coste real de las excepciones ya registradas.
  late final annual = List.generate(
    12,
    (i) => at(i).total,
  ).fold<int>(0, (a, b) => a + b);
  late final prior = List.generate(
    12,
    (i) => at(i - 12).total,
  ).fold<int>(0, (a, b) => a + b);
  late final average = (annual / 12).round();
  late final total = charges.total;
  String percent(int value) => '${(value * 100 / math.max(1, total)).round()}%';

  List<Bar> grouped() {
    final map = <Object, Bar>{};
    for (final c in charges) {
      final s = c.service;
      final key = segment == 0 ? s.id : s.category;
      map[key] = (
        title: segment == 0 ? s.name : s.category,
        brand: segment == 0 ? s.brand : null,
        category: s.category,
        amount: (map[key]?.amount ?? 0) + c.amount,
      );
    }
    return map.values.toList()..sort((a, b) => b.amount.compareTo(a.amount));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final list = grouped();
    final bars = segment == 2
        ? [
            for (int i = 0; i < 12; i++)
              (
                title: monthName(monthOf(widget.month, i - 9)),
                brand: null as String?,
                category: '',
                amount: series[i].total,
              ),
          ]
        : list.take(8).toList();
    final maxValue = bars.fold<int>(1, (n, b) => math.max(n, b.amount));
    final month = monthOf(widget.month, selected - 9);
    final label = segment == 2
        ? '${monthName(month)} ${month.year}'
        : segment == 1
        ? 'Distribución'
        : 'Mayor importe';
    final diff = ((annual - prior) / 12).round();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !wide,
        title: Text('Estadísticas', style: type(18, weight: w6)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: wide
            ? [
                IconButton.outlined(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Volver',
                  icon: const Glyph('atras'),
                ),
                const SizedBox(width: 22),
              ]
            : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: [
                RollingAmount(money(average, code)),
                Text(
                  'Promedio mensual · ${money(annual, code)} en 12 meses',
                  textAlign: TextAlign.center,
                  style: type(14, color: secondary),
                ),
                Text(
                  prior == 0
                      ? 'Proyección desde ${monthName(widget.month).toLowerCase()} de ${widget.month.year}'
                      : '${money(diff.abs(), code)} ${diff < 0 ? "menos" : "más"} al mes frente a los 12 anteriores',
                  textAlign: TextAlign.center,
                  style: type(13, color: secondary),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 214,
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: motion(context, 275),
                      transitionBuilder: (child, a) => AnimatedBuilder(
                        animation: a,
                        builder: (_, _) => FractionalTranslation(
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
                                        maxWidth: segment == 2 ? 42 : 60,
                                      ),
                                      child: _BarColumn(
                                        bar: b,
                                        ratio: b.amount / maxValue,
                                        position: i,
                                        segment: segment,
                                        selected: selected == i,
                                        value: segment == 1
                                            ? percent(b.amount)
                                            : money(b.amount, code),
                                        onTap: () =>
                                            setState(() => selected = i),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: chip,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: AnimatedAlign(
                            alignment: Alignment(segment - 1.0, 0),
                            duration: motion(context, 270),
                            curve: Curves.easeOutCubic,
                            child: FractionallySizedBox(
                              widthFactor: 1 / 3,
                              heightFactor: 1,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(25),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x08000000),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (final (i, title) in labels.indexed)
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: segment == i,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() => segment = i),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                      alignment: Alignment.center,
                                      child: FittedBox(
                                        child: Text(
                                          title,
                                          style: type(
                                            13,
                                            weight: segment == i ? w6 : w5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: Text(label, style: type(18, weight: w6)),
                    ),
                    Text(
                      segment == 2
                          ? '${series[selected].length} pagos'
                          : monthName(widget.month),
                      style: type(13, color: secondary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (segment == 2) ...[
                  Text(
                    '${money(series[selected].total, code)} en total',
                    style: type(14, color: secondary),
                  ),
                  for (final c in series[selected])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Mark(c.service.brand),
                      title: Text(c.service.name, style: type(15, weight: w5)),
                      subtitle: Text(
                        '${c.paid ? "Pagado" : "Vence"} el ${c.date.day}',
                        style: type(12, color: secondary),
                      ),
                      trailing: Text(
                        money(c.amount, code),
                        style: type(14, weight: w6),
                      ),
                    ),
                ] else
                  for (final b in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: b.brand != null
                          ? Mark(b.brand!)
                          : CircleAvatar(
                              radius: 7,
                              backgroundColor: accent(b.category).$2,
                            ),
                      title: Text(b.title, style: type(15, weight: w5)),
                      subtitle: segment == 0
                          ? Text(b.category, style: type(12, color: secondary))
                          : null,
                      trailing: Text(
                        '${segment == 1 ? "${percent(b.amount)}   " : ""}${money(b.amount, code)}',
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

class _BarColumn extends StatelessWidget {
  final Bar bar;
  final int position, segment;
  final double ratio;
  final String value;
  final bool selected;
  final VoidCallback onTap;
  const _BarColumn({
    required this.bar,
    required this.position,
    required this.segment,
    required this.ratio,
    required this.value,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final months = segment == 2;
    final future = months && position > 9;
    final (glyph, color) = accent(bar.category);
    return LayoutBuilder(
      builder: (_, box) {
        final size = math.max(8.0, math.min(49.0, box.maxWidth - 4));
        final extra = (189 - size) * ratio;
        final delay = position * .04;
        final brief = extra < 28;
        return Semantics(
          label: '${bar.title} $value',
          button: months,
          selected: months ? selected : null,
          child: GestureDetector(
            onTap: months ? onTap : null,
            behavior: HitTestBehavior.opaque,
            child: TweenAnimationBuilder<double>(
              duration: motion(context, segment == 0 ? 810 : 595),
              curve: Curves.linear,
              tween: Tween(begin: 0, end: 1),
              builder: (_, p, child) {
                final t = Curves.easeOutCubic.transform(
                  ((p - delay) / (1 - delay)).clamp(0, 1),
                );
                final height = extra * t;
                return Opacity(
                  opacity: (t * 3).clamp(0, 1),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!months && brief)
                        SizedBox(
                          height: 18,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(value, style: type(12, weight: w5)),
                          ),
                        ),
                      Container(
                        width: size,
                        height: size + height,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: future ? Colors.white : chip,
                          borderRadius: BorderRadius.circular(size / 2),
                          border: Border.all(color: line, width: .5),
                        ),
                        child: Column(
                          children: [
                            SizedBox.square(dimension: size - 1, child: child),
                            if (!months && height >= 22 && !brief)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 3,
                                  ),
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        height: 15,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            value,
                                            style: type(12, weight: w5),
                                          ),
                                        ),
                                      ),
                                      if (height > 55)
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 6,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: RotatedBox(
                                                quarterTurns: 3,
                                                child: Text(
                                                  bar.title,
                                                  style: type(14, weight: w6),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (segment == 0 && height > 92)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: Glyph(glyph, size: 16),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
              child: bar.brand != null
                  ? ClipOval(child: Mark(bar.brand!, size: size - 1))
                  : CircleAvatar(
                      backgroundColor: months
                          ? (selected
                                ? ink
                                : future
                                ? line
                                : secondary)
                          : color,
                      child: months
                          ? Text(
                              bar.title[0],
                              style: type(
                                13,
                                color: future && !selected ? ink : Colors.white,
                              ),
                            )
                          : Glyph(glyph, size: size * .51, color: Colors.white),
                    ),
            ),
          ),
        );
      },
    );
  }
}
