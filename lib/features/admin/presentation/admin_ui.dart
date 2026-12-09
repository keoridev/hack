import 'package:app_base/core/theme/aa.dart';
import 'package:flutter/material.dart';

/// Desktop building blocks after the «Альянс Алтын» web design system:
/// white page, #F4F4F4 panels (radius 24), regular-weight headings,
/// caps orange labels with the «+» cross rule, one yellow action per screen.

String dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
String dm(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String hmMin(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
const kWeekday = ['', 'Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const kMonthGen = ['', 'января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
String dayMonth(DateTime d) => '${d.day} ${kMonthGen[d.month]}';

class AdminPage extends StatelessWidget {
  const AdminPage({required this.title, required this.children, this.subtitle, this.actions = const [], super.key});

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(40, 32, 40, 48),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 760 && actions.isNotEmpty;
            final titleBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 40,
                    height: 1.08,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.4,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 18, height: 1.33, color: AA.gray),
                  ),
                ],
              ],
            );

            if (narrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleBlock,
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions,
                  ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: titleBlock),
                if (actions.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  Flexible(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 32),
        ...children,
      ],
    );
  }
}

/// Page with a fixed header and one long virtualized list below
/// (employees, PINs): only visible rows are built, so 1000 rows scroll smoothly.
class AdminListPage extends StatelessWidget {
  const AdminListPage({required this.title, required this.header, required this.table, this.subtitle, this.actions = const [], super.key});

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> header;
  final Widget table;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 32, 40, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 40, height: 1.08, fontWeight: FontWeight.w400, letterSpacing: -0.4)),
                if (subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(subtitle!, style: const TextStyle(fontSize: 18, height: 1.33, color: AA.gray)),
                ],
              ]),
            ),
            for (final a in actions) ...[const SizedBox(width: 12), a],
          ]),
          const SizedBox(height: 28),
          ...header,
          Expanded(child: table),
        ],
      ),
    );
  }
}

/// Table whose rows are built lazily (ListView.builder with a fixed row height).
class VirtualTable extends StatelessWidget {
  const VirtualTable({required this.columns, required this.flex, required this.count, required this.row, this.rowHeight = 64, this.empty, super.key});

  final List<String> columns;
  final List<int> flex;
  final int count;
  final List<Widget> Function(int) row;
  final double rowHeight;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    Widget line(List<Widget> cells) => Row(children: [
          for (var c = 0; c < cells.length; c++)
            Expanded(flex: flex[c], child: Padding(padding: const EdgeInsets.only(right: 12), child: cells[c])),
        ]);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AA.rCard),
        border: Border.all(color: AA.gray200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Container(
          color: AA.gray100,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: line([for (final c in columns) Text(c.toUpperCase(), style: AA.label(AA.gray))]),
        ),
        Expanded(
          child: count == 0
              ? Center(child: Text(empty ?? 'Ничего не найдено', style: const TextStyle(fontSize: 16, color: AA.gray)))
              : ListView.builder(
                  itemCount: count,
                  itemExtent: rowHeight,
                  itemBuilder: (context, i) => RepaintBoundary(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      alignment: Alignment.centerLeft,
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AA.gray200))),
                      child: line(row(i)),
                    ),
                  ),
                ),
        ),
      ]),
    );
  }
}

/// Caps label · line · «+» · line.
class Rule extends StatelessWidget {
  const Rule(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Text(text.toUpperCase(), style: AA.label()),
          const SizedBox(width: 14),
          Expanded(child: Container(height: 1, color: AA.gray200)),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Cross()),
          SizedBox(width: 40, child: Container(height: 1, color: AA.gray200)),
          if (trailing != null) ...[const SizedBox(width: 14), trailing!],
        ],
      ),
    );
  }
}

class Cross extends StatelessWidget {
  const Cross({this.size = 12, this.color = AA.lightGray, super.key});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(width: size, height: 1.5, color: color),
          Container(width: 1.5, height: size, color: color),
        ]),
      );
}

class Panel extends StatelessWidget {
  const Panel({required this.child, this.padding = const EdgeInsets.all(24), this.color = AA.gray100, this.border, super.key});

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AA.rCard),
          border: border == null ? null : Border.all(color: border!, width: 1.2),
        ),
        child: child,
      );
}

class KpiRow extends StatelessWidget {
  const KpiRow({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(child: children[i]),
            ],
          ],
        ),
      );
}

class Kpi extends StatelessWidget {
  const Kpi({required this.label, required this.value, this.note, this.color, this.dark = false, super.key});

  final String label;
  final String value;
  final String? note;
  final Color? color;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AA.black;
    return Panel(
      color: dark ? AA.black : AA.gray100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AA.label(dark ? AA.yellow : AA.orange)),
          const SizedBox(height: 18),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, style: AA.number(48, color: color ?? fg)),
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(note!, style: TextStyle(fontSize: 14, height: 1.4, color: dark ? AA.lightGray : AA.gray)),
          ],
        ],
      ),
    );
  }
}

enum BtnKind { primary, dark, outline, danger, ghost }

