import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'design.dart';
import 'domain.dart';
import 'store.dart';

enum Change { pay, price, pause, cancel, delete }

Future<void> updateCharge(
  BuildContext context,
  PaymentStore store,
  Charge c, [
  Change? action,
]) async {
  final s = c.service;
  action ??= await showModalBottomSheet<Change>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Mark(s.brand, size: 58, sticker: true, angle: -.08),
            const SizedBox(height: 12),
            Text(s.name, style: type(21, weight: w6)),
            Text(money(c.amount, s.currency), style: type(32, weight: w6)),
            Text(
              '${DateFormat.yMMMMd("es").format(c.date)} · ${s.period.label}',
              style: type(14, color: secondary),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: Capsule(
                c.paid ? 'Marcar pendiente' : 'Marcar como pagado',
                () => Navigator.pop(ctx, Change.pay),
                dark: true,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Editar importe de este pago'),
              onTap: () => Navigator.pop(ctx, Change.price),
            ),
            if (s.status == Status.active) ...[
              ListTile(
                leading: const Icon(Icons.pause_rounded),
                title: const Text('Pausar servicio'),
                onTap: () => Navigator.pop(ctx, Change.pause),
              ),
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Marcar como cancelado'),
                subtitle: const Text('Se conservan los pagos registrados'),
                onTap: () => Navigator.pop(ctx, Change.cancel),
              ),
            ],
            ListTile(
              textColor: danger,
              iconColor: danger,
              leading: const Icon(Icons.delete_outline),
              title: const Text('Eliminar servicio e historial'),
              onTap: () => Navigator.pop(ctx, Change.delete),
            ),
          ],
        ),
      ),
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
        final amount = await showDialog<int>(
          context: context,
          builder: (_) => _Price(c.amount),
        );
        if (amount == null) return;
        await store.record(c, amount: amount);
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
        final sure = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('¿Eliminar ${s.name}?'),
            content: const Text(
              'Se eliminarán todos sus vencimientos y pagos guardados.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Volver'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar', style: TextStyle(color: danger)),
              ),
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
  final int cents;
  const _Price(this.cents);
  @override
  State<_Price> createState() => _PriceState();
}

class _PriceState extends State<_Price> {
  late String text = (widget.cents / 100).toStringAsFixed(2);
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Importe del vencimiento'),
    content: TextFormField(
      initialValue: text,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (s) => setState(() => text = s),
      decoration: const InputDecoration(helperText: 'Solo cambia este recibo'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed: parsePrice(text) == null
            ? null
            : () => Navigator.pop(context, parsePrice(text)),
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
