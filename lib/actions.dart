import 'controls.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'design.dart';
import 'domain.dart';
import 'store.dart';

enum Change { pay, price, rate, pause, cancel, delete }

Future<void> updateCharge(
  BuildContext context,
  PaymentStore store,
  Charge c, [
  Change? action,
]) async {
  final s = c.service;
  action ??= await panel<Change>(
    context,
    (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetTitle('Detalle del pago'),
        Center(child: Mark(s.brand, size: 62, sticker: true, angle: -.08)),
        const SizedBox(height: 10),
        Text(
          s.name,
          textAlign: TextAlign.center,
          style: type(20, weight: w6),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            c.displayAmount,
            textAlign: TextAlign.center,
            style: type(39, weight: w6),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${DateFormat.yMMMMd("es").format(c.date)} · ${s.period.label}',
          textAlign: TextAlign.center,
          style: type(14, color: secondary),
        ),
        const SizedBox(height: 23),
        Capsule(
          c.amount == null
              ? 'Ingresar monto'
              : c.paid
              ? 'Marcar pendiente'
              : 'Marcar como pagado',
          () =>
              Navigator.pop(ctx, c.amount == null ? Change.price : Change.pay),
          dark: true,
        ),
        const SizedBox(height: 20),
        CardRows([
          if (c.amount != null)
            OptionRow(
              'Editar importe de este pago',
              leading: const Glyph('editar'),
              trailing: const Glyph('siguiente', size: 16, color: secondary),
              onTap: () => Navigator.pop(ctx, Change.price),
            ),
          if (s.period != Period.once && s.status == Status.active)
            OptionRow(
              'Tipo de monto',
              leading: const Glyph('lista'),
              trailing: Pill(
                c.variable ? 'Variable' : 'Fijo',
                bg: pillColor,
                color: ink,
              ),
              onTap: () => Navigator.pop(ctx, Change.rate),
            ),
          if (s.status == Status.active) ...[
            OptionRow(
              'Pausar servicio',
              leading: const Glyph('pausa'),
              onTap: () => Navigator.pop(ctx, Change.pause),
            ),
            OptionRow(
              'Marcar como cancelado',
              leading: const Glyph('cerrar'),
              caption: 'Se conservan los pagos anteriores',
              onTap: () => Navigator.pop(ctx, Change.cancel),
            ),
          ],
        ]),
        const SizedBox(height: 14),
        CardRows([
          OptionRow(
            'Eliminar servicio e historial',
            leading: const Glyph('eliminar', color: danger),
            color: danger,
            onTap: () => Navigator.pop(ctx, Change.delete),
          ),
        ]),
      ],
    ),
  );
  if (action == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  String? notice;
  VoidCallback? undo;
  try {
    switch (action) {
      case Change.pay:
        await store.record(c, paid: !c.paid);
        notice = c.paid ? 'Pago pendiente' : 'Pago registrado';
        undo = () => store.record(c, paid: c.paid);
      case Change.price:
        final amount = await panel<int>(context, (_) => _Price(c.amount));
        if (amount == null) return;
        await store.record(c, amount: amount);
        notice = 'Monto guardado para este recibo';
      case Change.rate:
        final rule = await panel<({int? amount})>(
          context,
          (_) => _Price(c.amount, rate: c),
        );
        if (rule == null) return;
        await store.changeRate(c, rule.amount);
        notice = rule.amount == null
            ? 'Monto variable activado'
            : 'Monto fijo actualizado';
      case Change.pause:
      case Change.cancel:
        await store.status(
          s,
          action == Change.pause ? Status.paused : Status.canceled,
        );
        notice = action == Change.pause
            ? 'Servicio en pausa'
            : 'Servicio cancelado en la app';
        undo = () => store.status(s, s.status);
      case Change.delete:
        final sure = await panel<bool>(
          context,
          (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('Eliminar servicio'),
              Center(child: Mark(s.brand, size: 48, sticker: true)),
              const SizedBox(height: 14),
              Text(
                '¿Eliminar ${s.name}?',
                style: type(21, weight: w6),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Se borrarán sus vencimientos y su historial de pagos. Esta acción es permanente.',
                style: type(14, color: secondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: danger,
                  minimumSize: const Size(0, 50),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar'),
              ),
              const SizedBox(height: 10),
              Capsule('Volver', () => Navigator.pop(ctx, false)),
            ],
          ),
        );
        if (sure == true) await store.delete(s);
    }
  } catch (_) {
    notice = 'No se pudo guardar el cambio.';
  }
  if (notice != null && context.mounted) {
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(notice),
        action: undo == null
            ? null
            : SnackBarAction(
                label: 'Deshacer',
                textColor: Colors.white,
                onPressed: undo,
              ),
      ),
    );
  }
}