class Btn extends StatelessWidget {
  const Btn(this.label, {required this.onPressed, this.icon, this.kind = BtnKind.outline, this.small = false, super.key});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final BtnKind kind;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, side) = switch (kind) {
      BtnKind.primary => (AA.yellow, AA.ink, BorderSide.none),
      BtnKind.dark => (AA.inverted, Colors.white, BorderSide.none),
      BtnKind.outline => (Colors.white, AA.black, const BorderSide(color: AA.inverted, width: 1.2)),
      BtnKind.danger => (Colors.white, AA.avariya, const BorderSide(color: AA.avariya, width: 1.2)),
      BtnKind.ghost => (Colors.transparent, AA.black, BorderSide.none),
    };
    return SizedBox(
      height: small ? 40 : AA.control,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: kind == BtnKind.ghost ? Colors.transparent : AA.disabled,
          disabledForegroundColor: kind == BtnKind.ghost ? AA.lightGray : Colors.white,
          overlayColor: kind == BtnKind.primary ? AA.yellowPressed : null,
          side: onPressed == null ? BorderSide.none : side,
          padding: EdgeInsets.symmetric(horizontal: small ? 16 : 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AA.rButton)),
          textStyle: TextStyle(fontFamily: AA.font, fontSize: small ? 14 : 16, fontWeight: FontWeight.w400),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: small ? 18 : 20), const SizedBox(width: 8)],
          Text(label),
        ]),
      ),
    );
  }
}

/// Status tag: only norma / avariya / neutral, as the brand allows.
class Tag extends StatelessWidget {
  const Tag(this.text, {this.color = AA.gray, this.filled = false, super.key});

  final String text;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? color : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: filled ? color : color.withValues(alpha: 0.55)),
        ),
        child: Text(text,
            style: TextStyle(fontSize: 13, height: 1.1, fontWeight: FontWeight.w500, color: filled ? Colors.white : color)),
      );
}

/// Plain table: header in caps grey, rows separated by thin lines.
class SimpleTable extends StatelessWidget {
  const SimpleTable({required this.columns, required this.rows, this.flex, this.onTap, super.key});

  final List<String> columns;
  final List<List<Widget>> rows;
  final List<int>? flex;
  final void Function(int)? onTap;

  @override
  Widget build(BuildContext context) {
    Widget line(List<Widget> cells, {bool head = false, int? i}) {
      final row = Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: head ? 14 : 14),
        child: Row(
          children: [
            for (var c = 0; c < cells.length; c++)
              Expanded(flex: flex?[c] ?? 1, child: Padding(padding: const EdgeInsets.only(right: 12), child: cells[c])),
          ],
        ),
      );
      return Container(
        decoration: BoxDecoration(border: head ? null : const Border(top: BorderSide(color: AA.gray200))),
        child: i != null && onTap != null ? InkWell(onTap: () => onTap!(i), child: row) : row,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AA.rCard),
        border: Border.all(color: AA.gray200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: AA.gray100,
            child: line([for (final c in columns) Text(c.toUpperCase(), style: AA.label(AA.gray))], head: true),
          ),
          for (var i = 0; i < rows.length; i++) line(rows[i], i: i),
        ],
      ),
    );
  }
}

class Cell extends StatelessWidget {
  const Cell(this.text, {this.sub, this.strong = false, this.number = false, this.color, super.key});

  final String text;
  final String? sub;
  final bool strong;
  final bool number;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              height: 1.35,
              fontWeight: strong ? FontWeight.w500 : FontWeight.w400,
              color: color ?? AA.black,
              fontFeatures: number ? AA.tnum : null,
            ),
          ),
          if (sub != null)
            Text(
              sub!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.35, color: AA.gray),
            ),
        ],
      );
}

/// Segmented control: dark active tab (#222) like the web site.
class Segments<T> extends StatelessWidget {
  const Segments({required this.values, required this.value, required this.label, required this.onChanged, super.key});

  final List<T> values;
  final T value;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AA.gray100, borderRadius: BorderRadius.circular(14)),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final v in values)
              GestureDetector(
                onTap: () => onChanged(v),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: v == value ? const Color(0xFF222222) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      label(v),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: v == value ? Colors.white : AA.black,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// White notice with a coloured border; only the key word is coloured.
class Callout extends StatelessWidget {
  const Callout({required this.title, required this.text, this.color = AA.orange, this.icon = Icons.info_outline, this.action, super.key});

  final String title;
  final String text;
  final Color color;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AA.rInput),
          border: Border.all(color: color, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: color)),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(fontSize: 15, height: 1.45, color: AA.darkGray)),
              ]),
            ),
            if (action != null) ...[const SizedBox(width: 16), action!],
          ],
        ),
      );
}

Future<String?> askReason(BuildContext context, {required String title, required String hint, String ok = 'Подтвердить'}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AA.rCard)),
      title: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w400)),
      content: SizedBox(
        width: 440,
        child: TextField(controller: c, autofocus: true, decoration: InputDecoration(hintText: hint)),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      actions: [
        Btn('Отмена', kind: BtnKind.ghost, onPressed: () => Navigator.pop(ctx)),
        Btn(ok, kind: BtnKind.dark, onPressed: () => Navigator.pop(ctx, c.text.trim())),
      ],
    ),
  );
}
