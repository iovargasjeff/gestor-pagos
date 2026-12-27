import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'design.dart';
import 'domain.dart';

typedef OpenDay = void Function(DateTime, List<Charge>, Offset);
int firstColumn(DateTime m, bool sundayFirst) =>
    (monthOf(m).weekday - (sundayFirst ? 0 : 1)) % 7;
// La hoja y los destinos de la animación comparten la misma cuadrícula.
const calendarRows = 6;
const gridTop = 81.0, rowHeight = 38.0;
const paperHeight = gridTop + rowHeight * calendarRows + 15;

class PaperMonth extends StatelessWidget {
  final DateTime month, today;
  final DateTime? selectedDay;
  final bool sundayFirst;
  final String? summary;
  final List<Charge> items;
  final void Function(int) navigate;
  final OpenDay open;
  final ValueChanged<Charge?> dragging;
  final ValueListenable<Object?>? dropZone;
  final ValueNotifier<DateTime?>? hoverDay;
  final void Function(Charge, DateTime)? move;
  const PaperMonth({
    super.key,
    required this.month,
    required this.today,
    required this.items,
    this.selectedDay,
    this.sundayFirst = false,
    this.summary,
    required this.navigate,
    required this.open,
    required this.dragging,
    this.dropZone,
    this.hoverDay,
    this.move,
  });
  @override
  Widget build(BuildContext context) {
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          text: monthName(month),
          style: type(18, weight: w6),
          children: [
            TextSpan(
              text: ' ${month.year}',
              style: type(18, color: muted),
            ),
          ],
        ),
      ),
    );
    final grouped = items.grouped;
    final offset = firstColumn(month, sundayFirst);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final cell = w * .1307;
          return MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.17,
            child: Stack(
              children: [
                Positioned(
                  left: 19,
                  right: 8,
                  top: 8,
                  height: 48,
                  child: Row(
                    children: [
                      if (summary != null) ...[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              title,
                              const SizedBox(height: 1),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  summary!,
                                  style: type(
                                    12.5,
                                    weight: w5,
                                    color: secondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (month != monthOf(today))
                          Container(
                            width: 48,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: chip,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Text(
                              'Hoy',
                              style: type(13, weight: w6, color: secondary),
                            ),
                          ),
                        for (final d in [-1, 1])
                          SizedBox(
                            width: 44,
                            child: Center(
                              child: Glyph(
                                d < 0 ? 'atras' : 'siguiente',
                                size: 20,
                                color:
                                    (month.year == 1900 &&
                                            month.month == 1 &&
                                            d < 0) ||
                                        (month.year == 2200 &&
                                            month.month == 12 &&
                                            d > 0)
                                    ? line
                                    : secondary,
                              ),
                            ),
                          ),
                      ] else ...[
                        Expanded(child: title),
                        if (month != monthOf(today))
                          Capsule('Hoy', () => navigate(0)),
                        for (final d in [-1, 1])
                          SizedBox(
                            width: w < 320 ? 34 : 41,
                            child: IconButton(
                              tooltip: d < 0 ? 'Mes anterior' : 'Mes siguiente',
                              onPressed: () => navigate(d),
                              icon: Glyph(
                                d < 0 ? 'atras' : 'siguiente',
                                size: 20,
                                color: secondary,
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                for (var i = 0; i < 7; i++)
                  Positioned(
                    left: w * .108 + cell * (i - .5),
                    width: cell,
                    top: 55,
                    height: 22,
                    child: Center(
                      child: Text(
                        const [
                          'Lun',
                          'Mar',
                          'Mié',
                          'Jue',
                          'Vie',
                          'Sáb',
                          'Dom',
                        ][(i + (sundayFirst ? 6 : 0)) % 7],
                        style: type(11.5, color: muted),
                      ),
                    ),
                  ),
                for (var i = 0; i < calendarRows * 7; i++)
                  Positioned(
                    left: w * .108 + cell * (i % 7 - .5),
                    top: gridTop + (i ~/ 7) * rowHeight,
                    width: cell,
                    height: rowHeight,
                    child: _day(
                      context,
                      DateTime(month.year, month.month, 1 + i - offset),
                      grouped[i - offset + 1] ?? const [],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _day(BuildContext context, DateTime date, List<Charge> charges) {
    final current = date == today && selectedDay == null;
    final outside = date.month != month.month;
    final number = Center(
      child: Container(
        width: 29,
        height: 29,
        alignment: Alignment.center,
        decoration: current && !outside
            ? const BoxDecoration(shape: BoxShape.circle, color: ink)
            : null,
        child: Text(
          '${date.day}',
          style: type(
            14.5,
            weight: w5,
            color: outside
                ? const Color(0xffc8c8cb)
                : current
                ? Colors.white
                : ink,
          ),
        ),
      ),
    );
    if (outside && move == null) return number;
    if (date == selectedDay) return const SizedBox.shrink();
    final logo = charges.isEmpty
        ? number
        : Center(child: DayMarks(charges, current));
    if (summary != null) return logo;
    final content = outside
        ? number
        : Builder(
            builder: (inner) {
              void select() {
                final b = inner.findRenderObject()! as RenderBox;
                open(
                  date,
                  charges,
                  b.localToGlobal(b.size.center(Offset.zero)),
                );
              }

              return Semantics(
                button: true,
                label:
                    '${date.day} de ${monthName(date)}, ${charges.length} pagos${current ? ", hoy" : ""}',
                excludeSemantics: true,
                onTap: select,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: select,
                  onLongPress: charges.length > 1 ? select : null,
                  child: charges.length != 1
                      ? logo
                      : LongPressDraggable<Charge>(
                          data: charges.first,
                          delay: ms(320),
                          dragAnchorStrategy: pointerDragAnchorStrategy,
                          maxSimultaneousDrags: 1,
                          onDragStarted: () => dragging(charges.first),
                          onDragEnd: (_) => dragging(null),
                          feedback: ListenableBuilder(
                            listenable:
                                dropZone ?? const AlwaysStoppedAnimation(null),
                            builder: (_, child) => Opacity(
                              opacity: dropZone?.value == null ? 1 : 0,
                              child: child,
                            ),
                            child: Transform.translate(
                              offset: const Offset(-20, -60),
                              child: Mark(
                                charges.first.service.brand,
                                sticker: true,
                                size: 40,
                              ),
                            ),
                          ),
                          childWhenDragging: number,
                          child: logo,
                        ),
                ),
              );
            },
          );
    if (move == null || date.year < 1900 || date.year > 2200) return content;
    return DragTarget<Charge>(
      key: ValueKey('calendar-day-${keyDate(date)}'),
      onWillAcceptWithDetails: (details) {
        if (details.data.date == date) return false;
        hoverDay?.value = date;
        return true;
      },
      onLeave: (_) {
        if (hoverDay?.value == date) hoverDay?.value = null;
      },
      onAcceptWithDetails: (details) => move!(details.data, date),
      builder: (_, candidates, _) => DecoratedBox(
        decoration: candidates.isEmpty
            ? const BoxDecoration()
            : BoxDecoration(
                color: chip,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: ink, width: 1.5),
              ),
        child: content,
      ),
    );
  }
}

class DayMarks extends StatelessWidget {
  final List<Charge> group;
  final bool today;
  const DayMarks(this.group, this.today, {super.key});
  @override
  Widget build(BuildContext context) {
    final count = math.min(3, group.length);
    final paid = group.every((c) => c.paid);
    return SizedBox(
      width: 44,
      height: 40,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 44,
          height: 40,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (int j = count - 1; j >= 0; j--)
                Positioned(
                  left: 7.5 + (j - (count - 1) / 2) * 7,
                  top: 4.5 + j * .8,
                  child: Mark(
                    group[j].service.brand,
                    size: 29,
                    sticker: true,
                    angle: count == 1
                        ? ([
                                'spotify',
                                'notion',
                                'dropbox',
                              ].contains(group[j].service.brand)
                              ? -.115
                              : .105)
                        : (j - (count - 1) / 2) * .20,
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  height: 15,
                  constraints: const BoxConstraints(minWidth: 15),
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: today ? ink : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x22000000),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (paid)
                        const Icon(Icons.check, size: 11, color: paidGreen),
                      Text(
                        '${group.first.date.day}',
                        style: type(
                          10,
                          weight: w6,
                          color: today ? Colors.white : ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RingPainter extends CustomPainter {
  const RingPainter();
  @override
  void paint(Canvas c, Size s) {
    for (int j = 0; j < 12; j++) {
      final x = s.width * (.103 + j * .794 / 11);
      final hole = Rect.fromCenter(center: Offset(x, 8), width: 10, height: 9);
      c.drawOval(
        hole,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xff4b4b4d), Color(0xffa1a1a2), Color(0xffe8e8e8)],
          ).createShader(hole),
      );
      final r = Rect.fromLTWH(x - 3.2, -7.5, 6.4, 18);
      final shape = RRect.fromRectAndRadius(r, const Radius.circular(3.2));
      c.drawRRect(
        shape.shift(const Offset(1, 1)),
        Paint()
          ..color = Colors.black26
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
      );
      c.drawRRect(
        shape,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0xffa2a2a3),
              Color(0xfffafafa),
              Color(0xffeeeeef),
              Color(0xff86868a),
              Color(0xffacacaf),
            ],
            stops: [0, .26, .46, .85, 1],
          ).createShader(r),
      );
      c.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .35
          ..color = Colors.black26,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) => false;
}

// Fotogramas A79–125, normalizados a la geometría de la hoja.
class TurnPainter extends CustomPainter {
  final ui.Image page;
  final Animation<double> progress;
  final bool reverse;
  TurnPainter(this.page, this.progress, this.reverse)
    : super(repaint: progress);
  static const samples = <List<double>>[
    [0, 1, 1, 1],
    [3, .975, .912, .94],
    [10, .686, .598, .59],
    [15, .497, .433, .327],
    [21, .326, .283, -.008],
    [27, .185, .144, -.33],
    [32, .082, .039, -.483],
    [37, 0, 0, -.392],
    [41, 0, 0, -.207],
    [45, 0, 0, -.025],
    [46, 0, 0, 0],
  ];
  @override
  void paint(Canvas canvas, Size s) {
    final n = (reverse ? 1 - progress.value : progress.value) * 46;
    final j = samples
        .indexWhere((e) => e.first >= n)
        .clamp(1, samples.length - 1);
    final a = samples[j - 1], b = samples[j];
    final f = (n - a[0]) / (b[0] - a[0]);
    double v(int i) => (a[i] + (b[i] - a[i]) * f) * s.height;
    final l = v(1), r = v(2), top = v(3), width = s.width;
    final slope = (r - l) / width;
    final depth = math.sin(n / 46 * math.pi);
    final lower = (l + r) / 2;
    final band = math.max(0.0, lower - top);
    final paint = Paint()..filterQuality = FilterQuality.low;
    if (l > 0) {
      canvas.save();
      // Deformar la cara impresa por franjas. El borde superior se queda en el lomo.
      const strips = 36;
      final visible = (l / s.height).clamp(0.0, 1.0);
      final fraction = math.pow(visible, .60).toDouble();
      final sourceH = page.height * fraction;
      for (int k = 0; k < strips; k++) {
        final t = k / strips, u = (k + 1) / strips;
        double y(double x) => l * (x + .38 * depth * x * (1 - x));
        final start = y(t);
        canvas.save();
        canvas.translate(-depth * t * 9, start);
        canvas.skew(0, slope * t);
        canvas.drawImageRect(
          page,
          Rect.fromLTWH(
            0,
            t * sourceH,
            page.width.toDouble(),
            sourceH / strips,
          ),
          Rect.fromLTWH(0, 0, width + depth * t * 10, y(u) - start + .55),
          paint,
        );
        canvas.restore();
      }
      canvas.restore();
    }
    if (n < 2 || band < 1) return;
    canvas.save();
    canvas.translate(width / 2, lower);
    canvas.skew(0, slope);
    final w = width + depth * 16;
    final rect = Rect.fromLTWH(-w / 2, -band, w, band);
    final border = RRect.fromRectAndCorners(
      rect,
      topLeft: const Radius.circular(15),
      topRight: const Radius.circular(15),
      bottomLeft: Radius.circular(n < 34 ? 4 : 18),
      bottomRight: Radius.circular(n < 34 ? 4 : 18),
    );
    final path = Path()..addRRect(border);
    canvas.drawShadow(
      path,
      Colors.black.withValues(alpha: .34 * depth),
      12,
      true,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(
              const Color(0xfffefefe),
              const Color(0xffd9d9da),
              ((n - 29) / 9).clamp(0, 1),
            )!,
            Colors.white,
            const Color(0xfff5f5f3),
            Color.lerp(
              const Color(0xffc2c2c2),
              Colors.white,
              ((n - 34) / 8).clamp(0, 1),
            )!,
          ],
          stops: const [0, .20, .52, 1],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(TurnPainter old) =>
      old.page != page || old.reverse != reverse;
}
