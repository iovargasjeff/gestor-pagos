import 'controls.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'actions.dart';
import 'agenda.dart';
import 'calendar.dart';
import 'design.dart';
import 'domain.dart';
import 'device.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'editor.dart';
import 'group.dart';
import 'insights.dart';
import 'store.dart';
import 'tools_sheet.dart';
import 'welcome.dart';

class Home extends StatefulWidget {
  final PaymentStore store;
  final DateTime? today;
  const Home({super.key, required this.store, this.today});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late DateTime today = dateOnly(widget.today ?? DateTime.now());
  late DateTime month = monthOf(today), summary = month;
  PaymentStore get store => widget.store;
  final face = GlobalKey();
  late final AnimationController turn;
  DateTime? selectedDay;
  ui.Image? sheet;
  bool reversing = false, busy = false;
  late bool welcome = store.data.services.isEmpty;
  Charge? dragged;
  final dropZone = ValueNotifier<Change?>(null);
  final hoverDay = ValueNotifier<DateTime?>(null);
  Timer? midnight;
  CalendarTarget? _pendingCalendar;
  bool _dayPanel = false;
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  @override
  void initState() {
    super.initState();
    turn = AnimationController(vsync: this, duration: ms(783));
    WidgetsBinding.instance.addObserver(this);
    if (_android) {
      device.setMethodCallHandler((call) async {
        if (call.method == 'calendarReady') await _readCalendar();
      });
      unawaited(_readCalendar());
    }
    schedule();
  }

  Future<void> _readCalendar() async {
    try {
      final target = calendarTarget(
        await device.invokeMethod<int>('calendarTarget'),
      );
      if (!mounted || target == null) return;
      _pendingCalendar = target;
      if (_dayPanel) Navigator.of(context).pop();
      await WidgetsBinding.instance.endOfFrame;
      _applyCalendar();
    } on MissingPluginException {
      // No Android widget host in a Flutter-only test.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Leave an active editor intact. Apply the last tap when it closes.
    if (ModalRoute.isCurrentOf(context) == true && _pendingCalendar != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyCalendar());
    }
  }

