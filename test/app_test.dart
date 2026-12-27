import 'dart:io';
import 'dart:convert';
import 'package:gestor_pagos/design.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_pagos/main.dart';
import 'package:gestor_pagos/device.dart';
import 'package:gestor_pagos/home_cards.dart';
import 'package:gestor_pagos/domain.dart';
import 'package:gestor_pagos/bootstrap.dart';
import 'package:gestor_pagos/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void screenTest(String name, WidgetTesterCallback run) {
  testWidgets(name, (tester) async {
    final shadows = debugDisableShadows;
    try {
      debugDisableShadows = false;
      await run(tester);
    } finally {
      debugDisableShadows = shadows;
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PaymentStore db;
  late DateTime today;
  final scenes =
      (jsonDecode(
                File('test/fixtures/escenarios.json').readAsStringSync(),
              )['months']
              as List)
          .cast<Map<String, dynamic>>();
  int pending(DateTime month) =>
      db.data.month(month, 'USD').where((c) => !c.paid).total;
  Future<void> seedScene(String id) async {
    final scene = scenes.firstWhere((m) => m['id'] == id);
    today = DateTime.parse(scene['today'] as String);
    for (final row in scene['rows'] as List) {
      final key = row[0] as String;
      final b = brandOf(
        const {
              'icloud-plus': 'icloud',
              'youtube-premium': 'youtube',
              'disney-plus': 'disney',
            }[key] ??
            key,
      );
      expect(b.key, isNot('personal'));
      await db.add(
        Service(
          name: b.name,
          brand: b.key,
          category: b.category,
          start: DateTime(today.year, today.month, row[1] as int),
          price: row[2] as int,
          currency: 'USD',
          period: Period.monthly,
        ),
      );
      if (row[3] as bool) {
        final c = db.data
            .month(today, 'USD')
            .singleWhere((c) => c.service.brand == b.key);
        await db.record(c, paid: true);
      }
    }
    expect(pending(today), scene['expected']['due']);
  }

  setUpAll(() async {
    sqfliteFfiInit();
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(() async {
    db = await openPaymentStore(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() async => db.close());
  Future<void> load(
    WidgetTester t, {
    Size size = const Size(390, 848),
    String? scene = 'A0',
    bool settle = true,
  }) async {
    today = DateTime(2026, 12, 17);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    if (size.height >= 800) {
      t.view.padding = const FakeViewPadding(top: 47, bottom: 24);
      addTearDown(t.view.resetPadding);
    }
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    if (scene != null) await t.runAsync(() => seedScene(scene));
    await t.pumpWidget(
      RepaintBoundary(
        key: const Key('preview'),
        child: PaymentsApp(store: db, today: today),
      ),
    );
    if (settle) await t.pumpAndSettle();
  }

  test(
    'El widget distingue meses y días válidos en los límites del calendario',
    () {
      expect(calendarTarget(20270100), (
        date: DateTime(2027, 1),
        showDay: false,
      ));
      expect(calendarTarget(20280229), (
        date: DateTime(2028, 2, 29),
        showDay: true,
      ));
      for (final invalid in [
        null,
        18991231,
        22010101,
        20270229,
        20270000,
        20271301,
        20270431,
      ]) {
        expect(calendarTarget(invalid), isNull);
      }
    },
  );

  testWidgets(
    'El widget abre enero, cambia de día en caliente y consume el destino una vez',
    (t) async {
      final messenger = t.binding.defaultBinaryMessenger;
      int? pendingTarget = 20270100;
      messenger.setMockMethodCallHandler(device, (call) async {
        if (call.method != 'calendarTarget') return null;
        final current = pendingTarget;
        pendingTarget = null;
        return current;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(device, null));
      await load(t);
      expect(find.text('Enero 2027', findRichText: true), findsOneWidget);
      Future<void> notify(int? next) async {
        pendingTarget = next;
        final delivered = messenger.handlePlatformMessage(
          device.name,
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('calendarReady'),
          ),
          (_) {},
        );
        await t.pumpAndSettle();
        await delivered;
      }

      await notify(20280229);
      expect(find.text('29 de febrero de 2028'), findsOneWidget);
      await notify(20270112);
      expect(find.text('12 de enero de 2027'), findsOneWidget);
      expect(find.text('29 de febrero de 2028'), findsNothing);
      await t.tap(find.byTooltip('Cerrar'));
      await t.pumpAndSettle();
      await notify(null);
      expect(find.text('12 de enero de 2027'), findsNothing);
      expect(find.text('Enero 2027', findRichText: true), findsOneWidget);
    },
  );

  Future<void> capture(WidgetTester t, String name) async {
    if (!const bool.fromEnvironment('CAPTURE') && !name.startsWith('frames/')) {
      return;
    }
    final box = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('preview')),
    );
    await t.runAsync(() async {
      final im = await box.toImage(pixelRatio: 2);
      final png = await im.toByteData(format: ui.ImageByteFormat.png);
      final file = File('artifacts/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      im.dispose();
    });
  }

  if (const bool.fromEnvironment('RECORD')) {
    var frame = 0;
    Future<void> play(WidgetTester t, int count) async {
      for (int i = 0; i < count; i++) {
        await t.pump(const Duration(microseconds: 33333));
        await capture(t, 'frames/${(frame++).toString().padLeft(4, "0")}');
      }
    }

    screenTest('Vídeo 1 · Bienvenida', (t) async {
      await load(t, scene: null, settle: false);
      await play(t, 84);
      await t.tap(find.text('Poner en orden'));
      await play(t, 65);
    });
    screenTest('Vídeo 2 · Calendario', (t) async {
      await load(t);
      await play(t, 24);
      for (final label in ['Mes siguiente', 'Mes anterior']) {
        await t.tap(find.byTooltip(label));
        await play(t, 64);
      }
    });
    screenTest('Vídeo 3 · Grupo y alta', (t) async {
      await load(t, scene: 'B0');
      await play(t, 20);
      await t.tap(find.text('24').first);
      await play(t, 62);
      await t.tapAt(const Offset(25, 60));
      await play(t, 26);
      await t.tap(find.byTooltip('Añadir pago'));
      await play(t, 39);
      await t.tap(find.text('Apple Music').first);
      await play(t, 35);
    });
  }

  screenTest('Deslizar sobre el papel en ambas direcciones y ambos ejes', (
    t,
  ) async {
    await load(t, size: const Size(360, 780));
    final paper = find.byKey(const Key('calendar-swipe'));
    final balance = find.byKey(const Key('balance'));
    final pageRect = t.getRect(paper), amountRect = t.getRect(balance);
    final agendaTop = t.getTopLeft(find.text('Próximos').first).dy;
    for (final (delta, label) in const [
      (Offset(26, 0), 'Diciembre'),
      (Offset(-112, 0), 'Enero'),
      (Offset(108, 0), 'Diciembre'),
      (Offset(0, -124), 'Enero'),
      (Offset(0, 112), 'Diciembre'),
      (Offset(106, 0), 'Noviembre'),
      (Offset(0, -106), 'Diciembre'),
    ]) {
      await t.drag(paper, delta);
      await t.pump();
      await t.pump(const Duration(milliseconds: 340));
      expect(t.getRect(paper), pageRect);
      expect(t.getRect(balance), amountRect);
      await t.pumpAndSettle();
      expect(t.getRect(paper), pageRect);
      expect(t.getRect(balance), amountRect);
      expect(t.getTopLeft(find.text('Próximos').first).dy, agendaTop);
      expect(
        find.textContaining(label, findRichText: true),
        findsWidgets,
        reason: 'Gesto $delta',
      );
    }
    expect(pending(today), 5897);
  });
  screenTest('Catálogo, búsqueda y formulario personalizado centrados', (
    t,
  ) async {
    await load(t, size: const Size(360, 780));
    await t.tap(find.byTooltip('Añadir pago'));
    await t.pumpAndSettle();
    final custom = find.byKey(const Key('custom-payment'));
    await t.drag(find.widgetWithText(ActionChip, 'Luz'), const Offset(0, -340));
    await t.pumpAndSettle();
    await t.ensureVisible(custom);
    await t.pumpAndSettle();
    expect(
      t.getCenter(find.text('Crear pago personalizado')).dx,
      closeTo(180, .5),
    );
    for (final term in ['Canva Pro', 'Xbox Game Pass', 'Mi recibo']) {
      await t.enterText(find.byType(TextField), term);
      await t.pumpAndSettle();
      if (term != 'Mi recibo') {
        expect(find.widgetWithText(ListTile, term), findsOneWidget);
      }
      expect(t.getCenter(find.text('Crear «$term»')).dx, closeTo(180, .5));
    }
    await t.tap(custom);
    await t.pumpAndSettle();
    for (final key in ['name', 'price', 'save']) {
      expect(t.getCenter(find.byKey(Key(key))).dx, closeTo(180, .5));
    }
  });
  screenTest('Recibo mensual sin monto, ingreso individual y cambio a fijo', (
    t,
  ) async {
    await load(t, size: const Size(360, 780));
    await t.tap(find.byTooltip('Añadir pago'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ActionChip, 'Luz'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Frecuencia'));
    await t.pumpAndSettle();
    await capture(t, 'frecuencia');
    await t.tap(find.text('Mensual').last);
    await t.pumpAndSettle();
    await capture(t, 'sin-monto');
    await t.tap(find.byKey(const Key('save')));
    await t.pumpAndSettle();
    expect(db.data.month(today, 'USD').missing, 1);
    expect(pending(today), 5897);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await capture(t, 'pendiente-variable');
    await t.tap(find.text('Luz').last);
    await t.pumpAndSettle();
    expect(find.text('Marcar como pagado'), findsNothing);
    await t.tap(find.text('Ingresar monto'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '48,24');
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(pending(today), 10721);
    expect(db.data.month(monthOf(today, 1), 'USD').missing, 1);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(find.text('Luz').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Tipo de monto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Monto fijo'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '54');
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(pending(today), 10721);
    expect(pending(monthOf(today, 1)), 7396 + 5400);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  });
  screenTest('A · Mes, cambio de año y navegación inversa', (t) async {
    await load(t);
    await capture(t, 'inicio');
    await t.tap(find.byTooltip('Mes siguiente'));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 340));
    await capture(t, 'giro');
    await t.pumpAndSettle();
    expect(find.textContaining('Enero', findRichText: true), findsWidgets);
    expect(pending(DateTime(2027, 1)), 7396);
    await capture(t, 'enero');
    await t.tap(find.byTooltip('Mes anterior'));
    await t.pumpAndSettle();
    expect(find.textContaining('Diciembre', findRichText: true), findsWidgets);
  });
  screenTest('B · Grupo del 24 anclado a la fecha', (t) async {
    await load(t, scene: 'B0');
    expect(db.data.month(today, 'USD').grouped[24]!.total, 4698);
    expect(find.text('3 pagos'), findsNothing);
    for (final name in ['Spotify', 'Figma', 'Netflix']) {
      expect(find.text(name), findsOneWidget);
    }
    await capture(t, 'mismo-dia');
    await t.tap(find.text('24').first);
    await t.pumpAndSettle();
    expect(find.text('24 de diciembre'), findsOneWidget);
    await capture(t, 'grupo');
    await t.tapAt(const Offset(25, 60));
    await t.pumpAndSettle();
    expect(find.text('24 de diciembre'), findsNothing);
    expect(pending(today), 5897);
  });
  screenTest('Menú de orden y detalle individual del mismo día', (t) async {
    await load(t, scene: 'B0');
    await t.tap(find.byTooltip('Ordenar'));
    await t.pumpAndSettle();
    await capture(t, 'orden');
    await t.tap(find.text('Por importe'));
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.text('Netflix')).dy,
      lessThan(t.getTopLeft(find.text('Spotify')).dy),
    );
    await t.tap(find.text('Netflix'));
    await t.pumpAndSettle();
    expect(find.text('Detalle del pago'), findsOneWidget);
    await capture(t, 'detalle');
    await t.tap(find.text('Editar importe de este pago'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '20,02');
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(db.data.month(today, 'USD').grouped[24]!.total, 4901);
  });
  screenTest('Chat GPT, plan, selector mensual y fecha de cobro', (t) async {
    await load(t, size: const Size(360, 780));
    await t.tap(find.byTooltip('Añadir pago'));
    await t.pumpAndSettle();
    await t.tap(find.text('Streaming').first);
    await t.pumpAndSettle();
    await capture(t, 'streaming');
    await t.tap(find.text('IA').first);
    await t.pumpAndSettle();
    await capture(t, 'ia');
    await t.enterText(find.byType(TextField), 'chat gpt');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('service-chatgpt')));
    await t.pumpAndSettle();
    await t.tap(find.text('Plus'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('price')), '20');
    await t.pumpAndSettle();
    await capture(t, 'plan');
    await t.tap(find.text('Próximo pago'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Mes siguiente').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('date-2027-01-12')));
    await t.pumpAndSettle();
    await capture(t, 'fecha');
    await t.tap(find.text('Confirmar fecha'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('save')));
    await t.pumpAndSettle();
    expect(db.data.services.last.name, 'ChatGPT Plus');
    expect(db.data.services.last.start, DateTime(2027, 1, 12));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  });
  screenTest(
    'El canal entrega páginas preparadas sin enviar cuadros de animación',
    (t) async {
      await load(t, scene: 'C854');
      final messenger = t.binding.defaultBinaryMessenger;
      final methods = <String>[];
      final march = 2027 * 12 + 2;
      Map? delivered;
      messenger.setMockMethodCallHandler(device, (call) async {
        methods.add(call.method);
        if (call.method == 'days') return 1;
        if (call.method == 'widgetPlan') {
          return {
            'months': [for (int i = -2; i <= 2; i++) march + i],
            'agenda': false,
            'pageVersion': 'test-24',
          };
        }
        if (call.method == 'deliver') delivered = call.arguments as Map;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(device, null));
      await t.runAsync(() => publish(db, background: true));
      expect(methods, ['days', 'widgetPlan', 'deliver']);
      expect(delivered?['pageVersion'], 'test-24');
      for (int i = -2; i <= 2; i++) {
        expect(delivered?['calendar:${march + i}'], isA<Uint8List>());
      }
      expect(delivered!.containsKey('agenda'), isFalse);
    },
  );

  screenTest('Render de widgets de inicio con marcas', (t) async {
    await load(t, scene: 'C854');
    await t.runAsync(() async {
      final cards = await renderCards(
        db.data,
        db.currency,
        DateTime(2027, 2, 14),
        months: [2027 * 12 + 1, 2027 * 12 + 2],
        includeAgenda: true,
      );
      expect(
        cards.keys,
        containsAll([
          'calendar:${2027 * 12 + 1}',
          'calendar:${2027 * 12 + 2}',
          'agenda',
        ]),
      );
      final other = await renderCards(
        db.data,
        db.currency,
        DateTime(2027, 2, 14),
        months: [2027 * 12 + 2],
        includeAgenda: false,
      );
      expect(other.keys, ['calendar:${2027 * 12 + 2}']);
      expect(other.values.single, cards['calendar:${2027 * 12 + 2}']);
      for (final e in cards.entries) {
        expect(e.value.length, greaterThan(5000));
        if (const bool.fromEnvironment('CAPTURE')) {
          final name = e.key == 'agenda'
              ? 'agenda'
              : e.key == 'calendar:${2027 * 12 + 1}'
              ? 'calendar'
              : 'next';
          await File('artifacts/widget_$name.png').writeAsBytes(e.value);
        }
      }
    });
  });
  screenTest('Configurar avisos, probar y solicitar los dos widgets', (
    t,
  ) async {
    const channel = MethodChannel('pagos/device');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'config') {
        return {
          'enabled': false,
          'allowed': true,
          'exact': true,
          'minute': 540,
          'days': 1,
        };
      }
      if (call.method == 'pin' || call.method == 'permission') return true;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await load(t, size: const Size(360, 780));
    Future<void> tap(Finder target) async {
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(find.byTooltip('Mis pagos'));
    await tap(find.text('Avisos de vencimiento'));
    await tap(find.byType(Switch));
    await tap(find.byIcon(Icons.add_circle_outline));
    await tap(find.text('Guardar'));
    expect(calls.last.arguments, {'enabled': true, 'days': 2, 'minute': 540});
    await tap(find.text('Enviar aviso de prueba'));
    expect(calls.last.method, 'test');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(find.text('Widgets'));
    await tap(find.text('Calendario'));
    await tap(find.text('Próximos pagos').last);
    expect(calls.where((e) => e.method == 'pin').map((e) => e.arguments), [
      0,
      1,
    ]);
  });
  screenTest('Ajustes y estadísticas en un teléfono de 360 puntos', (t) async {
    await load(t, size: const Size(360, 780), scene: 'C854');
    await t.tap(find.byTooltip('Mis pagos'));
    await t.pumpAndSettle();
    await capture(t, 'ajustes');
    await t.tap(find.text('Estadísticas'));
    await t.pumpAndSettle();
    await capture(t, 'estadisticas-movil');
    for (final item in ['Categorías', 'Meses']) {
      await t.tap(find.text(item));
      await t.pumpAndSettle();
      await capture(t, item == 'Meses' ? 'meses-movil' : 'categorias-movil');
    }
  });
  screenTest('Alta personalizada sin red y pago de recibo', (t) async {
    await load(t, scene: null);
    await capture(t, 'bienvenida');
    await t.tap(find.text('Poner en orden'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 560));
    await capture(t, 'organizando');
    await t.pumpAndSettle();
    expect(db.data.services, isEmpty);
    await capture(t, 'ejemplo');
    await t.tap(find.text('Añadir mi primer pago'));
    await t.pumpAndSettle();
    await capture(t, 'catalogo');
    await t.tap(find.widgetWithText(ActionChip, 'Luz'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('price')), '85,70');
    await t.pumpAndSettle();
    await capture(t, 'alta');
    await t.tap(find.byKey(const Key('save')));
    await t.pumpAndSettle();
    expect(db.data.month(today, 'PEN').total, 8570);
    await t.tap(find.text('Luz').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Marcar como pagado'));
    await t.pumpAndSettle();
    expect(db.data.month(today, 'PEN').single.paid, isTrue);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  });
  screenTest('Vista ancha y segmentos de estadísticas', (t) async {
    await load(t, size: const Size(980, 680), scene: 'C854');
    await capture(t, 'ancho');
    await t.tap(find.byTooltip('Estadísticas'));
    await t.pumpAndSettle();
    for (final tab in ['Categorías', 'Meses', 'Servicios']) {
      await t.tap(find.text(tab));
      await t.pumpAndSettle();
      if (tab != 'Servicios') {
        await capture(t, tab == 'Meses' ? 'meses' : 'categorias');
      }
    }
    await capture(t, 'estadisticas');
  });
  Finder day(String date) => find.byKey(ValueKey('calendar-day-$date'));
  Future<TestGesture> hold(WidgetTester t, String date) async {
    final finger = await t.startGesture(t.getCenter(day(date)));
    await t.pump(const Duration(milliseconds: 360));
    await t.pumpAndSettle();
    return finger;
  }

  screenTest('Fecha · soltar en un día ocupado y deshacer', (t) async {
    await load(t);
    final finger = await hold(t, '2026-12-18');
    expect(find.text('Fecha'), findsOneWidget);
    await finger.moveTo(t.getCenter(day('2026-12-21')));
    await t.pumpAndSettle();
    expect(find.text('Mover al 21 de diciembre de 2026'), findsOneWidget);
    expect(find.text('Este mes y los siguientes'), findsOneWidget);
    await capture(t, 'mover-dia');
    await finger.up();
    await t.pumpAndSettle();
    expect(db.data.month(today, 'USD').grouped[18], isNull);
    expect(db.data.month(today, 'USD').grouped[21], hasLength(2));
    expect(
      db.data
          .month(DateTime(2027, 2), 'USD')
          .singleWhere((c) => c.service.brand == 'spotify')
          .date
          .day,
      21,
    );
    expect(pending(today), 5897);
    await capture(t, 'movido');
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(db.data.moves, isEmpty);
    expect(db.data.monthlyDays, isEmpty);
    expect(
      db.data.month(today, 'USD').grouped[18]!.single.service.brand,
      'spotify',
    );
  });

  screenTest('Fecha · tarjeta, selector y salto al mes elegido', (t) async {
    await load(t, size: const Size(320, 590));
    final finger = await hold(t, '2026-12-28');
    await finger.moveTo(t.getCenter(find.text('Fecha')));
    await t.pumpAndSettle();
    await capture(t, 'tarjeta-fecha');
    await finger.up();
    await t.pumpAndSettle();
    expect(find.text('Editar fecha'), findsOneWidget);
    await t.tap(find.byTooltip('Mes siguiente').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('date-2027-01-12')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Confirmar fecha'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmar fecha'));
    await t.pumpAndSettle();
    expect(day('2027-01-12'), findsOneWidget);
    expect(
      db.data.month(DateTime(2027, 1), 'USD').grouped[12]!.single.service.brand,
      'netflix',
    );
    expect(pending(today), 4098);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(day('2026-12-18'), findsOneWidget);
    expect(pending(today), 5897);
  });

  screenTest('Fecha · tocar un grupo permite mover solo un pago', (t) async {
    await load(t, scene: 'B0');
    final finger = await hold(t, '2026-12-24');
    await t.pump(const Duration(milliseconds: 200));
    await t.pumpAndSettle();
    expect(find.text('Fecha'), findsNothing);
    expect(find.text('24 de diciembre'), findsOneWidget);
    await finger.moveBy(const Offset(65, 0));
    await finger.up();
    await t.pumpAndSettle();
    expect(db.data.moves, isEmpty);
    await t.tap(find.text('Netflix').last);
    await t.pumpAndSettle();
    await capture(t, 'editar-fecha');
    await t.tap(find.text('Editar fecha'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('date-2026-12-27')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Aplicar a los próximos meses'));
    await t.pumpAndSettle();
    await t.tap(find.text('Aplicar a los próximos meses'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Confirmar fecha'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmar fecha'));
    await t.pumpAndSettle();
    final groups = db.data.month(today, 'USD').grouped;
    expect(groups[24], hasLength(2));
    expect(groups[27]!.single.service.brand, 'netflix');
    expect(
      db.data
          .month(DateTime(2027, 1), 'USD')
          .singleWhere((c) => c.service.brand == 'netflix')
          .date
          .day,
      24,
    );
  });

  screenTest('Fecha · origen, día libre y cancelación del selector', (t) async {
    await load(t);
    final same = await hold(t, '2026-12-02');
    await same.up();
    await t.pumpAndSettle();
    expect(db.data.moves, isEmpty);
    final cancel = await hold(t, '2026-12-02');
    await cancel.moveTo(t.getCenter(find.text('Fecha')));
    await t.pumpAndSettle();
    await cancel.up();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Cerrar').last);
    await t.pumpAndSettle();
    expect(db.data.moves, isEmpty);
    final finger = await hold(t, '2026-12-02');
    await finger.moveTo(t.getCenter(day('2026-12-08')));
    await t.pumpAndSettle();
    await finger.up();
    await t.pumpAndSettle();
    expect(db.data.month(today, 'USD').grouped[8]!.single.paid, isTrue);
  });

  screenTest('C · Arrastrar Netflix a cancelar y deshacer', (t) async {
    await load(t, size: const Size(980, 680), scene: 'C854');
    final drag = await t.startGesture(t.getCenter(find.text('28').last));
    await t.pump(const Duration(milliseconds: 360));
    await t.pumpAndSettle();
    await drag.moveTo(t.getCenter(find.text('Cancelar')));
    await t.pumpAndSettle();
    await capture(t, 'arrastre');
    await drag.up();
    await t.pumpAndSettle();
    expect(pending(today), 5796);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(pending(today), 7595);
  });
  screenTest('Pantalla pequeña sin desbordamiento', (t) async {
    await load(t, size: const Size(320, 590));
    await t.tap(find.byTooltip('Mis pagos'));
    await t.pumpAndSettle();
    expect(find.text('Reactivar'), findsNothing);
  });
  screenTest('C · Alta de Apple Music con el teclado abierto', (t) async {
    await load(t, size: const Size(980, 680), scene: 'C854');
    await t.tap(find.byTooltip('Añadir pago'));
    await t.pumpAndSettle();
    await capture(t, 'catalogo-ancho');
    await t.tap(find.text('Apple Music').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 135));
    await capture(t, 'transicion-alta');
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('price')), '10.99');
    t.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    final button = find.byKey(const Key('save'));
    expect(t.getBottomRight(button).dy, lessThan(441));
    await t.tap(button);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(pending(today), 8694);
    await capture(t, 'alta-confirmada');
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  });
  screenTest('Movimiento reducido, seis semanas, texto ampliado y rotación', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await load(t, size: const Size(340, 680));
    await t.tap(find.byTooltip('Mes anterior'));
    await t.pumpAndSettle();
    expect(find.textContaining('Noviembre', findRichText: true), findsWidgets);
    expect(find.text('30'), findsWidgets);
    t.view.physicalSize = const Size(860, 390);
    await t.pumpAndSettle();
    await t.tap(find.text('Hoy'));
    await t.pumpAndSettle();
    expect(find.textContaining('Diciembre', findRichText: true), findsWidgets);
    expect(pending(today), 5897);
  });
  screenTest('Los 67 SVG de marca se pueden cargar juntos', (t) async {
    final logos = brands.where((e) => e.icon == null);
    expect(logos.length, 67);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(children: [for (final b in logos) Mark(b.key, size: 52)]),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(Mark), findsNWidgets(logos.length));
  });
}
