import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'calendar.dart';
import 'design.dart';
import 'domain.dart';

class Welcome extends StatefulWidget {
  final DateTime today;
  final VoidCallback skip, create, examples;
  const Welcome({
    super.key,
    required this.today,
    required this.skip,
    required this.create,
    required this.examples,
  });
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> with TickerProviderStateMixin {
  late final fall = AnimationController(vsync: this, duration: ms(2000));
  late final sort = AnimationController(vsync: this, duration: ms(1130));
  late final sample = previewCharges(widget.today);
  bool started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      fall.value = 1;
      sort.value = 1;
    } else if (!started) {
      fall.forward();
    }
    started = true;
  }

  @override
  void dispose() {
    fall.dispose();
    sort.dispose();
    super.dispose();
  }

  // Posición horizontal, altura sobre la base en fichas y giro al reposar.
  static const pile = [
    (.094, .63, .26),
    (.299, .50, -.025),
    (.502, .50, 1.54),
    (.704, .50, .01),
    (.903, .51, -.04),
    (.178, 1.76, .33),
    (.386, 1.66, -.77),
    (.665, 1.62, .4),
    (.903, 1.61, .07),
    (.51, 2.78, -.62),
    (.782, 2.77, -.20),
  ];
  double phase(double t, double delay, double span) =>
      ((t - delay) / span).clamp(0, 1);
  @override
  Widget build(BuildContext context) {
    const height = paperHeight;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: AnimatedBuilder(
                animation: Listenable.merge([fall, sort]),
                builder: (_, _) {
                  final f = fall.value, p = sort.value;
                  final paid = p > .65;
                  final total = sample
                      .asMap()
                      .entries
                      .where(
                        (e) =>
                            f >= .23 + e.key * .062 && (!paid || !e.value.paid),
                      )
                      .map((e) => e.value)
                      .total;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: widget.skip,
                            child: Text(
                              'Omitir',
                              style: type(14, color: secondary),
                            ),
                          ),
                        ],
                      ),
                      Center(child: RollingAmount(money(total, 'USD'))),
                      Text(
                        paid
                            ? 'Pendiente este mes · Ejemplo'
                            : 'Al mes · Ejemplo',
                        textAlign: TextAlign.center,
                        style: type(14, color: secondary),
                      ),
                      const SizedBox(height: 28),
                      ExcludeSemantics(
                        child: IgnorePointer(
                          child: SizedBox(
                            height: height,
                            child: LayoutBuilder(
                              builder: (context, b) {
                                final w = b.maxWidth;
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    if (p > 0)
                                      Positioned.fill(
                                        child: Opacity(
                                          opacity: Curves.easeOut.transform(
                                            phase(p, 0, .55),
                                          ),
                                          child: Stack(
                                            fit: StackFit.expand,
                                            clipBehavior: Clip.none,
                                            children: [
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  boxShadow: const [
                                                    panelShadow,
                                                  ],
                                                ),
                                                child: PaperMonth(
                                                  month: monthOf(widget.today),
                                                  today: widget.today,
                                                  items: p >= 1
                                                      ? sample
                                                      : const [],
                                                  navigate: (_) {},
                                                  open: (_, _, _) {},
                                                  dragging: (_) {},
                                                ),
                                              ),
                                              const CustomPaint(
                                                painter: RingPainter(),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    if (p < 1)
                                      for (final (i, c) in sample.indexed)
                                        tile(c, i, w, height, f, p),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 194),
                        child: AnimatedSwitcher(
                          duration: motion(context, 260),
                          child: p < .43
                              ? Column(
                                  key: const ValueKey('pile'),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Los pagos se acumulan',
                                      textAlign: TextAlign.center,
                                      style: type(19, weight: w6),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Una suscripción aquí, un recibo allá.\nMira cuánto suman en un mes.',
                                      textAlign: TextAlign.center,
                                      style: type(14, color: secondary),
                                    ),
                                    const SizedBox(height: 23),
                                    Capsule('Poner en orden', () {
                                      if (sort.isAnimating) return;
                                      fall.value = 1;
                                      sort.forward();
                                    }, dark: true),
                                  ],
                                )
                              : Column(
                                  key: const ValueKey('organized'),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Tus pagos en un calendario',
                                      textAlign: TextAlign.center,
                                      style: type(18, weight: w6),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Consulta los próximos vencimientos y lo que ya pagaste.',
                                      textAlign: TextAlign.center,
                                      style: type(14, color: secondary),
                                    ),
                                    const SizedBox(height: 16),
                                    Capsule(
                                      'Añadir mi primer pago',
                                      widget.create,
                                      dark: true,
                                    ),
                                    const SizedBox(height: 10),
                                    Capsule(
                                      'Usar datos de ejemplo',
                                      widget.examples,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget tile(Charge c, int i, double w, double h, double f, double p) {
    final (x, y, angle) = pile[i];
    final s = w * .179;
    final time = phase(f, .062 * i, .365);
    final bounce = Curves.bounceOut.transform(time);
    final start = Offset(w * x, (h - y * s) * bounce);
    final n = firstColumn(widget.today, false) + c.date.day - 1;
    final end = Offset(
      w * (.108 + .1307 * (n % 7)),
      gridTop + rowHeight * (n ~/ 7 + .5),
    );
    final t = Curves.easeInOutCubic.transform(phase(p, (i % 4) * .055, .835));
    final arc = math.sin(math.pi * t);
    final center =
        Offset.lerp(start, end, t)! +
        Offset((i % 2 == 0 ? 1 : -1) * arc * 17, -arc * (38 + 4 * i));
    final side = s * (1 - t) + 29 * t;
    final last = ['spotify', 'notion', 'dropbox'].contains(c.service.brand)
        ? -.115
        : .105;
    return Positioned(
      left: center.dx - side / 2,
      top: center.dy - side / 2,
      child: Opacity(
        opacity: phase(time, 0, .33),
        child: Mark(
          c.service.brand,
          sticker: true,
          size: side,
          angle:
              (angle + (1 - time) * (i.isEven ? .85 : -.85)) * (1 - t) +
              last * t,
        ),
      ),
    );
  }
}
