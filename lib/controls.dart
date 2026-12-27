import 'package:flutter/material.dart';
import 'design.dart';

const paperGray = Color(0xfff7f7f9);
const pillColor = Color(0xffededf0);

Future<T?> panel<T>(BuildContext context, WidgetBuilder builder) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 540),
    backgroundColor: Colors.white,
    barrierColor: const Color(0x3b000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 35,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xffdedee1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              builder(ctx),
            ],
          ),
        ),
      ),
    ),
  );
}

class SheetTitle extends StatelessWidget {
  final String title;
  const SheetTitle(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 42,
          child: Center(
            child: IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.pop(context),
              style: IconButton.styleFrom(
                backgroundColor: paperGray,
                minimumSize: const Size.square(34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Glyph('cerrar', size: 17),
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: type(18, weight: w6),
          ),
        ),
        const SizedBox(width: 42),
      ],
    ),
  );
}

class CardRows extends StatelessWidget {
  final List<Widget> children;
  const CardRows(this.children, {super.key});
  @override
  Widget build(BuildContext context) => Material(
    color: paperGray,
    borderRadius: BorderRadius.circular(21),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0)
            const Divider(height: 1, color: line, indent: 16, endIndent: 16),
          c,
        ],
      ],
    ),
  );
}

class OptionRow extends StatelessWidget {
  final String label;
  final String? caption;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  final Color color;
  const OptionRow(
    this.label, {
    super.key,
    this.leading,
    this.caption,
    this.trailing,
    this.onTap,
    this.color = ink,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 13)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: type(15, weight: w5, color: color),
                  ),
                  if (caption != null) ...[
                    const SizedBox(height: 3),
                    Text(caption!, style: type(12.5, color: secondary)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    ),
  );
}

class Pill extends StatelessWidget {
  final String label;
  final bool arrow;
  final Color bg, color;
  const Pill(
    this.label, {
    super.key,
    this.arrow = true,
    this.bg = chip,
    this.color = secondary,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: type(12.5, weight: w6, color: color),
        ),
        if (arrow) ...[
          const SizedBox(width: 4),
          Glyph('desplegar', size: 13, color: color),
        ],
      ],
    ),
  );
}

class ChoicePill<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;
  final String hint;
  const ChoicePill(
    this.value,
    this.options,
    this.onSelected, {
    super.key,
    required this.hint,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: Theme(
      data: Theme.of(context).copyWith(
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
      ),
      child: PopupMenuButton<T>(
        borderRadius: BorderRadius.circular(32),
        clipBehavior: Clip.antiAlias,
        tooltip: hint,
        onSelected: onSelected,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(21),
          side: const BorderSide(color: line, width: .7),
        ),
        offset: const Offset(0, 7),
        position: PopupMenuPosition.under,
        elevation: 0,
        shadowColor: Colors.transparent,
        constraints: const BoxConstraints(minWidth: 172, maxWidth: 236),
        menuPadding: const EdgeInsets.symmetric(vertical: 5, horizontal: 5),
        itemBuilder: (context) => [
          for (final entry in options.entries)
            PopupMenuItem<T>(
              value: entry.key,
              padding: EdgeInsets.zero,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: entry.key == value ? chip : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.value,
                        style: type(14, weight: entry.key == value ? w6 : w5),
                      ),
                    ),
                    if (value == entry.key) const Glyph('check', size: 16),
                  ],
                ),
              ),
            ),
        ],
        child: Pill(options[value]!),
      ),
    ),
  );
}

class Segments extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> select;
  const Segments(this.labels, this.index, this.select, {super.key});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: chip,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(2 * index / (labels.length - 1) - 1, 0),
              duration: motion(context, 260),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 1 / labels.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (i, label) in labels.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: index == i,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => select(i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
                        ),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: type(
                              13.5,
                              weight: i == index ? w6 : w5,
                              color: i == index ? ink : secondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
