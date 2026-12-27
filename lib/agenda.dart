import 'controls.dart';
import 'package:flutter/material.dart';
import 'design.dart';
import 'domain.dart';
import 'calendar.dart';

enum Ordering { date, price, name }

class Agenda extends StatefulWidget {
  final List<Charge> items;
  final DateTime today;
  final OpenDay open;
  final VoidCallback add;
  const Agenda(this.items, this.today, this.open, this.add, {super.key});
  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> {
  Ordering order = Ordering.date;
  List<Charge> sections(bool paid) {
    final rows = widget.items.where((c) => c.paid == paid).toList();
    rows.sort((a, b) {
      final main = switch (order) {
        Ordering.price => (b.amount ?? 0).compareTo(a.amount ?? 0),
        Ordering.name => a.service.name.toLowerCase().compareTo(
          b.service.name.toLowerCase(),
        ),
        Ordering.date => 0,
      };
      if (main != 0) return main;
      final date = a.date.compareTo(b.date);
      return date == 0 ? a.service.id.compareTo(b.service.id) : date;
    });
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final pending = sections(false), paid = sections(true);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Próximos', style: type(18, weight: w6)),
            ),
            ChoicePill(
              order,
              const {
                Ordering.date: 'Por fecha',
                Ordering.price: 'Por importe',
                Ordering.name: 'Por nombre',
              },
              (v) => setState(() => order = v),
              hint: 'Ordenar',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0, .018, .94, 1],
            ).createShader(r),
            child: ListView(
              padding: const EdgeInsets.only(top: 2, bottom: 30),
              children: [
                if (pending.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 14),
                    child: Center(
                      child: Text(
                        paid.isEmpty
                            ? 'No hay pagos para este mes'
                            : 'Todo pagado este mes',
                        style: type(14, color: secondary),
                      ),
                    ),
                  ),
                for (final charge in pending) row(charge),
                if (paid.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 3),
                    child: Text(
                      'Pagados',
                      style: type(13, color: secondary, weight: w5),
                    ),
                  ),
                  for (final charge in paid) row(charge),
                ],
                if (widget.items.isEmpty)
                  Center(
                    child: Capsule('Añadir pago', widget.add, icon: Icons.add),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget row(Charge first) {
    final overdue = !first.paid && first.date.isBefore(widget.today);
    return Builder(
      builder: (ctx) => InkWell(
        key: ValueKey(first.key),
        borderRadius: BorderRadius.circular(13),
        onTap: () {
          final box = ctx.findRenderObject()! as RenderBox;
          widget.open(first.date, [
            first,
          ], box.localToGlobal(box.size.center(Offset.zero)));
        },
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: 51),
          child: Row(
            children: [
              Mark(first.service.brand, size: 32),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      first.service.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type(14.5, weight: w6),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (first.paid)
                          const Glyph("check", size: 13, color: paidGreen),
                        Flexible(
                          child: Text(
                            shortDate(first.date, widget.today),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type(
                              12,
                              color: overdue ? danger : secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: boxWidth(ctx)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    first.displayAmount,
                    style: type(
                      14.5,
                      weight: w6,
                      color: first.paid || first.amount == null
                          ? secondary
                          : ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double boxWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 370 ? 100 : 137;
}
