import 'date_sheet.dart';
import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'design.dart';
import 'controls.dart';
import 'domain.dart';
import 'store.dart';

Future<Service?> addPayment(
  BuildContext context,
  PaymentStore store,
  DateTime date,
) => showGeneralDialog<Service>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Cerrar alta',
  barrierColor: Colors.black26,
  transitionDuration: motion(context, 245),
  transitionBuilder: (ctx, a, _, child) => ScaleTransition(
    alignment: Alignment.centerRight,
    scale: CurvedAnimation(
      parent: a,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    child: child,
  ),
  pageBuilder: (ctx, _, __) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 620,
            maxHeight: MediaQuery.sizeOf(ctx).height * .93,
          ),
          child: Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            child: _Editor(store, date),
          ),
        ),
      ),
    ),
  ),
);

class _Editor extends StatefulWidget {
  final PaymentStore store;
  final DateTime date;
  const _Editor(this.store, this.date);
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  Brand? chosen;
  String filter = 'Todos';
  final surface = GlobalKey();
  final lifted = ValueNotifier<Brand?>(null);
  Offset? origin;
  bool landed = false;
  final name = TextEditingController(),
      amount = TextEditingController(),
      search = TextEditingController();
  late DateTime date = widget.date;
  late String currency = widget.store.currency;
  Period period = Period.monthly;
  bool variable = false;
  bool get perReceipt => period != Period.once && variable;
  bool get validAmount =>
      parsePrice(amount.text) != null ||
      (perReceipt && amount.text.trim().isEmpty);
  bool trial = false, saving = false;
  String? error;
  @override
  void dispose() {
    lifted.dispose();
    name.dispose();
    amount.dispose();
    search.dispose();
    super.dispose();
  }

