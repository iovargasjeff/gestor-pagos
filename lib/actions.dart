import 'controls.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'date_sheet.dart';
import 'design.dart';
import 'domain.dart';
import 'store.dart';

enum Change { pay, date, price, rate, pause, cancel, delete }

Future<void> updateCharge(
  BuildContext context,
  PaymentStore store,
  Charge c, {
  Change? action,
  DateTime? destination,
  required ValueChanged<DateTime> onMoved,
}) async {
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
          OptionRow(
            'Editar fecha',
            leading: const Glyph('calendario'),
            caption: c.canChangeMonthlyDay
                ? 'Este mes y los siguientes'
                : c.planned != c.date
                ? 'Fecha habitual · ${DateFormat.yMMMd("es").format(c.planned)}'
                : s.period == Period.once
                ? null
                : 'Solo cambia este vencimiento',
            trailing: const Glyph('siguiente', size: 16, color: secondary),
            onTap: () => Navigator.pop(ctx, Change.date),
          ),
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
      case Change.date:
        final selection = destination == null
            ? await pickPaymentDate(context, c)
            : (
                date: destination,
                monthly: c.canChangeMonthlyDayOn(destination),
              );
        if (selection == null || !context.mounted) return;
        final (:date, :monthly) = selection;
        if (monthly) {
          final edit = await store.rescheduleMonthly(c, date);
          if (edit == null) return;
          notice =
              '${s.name} · Día ${date.day} a partir de ${DateFormat.yMMMM("es").format(date)}';
          undo = () => _undoDate(
            context,
            c.date,
            onMoved,
            () => store.undoMonthlyDate(edit),
          );
        } else {
          if (date == c.date) return;
          await store.reschedule(c, date);
          notice = '${s.name} · ${DateFormat.yMMMd("es").format(date)}';
          undo = () => _undoDate(context, c.date, onMoved, () async {
            if (store.data.dateOf(c) != date ||
                !store.data.services.any((service) => service.id == s.id)) {
              return false;
            }
            await store.reschedule(c, c.date);
            return true;
          });
        }
        if (!context.mounted) return;
        onMoved(date);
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

Future<void> _undoDate(
  BuildContext context,
  DateTime previous,
  ValueChanged<DateTime> onMoved,
  Future<bool> Function() undo,
) async {
  try {
    if (await undo() && context.mounted) onMoved(previous);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo deshacer el cambio.')),
      );
    }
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
            : 'Desde el ${DateFormat.yMMMMd("es").format(widget.rate!.scheduled)}, ${variable ? "ingresarás el monto de cada recibo" : "se repetirá este monto"}. Se conservan los importes ya registrados.',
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
  final ValueNotifier<DateTime?> hoverDay;
  const Targets(this.item, this.zone, this.hoverDay, this.commit, {super.key});
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 730;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: EdgeInsets.fromLTRB(8, compact ? 6 : 24, 8, compact ? 10 : 28),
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
            ListenableBuilder(
              listenable: Listenable.merge([zone, hoverDay]),
              builder: (_, _) {
                final day = hoverDay.value;
                final title = switch (zone.value) {
                  Change.date => 'Editar fecha de ${item.service.name}',
                  Change.cancel => 'Cancelar ${item.service.name} en la app',
                  Change.delete => 'Eliminar ${item.service.name}',
                  Change.pause => 'Pausar ${item.service.name}',
                  _ when day != null =>
                    'Mover al ${DateFormat.yMMMMd("es").format(day)}',
                  _ => 'Suelta el icono en un día o una acción',
                };
                final hint = switch (zone.value) {
                  Change.cancel ||
                  Change.pause => 'Se conservan los pagos anteriores',
                  Change.delete => 'Se pedirá confirmación',
                  Change.date => 'Elige otro día, mes o año',
                  _ when day != null && item.canChangeMonthlyDayOn(day) =>
                    'Este mes y los siguientes',
                  _ when day != null && item.service.period != Period.once =>
                    'Solo cambia este vencimiento',
                  _ => ' ',
                };
                return Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type(15, weight: w6),
                    ),
                    if (!compact)
                      Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type(13, color: secondary),
                      ),
                  ],
                );
              },
            ),
            SizedBox(height: compact ? 9 : 20),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, entry) in const [
                    (Change.date, 'calendario', 'Fecha'),
                    (Change.pause, 'pausa', 'Pausar'),
                    (Change.cancel, 'cerrar', 'Cancelar'),
                    (Change.delete, 'eliminar', 'Eliminar'),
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
                            : entry.$1 == Change.delete
                            ? danger
                            : ink;
                        return Transform.rotate(
                          angle: active ? 0 : (i - 1.5) * .18,
                          child: AnimatedContainer(
                            duration: motion(ctx, 160),
                            width: 79,
                            height: compact ? 76 : 90,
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
                                SizedBox.square(
                                  dimension: 32,
                                  child: Center(
                                    child: active
                                        ? Mark(
                                            item.service.brand,
                                            sticker: true,
                                            size: 32,
                                          )
                                        : Glyph(
                                            entry.$2,
                                            color: color,
                                            size: 24,
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    entry.$3,
                                    style: type(12, color: color, weight: w6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
