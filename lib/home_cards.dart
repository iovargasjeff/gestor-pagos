import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'calendar.dart';
import 'design.dart';
import 'domain.dart';

List<Charge> upcomingPayments(Ledger data, String code, DateTime today) {
  final list = <Charge>[];
  for (var i = 0; i <= 12 && list.length < 3; i++) {
    list.addAll(
      data
          .month(monthOf(today, i), code)
          .where((c) => !c.paid && !c.date.isBefore(today)),
    );
  }
  return list.take(3).toList();
}

class CalendarCard extends StatelessWidget {
  final List<Charge> charges;
  final DateTime today;
  final DateTime month;
  const CalendarCard(this.charges, this.today, this.month, {super.key});
  @override
  Widget build(BuildContext context) {
    final pending = charges.where((c) => !c.paid);
    return Padding(
      padding: const EdgeInsets.fromLTRB(3, 10, 3, 10),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          for (final i in [2, 1])
            Positioned.fill(
              left: i * 2,
              right: i * 2,
              top: i * 3,
              bottom: -i * 3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xfff5f5f6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xffdbdbdc)),
                ),
              ),
            ),
          PaperMonth(
            month: month,
            today: today,
            items: charges,
            summary: pending.isEmpty
                ? 'Al día'
                : 'Pendiente · ${pending.subtotal}',
            navigate: (_) {},
            open: (_, _, _) {},
            dragging: (_) {},
          ),
          const CustomPaint(painter: RingPainter()),
        ],
      ),
    );
  }
}