  void select(Brand b, [BuildContext? tile]) {
    origin = null;
    landed = false;
    if (tile != null && !MediaQuery.disableAnimationsOf(context)) {
      final box = tile.findRenderObject()! as RenderBox;
      final parent = surface.currentContext!.findRenderObject()! as RenderBox;
      origin = box.localToGlobal(
        Offset(box.size.width / 2, 24),
        ancestor: parent,
      );
      lifted.value = b;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      chosen = b;
      period = Period.monthly;
      variable = const {'luz', 'agua'}.contains(b.key);
      trial = false;
      date = widget.date;
      amount.clear();
      name.text = b.key == 'personal' ? search.text : b.name;
      error = null;
    });
  }

  void back() {
    lifted.value = null;
    setState(() {
      chosen = null;
      origin = null;
    });
  }

  Future<void> submit() async {
    final price = parsePrice(amount.text);
    if (!validAmount || name.text.trim().isEmpty || saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    final s = Service(
      name: name.text.trim(),
      brand: chosen!.key,
      category: chosen!.category,
      start: date,
      price: perReceipt ? null : price,
      currency: currency,
      period: period,
    );
    try {
      await widget.store.add(s, firstAmount: perReceipt ? price : null);
      if (mounted) Navigator.pop(context, s);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'No se pudo guardar. Vuelve a intentarlo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Service>(
      canPop: chosen == null && !saving,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && chosen != null && !saving) back();
      },
      child: Column(
        children: [
          SizedBox(
            height: 60,
            width: double.infinity,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text('Nuevo pago', style: type(17, weight: w6)),
                Positioned(
                  left: 10,
                  child: IconButton(
                    tooltip: chosen == null ? 'Cerrar' : 'Volver',
                    icon: Glyph(chosen == null ? 'cerrar' : 'atras'),
                    onPressed: saving
                        ? null
                        : () {
                            if (chosen == null) {
                              Navigator.pop(context);
                            } else {
                              back();
                            }
                          },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              key: surface,
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: motion(context, 270),
                  transitionBuilder: (child, a) => SlideTransition(
                    position:
                        Tween(
                          begin: Offset(
                            child.key == const ValueKey('catalog') ? -.18 : .65,
                            0,
                          ),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: a,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: FadeTransition(
                      opacity: CurvedAnimation(
                        parent: a,
                        curve: child.key == const ValueKey('catalog')
                            ? const Interval(.54, 1)
                            : const Interval(.2, .93),
                      ),
                      child: child,
                    ),
                  ),
                  child: chosen == null ? catalog() : form(chosen!),
                ),
                if (origin != null && !landed)
                  IgnorePointer(
                    child: LayoutBuilder(
                      builder: (_, constraints) =>
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: motion(context, 270),
                            curve: Curves.easeInOutCubic,
                            onEnd: () {
                              if (mounted) setState(() => landed = true);
                            },
                            builder: (_, t, _) {
                              final p = Offset.lerp(
                                origin!,
                                Offset(constraints.maxWidth / 2, 43),
                                t,
                              )!;
                              final side = 48 + t * 26;
                              return Stack(
                                children: [
                                  Positioned(
                                    left: p.dx - side / 2,
                                    top: p.dy - side / 2 - 65 * t * (1 - t),
                                    child: Mark(
                                      chosen!.key,
                                      size: side,
                                      angle: -.075 * t,
                                      sticker: true,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget catalog() {
    String normalize(String s) => s
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final q = normalize(search.text);
    const aliases = {
      'chatgpt':
          'openai chat gpt plus chatgpt pro chatgpt go inteligencia artificial',
      'prime': 'prime video',
      'gemini': 'gemini advanced google ai pro',
      'claude': 'anthropic claude pro',
      'max': 'max hbo',
      'apple-tv': 'apple tv plus',
      'disney': 'disney plus',
    };
    final all =
        brands
            .where(
              (b) =>
                  b.key != 'personal' &&
                  (filter == 'Todos' || b.category == filter) &&
                  normalize(
                    '${b.name} ${b.category} ${aliases[b.key] ?? ""} ${b.category == "IA" ? "inteligencia artificial" : ""}',
                  ).contains(q),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    bool exists(Brand b) => widget.store.data.services.any(
      (s) => s.brand == b.key && s.status == Status.active,
    );
    Widget customPayment() => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextButton(
        key: const Key('custom-payment'),
        style: TextButton.styleFrom(
          backgroundColor: chip,
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(48),
          shape: const StadiumBorder(),
        ),
        onPressed: () => select(brands.last),
        child: Text(
          q.isEmpty
              ? 'Crear pago personalizado'
              : 'Crear «${search.text.trim()}»',
          textAlign: TextAlign.center,
          style: type(15, weight: w6),
        ),
      ),
    );
    return Column(
      key: const ValueKey('catalog'),
      children: [
        SizedBox(
          height: 45,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              for (final item in const [
                'Todos',
                'Streaming',
                'IA',
                'Música',
                'Nube',
                'Software',
                'Juegos',
                'Educación',
              ])
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: GestureDetector(
                      onTap: () => setState(() => filter = item),
                      child: Pill(
                        item,
                        arrow: false,
                        bg: filter == item ? ink : chip,
                        color: filter == item ? Colors.white : secondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView(
            key: ValueKey((filter, q)),
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            children: [
              if (q.isEmpty && filter == 'Todos') ...[
                LayoutBuilder(
                  builder: (context, box) {
                    final cols = box.maxWidth >= 500 ? 6 : 4;
                    return Wrap(
                      runSpacing: 14,
                      children: [
                        for (final b in brands.take(12))
                          SizedBox(
                            width: box.maxWidth / cols,
                            child: Builder(
                              builder: (tile) => InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => select(b, tile),
                                child: Column(
                                  children: [
                                    ValueListenableBuilder(
                                      valueListenable: lifted,
                                      builder: (_, target, child) => Opacity(
                                        opacity: target == b ? 0 : 1,
                                        child: child,
                                      ),
                                      child: Mark(b.key, size: 48),
                                    ),
                                    const SizedBox(height: 6),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Text(
                                        b.name,
                                        textAlign: TextAlign.center,
                                        style: type(12.2),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (exists(b))
                                      Text(
                                        'Añadido',
                                        style: type(11.5, color: secondary),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                Text('Recibos y bancos', style: type(18, weight: w6)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in brands.where(
                      (b) => b.icon != null && b.key != 'personal',
                    ))
                      ActionChip(
                        label: Text(b.name, style: type(13, weight: w5)),
                        avatar: Mark(b.key, size: 22),
                        side: BorderSide.none,
                        backgroundColor: chip,
                        onPressed: () => select(b),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Todos los servicios', style: type(18, weight: w6)),
                const SizedBox(height: 6),
              ],
              if (q.isEmpty && filter == 'Todos') customPayment(),
              for (final b in all)
                ListTile(
                  key: ValueKey('service-${b.key}'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Mark(b.key),
                  title: Text(b.name, style: type(15, weight: w5)),
                  subtitle: Text(b.category, style: type(12, color: secondary)),
                  trailing: exists(b)
                      ? Text('Añadido', style: type(13, color: secondary))
                      : null,
                  onTap: () => select(b),
                ),
              if (q.isNotEmpty || filter != 'Todos') customPayment(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(15),
          child: TextField(
            controller: search,
            onChanged: (_) => setState(() {
              filter = 'Todos';
            }),
            decoration: InputDecoration(
              hintText: 'Buscar o escribir un nombre',
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () => setState(search.clear),
                      tooltip: 'Limpiar búsqueda',
                      icon: const Glyph('cerrar', size: 16),
                    ),
              prefixIcon: const Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Glyph('buscar', color: secondary),
              ),
              filled: true,
              fillColor: chip,
              border: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget form(Brand b) {
    final valid = validAmount && name.text.trim().isNotEmpty;
    return Column(
      key: const ValueKey('form'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 6),
                if (origin != null)
                  Opacity(
                    opacity: landed ? 1 : 0,
                    child: Mark(b.key, size: 74, angle: -.075, sticker: true),
                  )
                else
                  TweenAnimationBuilder<double>(
                    duration: motion(context, 320),
                    curve: Curves.easeOutBack,
                    tween: Tween(begin: .66, end: 1),
                    builder: (_, v, c) => Transform.scale(scale: v, child: c),
                    child: Mark(b.key, size: 74, angle: -.075, sticker: true),
                  ),
                const SizedBox(height: 7),
                TextField(
                  key: const Key('name'),
                  controller: name,
                  textAlign: TextAlign.center,
                  style: type(19, weight: w6),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'Nombre del pago',
                    isDense: true,
                  ),
                ),
                if (b.key == 'chatgpt')
                  Padding(
                    padding: const EdgeInsets.only(top: 3, bottom: 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final plan in ['Go', 'Plus', 'Pro'])
                          GestureDetector(
                            onTap: () => setState(() {
                              name.text = name.text == 'ChatGPT $plan'
                                  ? 'ChatGPT'
                                  : 'ChatGPT $plan';
                            }),
                            child: Pill(
                              plan,
                              arrow: false,
                              bg: name.text == 'ChatGPT $plan' ? ink : chip,
                              color: name.text == 'ChatGPT $plan'
                                  ? Colors.white
                                  : secondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                TextField(
                  key: const Key('price'),
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                    LengthLimitingTextInputFormatter(12),
                  ],
                  style: type(40, weight: w6),
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.zero,
                    hintText: perReceipt ? 'Por definir' : money(0, currency),
                    hintStyle: type(
                      perReceipt ? 32 : 40,
                      weight: w6,
                      color: Colors.black26,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    errorText:
                        amount.text.isNotEmpty &&
                            parsePrice(amount.text) == null
                        ? 'Usa un importe positivo con hasta dos decimales'
                        : null,
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    ChoicePill(
                      currency,
                      {for (final c in currencies) c: c},
                      (v) => setState(() => currency = v),
                      hint: 'Moneda',
                    ),
                    ChoicePill(
                      period,
                      {for (final p in Period.values) p: p.label},
                      (v) => setState(() => period = v),
                      hint: 'Frecuencia',
                    ),
                  ],
                ),
                if (period != Period.once) ...[
                  const SizedBox(height: 20),
                  Segments(
                    const ['Monto fijo', 'Monto variable'],
                    variable ? 1 : 0,
                    (v) => setState(() => variable = v == 1),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    perReceipt
                        ? 'El monto solo se aplica al primer recibo. Puedes dejarlo en blanco hasta que llegue.'
                        : 'Se repetirá el mismo monto en cada vencimiento.',
                    textAlign: TextAlign.center,
                    style: type(13, color: secondary),
                  ),
                ],
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xfff8f8fa),
                    borderRadius: BorderRadius.circular(21),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(
                          trial ? 'Primer cobro' : 'Próximo pago',
                          style: type(14),
                        ),
                        trailing: Pill(
                          DateFormat.yMMMd('es').format(date),
                          arrow: false,
                          color: ink,
                          bg: pillColor,
                        ),
                        onTap: () async {
                          final d = await pickDate(
                            context,
                            initialDate: date,
                            firstDate: trial
                                ? DateTime(
                                    widget.date.year,
                                    widget.date.month,
                                    widget.date.day + 1,
                                  )
                                : DateTime(1900),
                            lastDate: DateTime(2200, 12, 31),
                          );
                          if (d != null && mounted) setState(() => date = d);
                        },
                      ),
                      if (b.icon == null)
                        const Divider(
                          indent: 16,
                          endIndent: 16,
                          height: 1,
                          color: line,
                        ),
                      if (b.icon == null)
                        ListTile(
                          title: Text('Prueba gratuita', style: type(14)),
                          trailing: CupertinoSwitch(
                            value: trial,
                            activeTrackColor: ink,
                            onChanged: (v) async {
                              if (!v) {
                                setState(() {
                                  trial = false;
                                  date = widget.date;
                                });
                                return;
                              }
                              final next = DateTime(
                                widget.date.year,
                                widget.date.month,
                                widget.date.day + 1,
                              );
                              if (next.year > 2200) return;
                              final d = await pickDate(
                                context,
                                helpText: 'Fin de la prueba gratuita',
                                initialDate: date.isBefore(next) ? next : date,
                                firstDate: next,
                                lastDate: DateTime(2200, 12, 31),
                              );
                              if (d != null && mounted) {
                                setState(() {
                                  date = d;
                                  trial = true;
                                });
                              }
                            },
                          ),
                        ),
                      if (trial)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(18, 0, 18, 14),
                          child: Text(
                            'Los cobros comenzarán cuando termine la prueba.',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        if (error != null) Text(error!, style: type(13, color: danger)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('save'),
              style: FilledButton.styleFrom(
                backgroundColor: ink,
                minimumSize: const Size(0, 50),
              ),
              onPressed: valid && !saving ? submit : null,
              child: Text(
                'Añadir ${name.text.trim()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
