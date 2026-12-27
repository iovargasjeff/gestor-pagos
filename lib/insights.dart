import 'controls.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'domain.dart';
import 'store.dart';
import 'design.dart';

typedef Bar = ({String title, String? brand, String category, int amount});

const labels = ['Servicios', 'Categorías', 'Meses'];
const accents = <String, (String, Color)>{
  'Streaming': ('reproducir', Color(0xff911b57)),
  'IA': ('monitor', Color(0xff14877a)),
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
  late final forecast = List.generate(12, at).expand((x) => x).toList();
  late final annual = forecast.total;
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
      if (c.amount == null) continue;
      final s = c.service;
      final category = s.brand == 'chatgpt' ? 'IA' : s.category;
      final key = segment == 0 ? s.id : category;
      map[key] = (
        title: segment == 0 ? s.name : category,
        brand: segment == 0 ? s.brand : null,
        category: category,
        amount: (map[key]?.amount ?? 0) + c.amount!,
      );
    }
    return map.values.toList()..sort((a, b) => b.amount.compareTo(a.amount));
  }

  Widget _chart(List<Bar> bars, int maximum, int tab) => LayoutBuilder(
    key: ValueKey(tab),
    builder: (context, box) {
      final months = tab == 2;
      final base = months ? 44.0 : 68.0;
      final visible = math.min(
        bars.length,
        math.max(1, (box.maxWidth / base).floor()),
      );
      final slot = (box.maxWidth / visible).clamp(base, months ? 49.0 : 88.0);
      return _ChartScroll(
        reverse: months,
        overflowing: bars.length > visible,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, b) in bars.indexed)
                SizedBox(
                  width: slot,
                  child: Center(
                    child: _BarColumn(
                      bar: b,
                      ratio: b.amount / maximum,
                      position: i,
                      segment: tab,
                      selected: selected == i,
                      value: tab == 1
                          ? percent(b.amount)
                          : money(b.amount, code),
                      onTap: () => setState(() => selected = i),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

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
        : list;
    final maxValue = bars.fold<int>(1, (n, b) => math.max(n, b.amount));
    final month = monthOf(widget.month, selected - 9);
    final label = segment == 2
        ? '${monthName(month)} ${month.year}'
        : segment == 1
        ? 'Distribución'
        : 'Por servicio';
    final diff = ((annual - prior) / 12).round();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: !wide,
        leading: wide
            ? null
            : IconButton(
                tooltip: 'Volver',
                onPressed: () => Navigator.pop(context),
                icon: const Glyph('atras', color: secondary),
              ),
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
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 36),
              children: [
                RollingAmount(money(average, code)),
                const SizedBox(height: 6),
                Text(
                  forecast.missing > 0
                      ? 'Promedio de montos conocidos'
                      : 'Promedio mensual',
                  textAlign: TextAlign.center,
                  style: type(15, weight: w5, color: secondary),
                ),
                const SizedBox(height: 6),
                Text(
                  '${money(annual, code)} en 12 meses desde ${monthName(widget.month).toLowerCase()}',
                  textAlign: TextAlign.center,
                  style: type(13, color: secondary),
                ),
                if (forecast.missing > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Hay ${forecast.missing} por definir en la proyección.',
                      textAlign: TextAlign.center,
                      style: type(13, color: secondary),
                    ),
                  ),
                if (prior > 0 && forecast.missing == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      '${money(diff.abs(), code)} ${diff < 0 ? "menos" : "más"} al mes frente a los 12 anteriores',
                      textAlign: TextAlign.center,
                      style: type(13, color: secondary),
                    ),
                  ),
                const SizedBox(height: 26),
                SizedBox(
                  height: 240,
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: motion(context, 290),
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
                          ? Center(
                              child: Text(
                                charges.isEmpty
                                    ? 'Aún no hay pagos en este mes'
                                    : 'Falta ingresar los montos del mes',
                              ),
                            )
                          : _chart(bars, maxValue, segment),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                Segments(
                  labels,
                  segment,
                  (value) => setState(() => segment = value),
                ),
                const SizedBox(height: 32),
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
                const SizedBox(height: 14),
                if (segment == 2) ...[
                  Text(
                    series[selected].missing > 0
                        ? series[selected].subtotal
                        : '${money(series[selected].total, code)} en total',
                    style: type(14, color: secondary),
                  ),
                  for (final c in series[selected])
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 3),
                      leading: Mark(c.service.brand, size: 36),
                      title: Text(c.service.name, style: type(15, weight: w5)),
                      subtitle: Text(
                        '${c.paid ? "Pagado" : "Vence"} el ${c.date.day}',
                        style: type(12, color: secondary),
                      ),
                      trailing: Text(
                        c.displayAmount,
                        style: type(14, weight: w6),
                      ),
                    ),
                ] else ...[
                  if (charges.missing > 0)
                    Text(
                      '${charges.missing} por definir · Solo se suman los montos conocidos',
                      style: type(13, color: secondary),
                    ),
                  for (final b in list)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 3),
                      leading: b.brand != null
                          ? Mark(b.brand!, size: 36)
                          : CircleAvatar(
                              radius: 17,
                              backgroundColor: accent(b.category).$2,
                              child: Glyph(
                                accent(b.category).$1,
                                size: 17,
                                color: Colors.white,
                              ),
                            ),
                      title: Text(b.title, style: type(15.5, weight: w6)),
                      subtitle: segment == 0
                          ? Text(b.category, style: type(12, color: secondary))
                          : null,
                      trailing: Text(
                        '${segment == 1 ? "${percent(b.amount)}   " : ""}${money(b.amount, code)}',
                        style: type(14, weight: w6),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartScroll extends StatefulWidget {
  final bool reverse, overflowing;
  final Widget child;
  const _ChartScroll({
    required this.child,
    required this.overflowing,
    required this.reverse,
  });
  @override
  State<_ChartScroll> createState() => _ChartScrollState();
}

class _ChartScrollState extends State<_ChartScroll> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: scroll,
    thumbVisibility: widget.overflowing,
    thumbColor: const Color(0xffd8d8de),
    thickness: 3,
    radius: const Radius.circular(8),
    child: SingleChildScrollView(
      controller: scroll,
      scrollDirection: Axis.horizontal,
      reverse: widget.reverse,
      padding: EdgeInsets.only(bottom: widget.overflowing ? 14 : 0),
      child: widget.child,
    ),
  );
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
        final size = math.max(
          8.0,
          math.min(months ? 34.0 : 53.0, box.maxWidth - 12),
        );
        final extra =
            ((value.length > 8 && !months ? 199 : 218) - size) * ratio;
        final delay = math.min(position, 11) * .04;
        final brief = extra < 34 || value.length > 8;
        final showName =
            extra > bar.title.length * 7.1 + (segment == 0 ? 60 : 32);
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
                          height: 23,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(value, style: type(12.5, weight: w6)),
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
                            if (!months && height >= 28 && !brief)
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
                                            style: type(12, weight: w6),
                                          ),
                                        ),
                                      ),
                                      if (height > 58 && showName)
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
                                      if (segment == 0 &&
                                          height > 92 &&
                                          showName)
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
                              bar.title.substring(0, 3),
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