class UpcomingCard extends StatelessWidget {
  final List<Charge> charges;
  final DateTime today;
  const UpcomingCard(this.charges, this.today, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Próximos', style: type(20, weight: w6)),
            const Spacer(),
            Text(
              capital(DateFormat('d MMM', 'es').format(today)),
              style: type(13, color: secondary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (charges.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'Sin pagos próximos',
                style: type(14, color: secondary),
              ),
            ),
          ),
        for (final c in charges)
          SizedBox(
            height: 54,
            child: Row(
              children: [
                Mark(c.service.brand, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.service.name,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: type(15, weight: w6),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            c.date == today
                                ? 'Hoy'
                                : DateFormat('d MMM', 'es').format(c.date),
                            style: type(12, color: secondary),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  c.displayAmount,
                                  style: type(13, weight: w5),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

const calendarSize = Size(344, 344), agendaSize = Size(220, 220);

class CardPreview extends StatelessWidget {
  final Ledger data;
  final String code;
  const CardPreview(this.data, this.code, {super.key});
  @override
  Widget build(BuildContext context) {
    final now = dateOnly(DateTime.now());
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xffe6e7ec),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: FittedBox(
              child: SizedBox.fromSize(
                size: calendarSize,
                child: CalendarCard(data.month(now, code), now, monthOf(now)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: FittedBox(
              child: SizedBox.fromSize(
                size: agendaSize,
                child: UpcomingCard(upcomingPayments(data, code, now), now),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<Map<String, Uint8List>> renderCards(
  Ledger data,
  String code,
  DateTime now, {
  required Iterable<int> months,
  required bool includeAgenda,
}) async {
  await initializeDateFormatting('es');
  // Android comparte el índice año * 12 + mes (enero = 0).
  final pages = <int, DateTime>{
    for (final index in months) index: DateTime(index ~/ 12, index % 12 + 1),
  };
  final charges = {
    for (final e in pages.entries) e.key: data.month(e.value, code),
  };
  final next = includeAgenda ? upcomingPayments(data, code, now) : <Charge>[];
  final icons = <String, ui.Image>{};
  final paths = {
    if (pages.isNotEmpty) ...{
      'controls/atras': 'controls/atras',
      'controls/siguiente': 'controls/siguiente',
    },
    for (final c in [...charges.values.expand((page) => page), ...next])
      if (brandOf(c.service.brand).icon == null)
        c.service.brand: 'brands/${c.service.brand}',
  };
  try {
    for (final entry in paths.entries) {
      final key = entry.key;
      final info = await vg.loadPicture(
        SvgAssetLoader('assets/${entry.value}.svg'),
        null,
      );
      final recorder = ui.PictureRecorder();
      final scale = 100 / math.max(info.size.width, info.size.height);
      Canvas(recorder)
        ..scale(scale)
        ..drawPicture(info.picture);
      final pic = recorder.endRecording();
      icons[key] = await pic.toImage(
        (info.size.width * scale).ceil(),
        (info.size.height * scale).ceil(),
      );
      pic.dispose();
      info.picture.dispose();
    }
    return {
      for (final page in pages.entries)
        'calendar:${page.key}': await _paint(
          CalendarCard(charges[page.key]!, now, page.value),
          calendarSize,
          icons,
          2.5,
        ),
      if (includeAgenda)
        'agenda': await _paint(UpcomingCard(next, now), agendaSize, icons, 3),
    };
  } finally {
    for (final i in icons.values) {
      i.dispose();
    }
  }
}

// Android widgets cannot run a Flutter ticker. Sample the same paper curl
// as the app and send a single, bounded RGBA frame per launcher update.
Future<void> animateWidgetPage(
  Uint8List previous,
  Uint8List next,
  bool reverse,
  Future<bool> Function(Uint8List) present,
) async {
  const side = 488;
  Future<ui.Image> decode(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png, targetWidth: side);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  final front = await decode(reverse ? next : previous);
  try {
    final under = await decode(reverse ? previous : next);
    try {
      final clock = Stopwatch()..start();
      const duration = 560;
      for (var step = 1; step < 14; step++) {
        final remaining = step * 40 - clock.elapsedMilliseconds;
        if (remaining > 0) {
          await Future<void>.delayed(Duration(milliseconds: remaining));
        }
        if (clock.elapsedMilliseconds >= duration) break;
        // Skip late frames instead of queueing them behind a slow launcher.
        step = math.max(step, clock.elapsedMilliseconds ~/ 40);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawImage(under, Offset.zero, Paint());
        canvas.scale(side / calendarSize.width);
        TurnPainter(
          front,
          AlwaysStoppedAnimation(step / 14),
          reverse,
        ).paint(canvas, calendarSize);
        final picture = recorder.endRecording();
        final ui.Image frame;
        try {
          frame = await picture.toImage(side, side);
        } finally {
          picture.dispose();
        }
        try {
          final bytes = await frame.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          if (bytes == null || !await present(bytes.buffer.asUint8List())) {
            break;
          }
        } finally {
          frame.dispose();
        }
      }
    } finally {
      under.dispose();
    }
  } finally {
    front.dispose();
  }
}

Future<Uint8List> _paint(
  Widget child,
  Size size,
  Map<String, ui.Image> icons,
  double ratio,
) async {
  final boundary = RenderRepaintBoundary();
  final constraints = BoxConstraints.tight(size);
  final view = RenderView(
    view: WidgetsBinding.instance.platformDispatcher.implicitView!,
    configuration: ViewConfiguration(
      logicalConstraints: constraints,
      physicalConstraints: constraints,
    ),
    child: boundary,
  );
  final pipeline = PipelineOwner()..rootNode = view;
  final focus = FocusManager();
  final owner = BuildOwner(focusManager: focus);
  view.prepareInitialFrame();
  final element = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: ui.TextDirection.ltr,
        child: DefaultTextStyle(
          style: const TextStyle(fontFamily: 'Inter', color: ink),
          child: PrintedMarks(icons, child: child),
        ),
      ),
    ),
  ).attachToRenderTree(owner);
  try {
    owner.buildScope(element);
    owner.finalizeTree();
    pipeline.flushLayout();
    pipeline.flushCompositingBits();
    pipeline.flushPaint();
    final image = await boundary.toImage(pixelRatio: ratio);
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
    ).attachToRenderTree(owner, element);
    owner.buildScope(element);
    owner.finalizeTree();
    pipeline.rootNode = null;
    view.dispose();
    boundary.dispose();
    pipeline.dispose();
    focus.dispose();
  }
}