  void _applyCalendar() {
    final target = _pendingCalendar;
    if (!mounted ||
        target == null ||
        busy ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _pendingCalendar = null;
    setState(() {
      welcome = false;
      selectedDay = null;
      month = summary = monthOf(target.date);
    });
    if (target.showDay) unawaited(_widgetDay(target.date));
  }

  Future<void> _widgetDay(DateTime day) async {
    final items = store.data
        .month(monthOf(day), store.currency)
        .where((c) => c.date == day);
    _dayPanel = true;
    final picked = await panel<Object>(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(
            '${day.day} de ${monthName(day).toLowerCase()} de ${day.year}',
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Sin pagos para este día',
                textAlign: TextAlign.center,
                style: type(15, color: secondary),
              ),
            )
          else
            CardRows([
              for (final c in items)
                OptionRow(
                  c.service.name,
                  leading: Mark(c.service.brand, size: 34),
                  caption: c.paid ? 'Pagado' : 'Pendiente',
                  trailing: Text(c.displayAmount, style: type(15, weight: w6)),
                  onTap: () => Navigator.pop(ctx, c),
                ),
            ]),
          const SizedBox(height: 14),
          Capsule('Añadir pago', () => Navigator.pop(ctx, day), dark: true),
        ],
      ),
    );
    _dayPanel = false;
    if (!mounted) return;
    if (picked is Charge) await edit(picked);
    if (picked is DateTime) await add(picked);
  }

  void schedule() {
    if (widget.today != null) return;
    midnight?.cancel();
    final now = DateTime.now();
    midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      refresh,
    );
  }

  void refresh() {
    if (!mounted || widget.today != null) return;
    final now = dateOnly(DateTime.now());
    if (now != today) {
      setState(() {
        if (month == monthOf(today) && !busy) summary = month = monthOf(now);
        today = now;
      });
    }
    schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    midnight?.cancel();
    if (_android) device.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    turn.dispose();
    dropZone.dispose();
    hoverDay.dispose();
    sheet?.dispose();
    super.dispose();
  }

  Future<void> navigate(int step) async {
    if (busy || dragged != null) return;
    final next = step == 0 ? monthOf(today) : monthOf(month, step);
    if (next.year < 1900 || next.year > 2200) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => month = summary = next);
      return;
    }
    busy = true;
    final backward = next.isBefore(month);
    final old = month;
    try {
      // La pulsación de la flecha invalida la pintura de la hoja.
      if (backward) setState(() => preview = next);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final target =
          (backward ? backFace : face).currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (target == null || !target.hasSize) return;
      final image = target.toImageSync(
        pixelRatio: math.min(2.5, MediaQuery.devicePixelRatioOf(context)),
      );
      setState(() {
        reversing = backward;
        preview = null;
        month = backward ? old : next;
        sheet = image;
      });
      await turn.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) {
        final previous = sheet;
        setState(() {
          sheet = null;
          preview = null;
          summary = month = next;
          busy = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          previous?.dispose();
          _applyCalendar();
        });
      }
    }
  }

  Future<void> add([DateTime? date]) async {
    if (busy) return;
    final added = await addPayment(
      context,
      store,
      date ?? (month == monthOf(today) ? today : month),
    );
    if (!mounted || added == null) return;
    setState(() => month = summary = monthOf(added.start));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${added.name} · ${shortDate(added.start, today)}'),
      ),
    );
  }

  Future<void> edit(Charge item, {Change? action, DateTime? destination}) =>
      updateCharge(
        context,
        store,
        item,
        action: action,
        destination: destination,
        onMoved: (date) {
          if (mounted && !busy && month != monthOf(date)) {
            setState(() => month = summary = monthOf(date));
          }
        },
      );

  Future<void> open(DateTime date, List<Charge> list, Offset pos) async {
    if (busy) return;
    if (list.isEmpty) {
      await add(date);
      return;
    }
    Charge? selected;
    if (list.length == 1) {
      selected = list.first;
    } else {
      setState(() => selectedDay = date);
      selected = await showGroup(context, list, pos);
      if (mounted) setState(() => selectedDay = null);
    }
    if (mounted && selected != null) {
      await edit(selected);
    }
  }

  void insights() => Navigator.push(
    context,
    PageRouteBuilder<void>(
      transitionDuration: motion(context, 267),
      reverseTransitionDuration: motion(context, 233),
      pageBuilder: (_, _, _) => Insights(store, month),
      transitionsBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    ),
  );
  Future<void> settings() async {
    await panel<void>(
      context,
      (ctx) => ListenableBuilder(
        listenable: store,
        builder: (_, _) {
          final inactive = store.data.services.where(
            (s) => s.status != Status.active,
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('Ajustes'),
              if (defaultTargetPlatform == TargetPlatform.android) ...[
                DeviceTools(store),
                const SizedBox(height: 12),
              ],
              CardRows([
                OptionRow(
                  'Estadísticas',
                  leading: const Glyph('estadisticas'),
                  trailing: const Glyph(
                    'siguiente',
                    size: 17,
                    color: secondary,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    insights();
                  },
                ),
              ]),
              const SizedBox(height: 24),
              Text('Moneda del calendario', style: type(16, weight: w6)),
              const SizedBox(height: 12),
              Segments(
                const ['Soles  S/', 'Dólares  USD'],
                currencies.indexOf(store.currency),
                (i) => store.select(currencies[i]),
              ),
              const SizedBox(height: 9),
              Text(
                'Cada moneda tiene su propio saldo. Cambiar de vista conserva los importes originales.',
                style: type(13, color: secondary),
              ),
              if (inactive.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Servicios inactivos', style: type(16, weight: w6)),
                const SizedBox(height: 10),
                CardRows([
                  for (final s in inactive)
                    OptionRow(
                      s.name,
                      caption: s.status == Status.paused
                          ? 'En pausa'
                          : 'Cancelado',
                      leading: Mark(s.brand),
                      trailing: const Pill(
                        'Reactivar',
                        arrow: false,
                        bg: Colors.white,
                        color: ink,
                      ),
                      onTap: () => store.status(s, Status.active),
                    ),
                ]),
              ],
              const SizedBox(height: 24),
              CardRows([
                const OptionRow(
                  'Datos en este celular',
                  caption: 'Sin cuenta ni sincronización',
                  leading: Icon(
                    Icons.phone_iphone_rounded,
                    size: 20,
                    color: ink,
                  ),
                ),
                if (store.data.services.isEmpty)
                  OptionRow(
                    'Usar datos de ejemplo',
                    leading: const Glyph('agregar'),
                    onTap: () async {
                      await store.examples(today);
                      if (mounted) {
                        setState(() => month = summary = monthOf(today));
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                if (store.hasSamples)
                  OptionRow(
                    'Quitar datos de ejemplo',
                    leading: const Glyph('eliminar', color: danger),
                    color: danger,
                    onTap: () async {
                      await store.clearSamples();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
              ]),
              const SizedBox(height: 22),
              Capsule('Añadir pago', () {
                Navigator.pop(ctx);
                add();
              }, dark: true),
            ],
          );
        },
      ),
    );
  }

  Widget toolbar(bool wide) => Row(
    children: [
      if (!wide)
        IconButton(
          tooltip: 'Mis pagos',
          onPressed: settings,
          icon: const Glyph('ajustes', color: secondary),
        ),
      Expanded(
        child: Text(
          'Mis pagos',
          textAlign: wide ? TextAlign.left : TextAlign.center,
          style: type(19, weight: w6),
        ),
      ),
      if (!wide)
        IconButton(
          tooltip: 'Añadir pago',
          onPressed: add,
          icon: const Icon(
            Icons.add_circle_outline_rounded,
            color: secondary,
            size: 23,
          ),
        ),
    ],
  );
  Widget balance(List<Charge> available) {
    final pending = available.where((c) => !c.paid);
    final total = pending.total;
    final missing = pending.missing;
    final label = missing > 0
        ? 'Pendiente · $missing por definir'
        : monthOf(today) == summary
        ? 'Pendiente este mes'
        : 'Pendiente en ${monthName(summary).toLowerCase()}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          key: const Key('balance'),
          width: double.infinity,
          height: 56,
          child: total == 0 && missing > 0
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Por definir', style: type(38, weight: w6)),
                )
              : RollingAmount(money(total, store.currency)),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 20,
          child: AnimatedSwitcher(
            duration: motion(context, 260),
            child: FittedBox(
              key: ValueKey(label),
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: type(14, color: secondary),
              ),
            ),
          ),
        ),
      ],
    );
  }

  DateTime? preview;
  final backFace = GlobalKey();
  double _distance = 0;
  void _startSwipe(DragStartDetails _) => _distance = 0;
  void _endSwipe(DragEndDetails _) {
    if (_distance.abs() >= 44 && !busy && dragged == null) {
      navigate(_distance > 0 ? 1 : -1);
    }
    _distance = 0;
  }

  Widget paper(List<Charge> charges, bool wide) {
    const height = paperHeight;
    return GestureDetector(
      key: const Key('calendar-swipe'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: _startSwipe,
      onHorizontalDragUpdate: (d) => _distance -= d.delta.dx,
      onHorizontalDragEnd: _endSwipe,
      onVerticalDragStart: _startSwipe,
      onVerticalDragUpdate: (d) => _distance -= d.delta.dy,
      onVerticalDragEnd: _endSwipe,
      child: SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            for (int n = 2; n > 0; n--)
              Positioned(
                left: n * 1.4,
                right: n * 1.4,
                top: n * 3.5,
                bottom: n * -3.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xfff6f6f6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xffdbdbdc)),
                    boxShadow: n == 2
                        ? const [
                            BoxShadow(
                              offset: Offset(0, 9),
                              blurRadius: 20,
                              color: Color(0x12000000),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
            if (preview case final target?)
              ExcludeSemantics(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    key: backFace,
                    child: PaperMonth(
                      sundayFirst: wide,
                      month: target,
                      today: today,
                      items: store.data.month(target, store.currency),
                      navigate: navigate,
                      open: open,
                      dragging: (_) {},
                    ),
                  ),
                ),
              ),
            RepaintBoundary(
              key: face,
              child: PaperMonth(
                sundayFirst: wide,
                selectedDay: selectedDay,
                month: month,
                today: today,
                items: charges,
                navigate: navigate,
                open: open,
                dropZone: dropZone,
                hoverDay: hoverDay,
                move: (c, date) =>
                    edit(c, action: Change.date, destination: date),
                dragging: (c) {
                  if (mounted) {
                    dropZone.value = null;
                    hoverDay.value = null;
                    setState(() => dragged = c);
                  }
                },
              ),
            ),
            const IgnorePointer(child: CustomPaint(painter: RingPainter())),
            if (sheet != null) ...[
              IgnorePointer(
                child: CustomPaint(
                  painter: TurnPainter(sheet!, turn, reversing),
                ),
              ),
              AnimatedBuilder(
                animation: turn,
                builder: (_, __) => IgnorePointer(
                  child: Opacity(
                    opacity:
                        (reversing ? 1 - turn.value : turn.value) > .77 ||
                            (reversing ? 1 - turn.value : turn.value) < .39
                        ? 1
                        : 0,
                    child: const CustomPaint(painter: RingPainter()),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget agenda(List<Charge> charges) {
    if (store.data.services.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Todos tus pagos en un calendario',
            style: type(17, weight: w6),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 7),
          Text(
            'Organiza tus suscripciones y recibos.\nConsulta cuánto queda por pagar.',
            textAlign: TextAlign.center,
            style: type(13, color: secondary),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: Capsule('Añadir mi primer pago', add, dark: true),
          ),
          const SizedBox(height: 8),
          Capsule('Usar datos de ejemplo', () async {
            await store.examples(today);
            if (mounted) setState(() => month = summary = monthOf(today));
          }),
        ],
      );
    }
    return AnimatedSwitcher(
      duration: motion(context, 245),
      child: Agenda(
        charges,
        today,
        open,
        add,
        key: ValueKey((summary, store.currency)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => welcome
      ? Welcome(
          today: today,
          skip: () => setState(() => welcome = false),
          create: () {
            setState(() => welcome = false);
            add();
          },
          examples: () async {
            await store.examples(today);
            if (mounted) setState(() => welcome = false);
          },
        )
      : Scaffold(
          body: SafeArea(
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final charges = store.data.month(month, store.currency);
                return LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth >= 760;
                    final h = box.maxHeight;
                    final gutter = box.maxWidth < 365 ? 16.0 : 24.0;
                    final available = summary == month
                        ? charges
                        : store.data.month(summary, store.currency);
                    final compact = h < 750;
                    final top = h < 690
                            ? 5.0
                            : compact
                            ? 12.0
                            : 24.0,
                        gap = h < 690
                            ? 26.0
                            : compact
                            ? 32.0
                            : 44.0;
                    final fixed =
                        52 + top + 80 + gap + paperHeight + (compact ? 26 : 42);
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final agendaH = math.max(
                      h - fixed,
                      store.data.services.isEmpty ? 196.0 * scale : 148.0,
                    );
                    final left = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: top),
                        balance(available),
                        SizedBox(height: gap),
                        paper(charges, wide),
                      ],
                    );
                    final content = wide
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(27, 0, 20, 0),
                            child: Column(
                              children: [
                                SizedBox(height: 55, child: toolbar(true)),
                                const SizedBox(height: 13),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 10,
                                        child: SingleChildScrollView(
                                          clipBehavior: Clip.none,
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 30,
                                            ),
                                            child: left,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 52),
                                      Expanded(
                                        flex: 11,
                                        child: dragged == null
                                            ? SingleChildScrollView(
                                                child: SizedBox(
                                                  height: math.max(240, h - 68),
                                                  child: agenda(available),
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                      const SizedBox(width: 18),
                                      SingleChildScrollView(
                                        child: Column(
                                          children: [
                                            IconButton.outlined(
                                              onPressed: settings,
                                              tooltip: 'Mis pagos',
                                              icon: const Glyph('ajustes'),
                                            ),
                                            const SizedBox(height: 10),
                                            IconButton.outlined(
                                              onPressed: insights,
                                              tooltip: 'Estadísticas',
                                              icon: const Glyph('estadisticas'),
                                            ),
                                            const SizedBox(height: 10),
                                            IconButton.filled(
                                              onPressed: add,
                                              tooltip: 'Añadir pago',
                                              icon: const Glyph(
                                                'agregar',
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 490),
                              child: SingleChildScrollView(
                                physics: fixed + agendaH > h
                                    ? null
                                    : const NeverScrollableScrollPhysics(),
                                child: Column(
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: gutter - 16,
                                      ),
                                      child: SizedBox(
                                        height: 52,
                                        child: toolbar(false),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: gutter,
                                      ),
                                      child: left,
                                    ),
                                    SizedBox(height: compact ? 26 : 42),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: gutter,
                                      ),
                                      child: SizedBox(
                                        height: agendaH,
                                        child: AnimatedOpacity(
                                          opacity: dragged == null ? 1 : 0,
                                          duration: motion(context, 180),
                                          child: agenda(available),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                    return Stack(
                      children: [
                        Positioned.fill(child: content),
                        if (dragged case final item?)
                          Positioned(
                            bottom: 0,
                            left: wide ? box.maxWidth * .40 : 0,
                            right: 0,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 1, end: 0),
                              duration: motion(context, 255),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, c) => FractionalTranslation(
                                translation: Offset(0, v),
                                child: c,
                              ),
                              child: Targets(
                                item,
                                dropZone,
                                hoverDay,
                                (change) => edit(item, action: change),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        );
}
