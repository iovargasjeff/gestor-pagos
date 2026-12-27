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
  List<List<Charge>> sections(bool paid) {
    final groups = widget.items
        .where((c) => c.paid == paid)
        .grouped
        .values
        .toList();
    if (order == Ordering.price) {
      groups.sort((a, b) => b.total.compareTo(a.total));
    }
    if (order == Ordering.name) {
      groups.sort(
        (a, b) => a.first.service.name.compareTo(b.first.service.name),
      );
    }
    return groups;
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
            PopupMenuButton<Ordering>(
              tooltip: 'Ordenar',
              offset: const Offset(0, 32),
              initialValue: order,
              onSelected: (o) => setState(() => order = o),
              itemBuilder: (context) => [
                for (final o in Ordering.values)
                  PopupMenuItem(
                    value: o,
                    child: Text(
                      const ['Por fecha', 'Por importe', 'Por nombre'][o.index],
                    ),
                  ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: chip,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Text(
                      const [
                        'Por fecha',
                        'Por importe',
                        'Por nombre',
                      ][order.index],
                      style: type(12, weight: w6, color: secondary),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: secondary,
                    ),
                  ],
                ),
              ),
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
                for (final group in pending) row(group),
                if (paid.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 3),
                    child: Text(
                      'Pagados',
                      style: type(13, color: secondary, weight: w5),
                    ),
                  ),
                  for (final group in paid) row(group),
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

  Widget row(List<Charge> group) {
    final first = group.first, large = group.length > 1;
    final overdue = !first.paid && first.date.isBefore(widget.today);
    return Builder(
      builder: (ctx) => InkWell(
        onTap: () {
          final box = ctx.findRenderObject()! as RenderBox;
          widget.open(
            first.date,
            group,
            box.localToGlobal(box.size.center(Offset.zero)),
          );
        },
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: large ? 60 : 46),
          child: Row(
            children: [
              if (large)
                SizedBox.square(
                  dimension: 40,
                  child: Stack(
                    children: [
                      for (int i = group.length.clamp(1, 3) - 1; i >= 0; i--)
                        Positioned(
                          left: i * 4.0,
                          bottom: i * 4.0,
                          child: Mark(
                            group[i].service.brand,
                            size: 31,
                            sticker: true,
                          ),
                        ),
                    ],
                  ),
                )
              else
                Mark(first.service.brand),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      large ? '${group.length} pagos' : first.service.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type(14.5, weight: w6),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (first.paid)
                          const Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: paidGreen,
                          ),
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
                    money(group.total, first.service.currency),
                    style: type(
                      14.5,
                      weight: w6,
                      color: first.paid ? secondary : ink,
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