class _Price extends StatefulWidget {
  final int? cents;
  final Charge? rate;
  const _Price(this.cents, {this.rate});
  @override
  State<_Price> createState() => _PriceState();
}

class _PriceState extends State<_Price> {
  late String text = widget.cents == null
      ? ''
      : (widget.cents! / 100).toStringAsFixed(2);
  late bool variable = widget.rate?.variable ?? false;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetTitle(
        widget.rate != null
            ? 'Tipo de monto'
            : widget.cents == null
            ? 'Ingresar monto'
            : 'Editar importe',
      ),
      if (widget.rate != null) ...[
        Segments(
          const ['Monto fijo', 'Monto variable'],
          variable ? 1 : 0,
          (i) => setState(() => variable = i == 1),
        ),
        const SizedBox(height: 16),
      ],
      if (!variable)
        TextFormField(
          initialValue: text,
          autofocus: widget.rate == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (s) => setState(() => text = s),
          textAlign: TextAlign.center,
          style: type(38, weight: w6),
          decoration: const InputDecoration(
            border: InputBorder.none,
            hintText: '0.00',
          ),
        ),
      Text(
        widget.rate == null
            ? 'Solo cambia este recibo.'
            : 'Desde el ${DateFormat.yMMMMd("es").format(widget.rate!.date)}, ${variable ? "ingresarás el monto de cada recibo" : "se repetirá este monto"}. Se conservan los importes ya registrados.',
        textAlign: TextAlign.center,
        style: type(14, color: secondary),
      ),
      const SizedBox(height: 22),
      FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 50),
          backgroundColor: ink,
        ),
        onPressed: !variable && parsePrice(text) == null
            ? null
            : () {
                if (widget.rate == null) {
                  Navigator.pop(context, parsePrice(text));
                } else {
                  Navigator.pop(context, (
                    amount: variable ? null : parsePrice(text),
                  ));
                }
              },
        child: const Text('Guardar'),
      ),
    ],
  );
}

class Targets extends StatelessWidget {
  final Charge item;
  final ValueNotifier<Change?> zone;
  final ValueChanged<Change> commit;
  const Targets(this.item, this.zone, this.commit, {super.key});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Container(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 30),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white10, Colors.white, Colors.white],
          stops: [0, .24, 1],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder(
            valueListenable: zone,
            builder: (_, change, _) => Column(
              children: [
                Text(
                  switch (change) {
                    Change.cancel => 'Cancelar ${item.service.name} en la app',
                    Change.delete => 'Eliminar ${item.service.name}',
                    Change.pause => 'Pausar ${item.service.name}',
                    _ => 'Suelta el icono sobre una acción',
                  },
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type(15, weight: w6),
                ),
                Text(switch (change) {
                  Change.cancel ||
                  Change.pause => 'Se conservan los pagos anteriores',
                  Change.delete => 'Se pedirá confirmación',
                  _ => ' ',
                }, style: type(13, color: secondary)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final (i, entry) in const [
                (Change.pause, Icons.pause_rounded, 'Pausar'),
                (Change.cancel, Icons.close_rounded, 'Cancelar'),
                (Change.delete, Icons.delete_outline, 'Eliminar'),
              ].indexed)
                DragTarget<Charge>(
                  onWillAcceptWithDetails: (_) {
                    zone.value = entry.$1;
                    return true;
                  },
                  onLeave: (_) {
                    if (zone.value == entry.$1) zone.value = null;
                  },
                  onAcceptWithDetails: (_) => commit(entry.$1),
                  builder: (ctx, candidates, _) {
                    final active = candidates.isNotEmpty;
                    final color = active
                        ? Colors.white
                        : i == 2
                        ? danger
                        : ink;
                    return Transform.rotate(
                      angle: active ? 0 : (i - 1) * .30,
                      child: AnimatedContainer(
                        duration: motion(ctx, 160),
                        width: MediaQuery.sizeOf(ctx).width < 310 ? 67 : 80,
                        height: 90,
                        margin: EdgeInsets.fromLTRB(
                          6,
                          active ? 0 : 12,
                          6,
                          active ? 12 : 0,
                        ),
                        decoration: BoxDecoration(
                          color: active ? ink : Colors.white,
                          border: Border.all(color: line),
                          boxShadow: const [panelShadow],
                          borderRadius: BorderRadius.circular(19),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            active
                                ? Mark(item.service.brand, sticker: true)
                                : Icon(entry.$2, color: color),
                            const SizedBox(height: 10),
                            Text(
                              entry.$3,
                              style: type(12, color: color, weight: w6),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
