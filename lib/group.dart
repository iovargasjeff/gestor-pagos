import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'design.dart';
import 'domain.dart';

Future<Charge?> showGroup(
  BuildContext context,
  List<Charge> items,
  Offset anchor,
) {
  return showGeneralDialog<Charge>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar detalle del día',
    barrierColor: const Color(0x26000000),
    transitionDuration: motion(context, 533),
    pageBuilder: (ctx, a, _) => _Group(items, anchor, a),
    transitionBuilder: (_, a, b, child) => child,
  );
}

class _Group extends StatelessWidget {
  final List<Charge> group;
  final Offset anchor;
  final Animation<double> progress;
  const _Group(this.group, this.anchor, this.progress);
  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context),
        safe = MediaQuery.paddingOf(context);
    final date = group.first.date;
    final width = math.min(311.0, screen.width - 28);
    final x = (anchor.dx - width / 2).clamp(14.0, screen.width - width - 14);
    final neck = (anchor.dx - x).clamp(32.0, width - 32);
    final above = anchor.dy - safe.top - 40;
    final below = screen.height - anchor.dy - safe.bottom - 40;
    final ideal = group.length * 43.0 + 63;
    final flip = ideal > above && below > above;
    final height = math.min(ideal, math.max(113.0, flip ? below : above));
    final y = flip ? anchor.dy + 25 : anchor.dy - 25 - height;
    final center = Offset(x + neck, anchor.dy);
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
          AnimatedBuilder(
            animation: progress,
            builder: (context, child) {
              final p = Curves.easeInOutCubic.transform(
                (progress.value * 1.22).clamp(0, 1),
              );
              final alpha = ((progress.value - .39) * 2.2).clamp(0.0, 1.0);
              final rect = Rect.lerp(
                Rect.fromCenter(center: center, width: 30, height: 30),
                Rect.fromLTWH(x, y, width, height),
                p,
              )!;
              return Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _Bubble(rect, center, p, flip),
                      ),
                    ),
                  ),
                  Positioned.fromRect(
                    rect: rect,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Opacity(
                        opacity: alpha,
                        child: Transform.scale(
                          scale: .8 + .2 * p,
                          alignment: flip
                              ? Alignment.topCenter
                              : Alignment.bottomCenter,
                          child: OverflowBox(
                            minWidth: width,
                            maxWidth: width,
                            minHeight: height,
                            maxHeight: height,
                            alignment: flip
                                ? Alignment.topCenter
                                : Alignment.bottomCenter,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: center.dx - 22,
                    top: center.dy - 22,
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      behavior: HitTestBehavior.opaque,
                      child: Center(
                        child: Transform.scale(
                          scale: .82 + .18 * p,
                          child: Container(
                            width: 33,
                            height: 33,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: ink,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${date.day}',
                              style: type(16, weight: w6, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.22,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Column(
                  children: [
                    SizedBox(
                      height: 49,
                      child: Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${date.day} de ${monthName(date).toLowerCase()}',
                                style: type(16.5, weight: w6),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FittedBox(
                              alignment: Alignment.centerRight,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                money(
                                  group.total,
                                  group.first.service.currency,
                                ),
                                style: type(18, weight: w6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: line),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: group.length,
                        itemExtent: 43,
                        itemBuilder: (context, i) {
                          final c = group[i];
                          return InkWell(
                            onTap: () => Navigator.pop(context, c),
                            child: Row(
                              children: [
                                Mark(c.service.brand, size: 29),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    c.service.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: type(16, weight: w5),
                                  ),
                                ),
                                if (c.paid)
                                  const Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: paidGreen,
                                  ),
                                Text(
                                  money(c.amount, c.service.currency),
                                  style: type(
                                    15.5,
                                    color: const Color(0xff555559),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends CustomPainter {
  final Rect body;
  final Offset center;
  final double progress;
  final bool flip;
  _Bubble(this.body, this.center, this.progress, this.flip);
  @override
  void paint(Canvas canvas, Size size) {
    final x = center.dx,
        y = center.dy,
        b = flip ? body.top : body.bottom,
        sign = flip ? -1 : 1;
    final base = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(20)));
    final r = 16 + 6.5 * progress;
    final join = Path()
      ..moveTo(x - 38, b - sign * 4)
      ..lineTo(x - 38, b)
      ..quadraticBezierTo(x - r, b, x - r, y)
      ..lineTo(x + r, y)
      ..quadraticBezierTo(x + r, b, x + 38, b)
      ..lineTo(x + 38, b - sign * 4)
      ..close();
    final circle = Path()..addOval(Rect.fromCircle(center: center, radius: r));
    var shape = Path.combine(PathOperation.union, base, circle);
    if (progress > .8) shape = Path.combine(PathOperation.union, shape, join);
    canvas.drawShadow(shape, Colors.black38, 14, false);
    canvas.drawPath(shape, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Bubble old) => old.body != body || center != old.center;
}
