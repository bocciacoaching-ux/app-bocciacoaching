import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:flutter/rendering.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

/// Piezas comunes de las pantallas de Estadísticas (Resumen y Fuerza › Análisis):
/// rejilla responsiva (6 columnas en escritorio, 2 en tablet, 1 en móvil), tarjetas,
/// indicadores, leyendas y tablas.

/// Indicador: etiqueta, valor y nota (verde si [tone] > 0, rojo si < 0).
class StatsKpi {
  final String label;
  final String value;
  final String? note;
  final int tone;
  final IconData? icon;
  const StatsKpi(this.label, this.value, {this.note, this.tone = 0, this.icon});
}

class StatsCell {
  /// Columnas que ocupa en escritorio (de 6).
  final int span;
  final Widget child;
  const StatsCell(this.span, this.child);
  const StatsCell.wide(this.child) : span = 6;
}

class StatsGrid extends StatelessWidget {
  final List<StatsCell> cells;

  /// Las tarjetas de una misma fila toman la altura de la más alta, para que
  /// los bordes queden alineados (en tablet y escritorio).
  final bool equalHeight;
  const StatsGrid(this.cells, {this.equalHeight = false, super.key});

  @override
  Widget build(BuildContext context) {
    const gap = 12.0;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final cols = w >= 1000 ? 6 : (w >= 680 ? 2 : 1);
      double width(int span) {
        final s = cols == 6 ? span : (cols == 2 ? (span >= 5 ? 2 : 1) : 1);
        final unit = (w - gap * (cols - 1)) / cols;
        return unit * s + gap * (s - 1);
      }

      if (equalHeight && cols > 1) {
        // Agrupa las celdas en filas según lo que ocupa cada una.
        final rows = <List<StatsCell>>[];
        var used = 0;
        for (final cell in cells) {
          final s = cols == 6 ? cell.span : (cell.span >= 5 ? 2 : 1);
          if (rows.isEmpty || used + s > cols) {
            rows.add([]);
            used = 0;
          }
          rows.last.add(cell);
          used += s;
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: gap),
            StatsEqualHeightRow(
              widths: [for (final cell in row) width(cell.span)],
              gap: gap,
              children: [for (final cell in row) cell.child],
            ),
          ],
        ]);
      }

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final cell in cells) SizedBox(width: width(cell.span), child: cell.child)],
      );
    });
  }
}

/// Fila de anchos fijos en la que todos los hijos toman la altura del más alto.
/// No usa IntrinsicHeight, así que funciona con gráficos que usan LayoutBuilder.
class StatsEqualHeightRow extends MultiChildRenderObjectWidget {
  final List<double> widths;
  final double gap;
  const StatsEqualHeightRow({required this.widths, this.gap = 12, required super.children, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEqualHeightRow(widths, gap);

  @override
  void updateRenderObject(BuildContext context, _RenderEqualHeightRow renderObject) {
    renderObject
      ..widths = widths
      ..gap = gap;
  }
}

class _EqualHeightParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualHeightParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualHeightParentData> {
  _RenderEqualHeightRow(this._widths, this._gap);

  List<double> _widths;
  set widths(List<double> v) {
    _widths = v;
    markNeedsLayout();
  }

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualHeightParentData) child.parentData = _EqualHeightParentData();
  }

  @override
  void performLayout() {
    // 1.ª pasada: cada hijo con su altura natural; 2.ª: todos a la más alta.
    var h = 0.0;
    var child = firstChild;
    var i = 0;
    while (child != null) {
      final w = i < _widths.length ? _widths[i] : 0.0;
      child.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
      h = math.max(h, child.size.height);
      child = childAfter(child);
      i++;
    }
    var x = 0.0;
    child = firstChild;
    i = 0;
    while (child != null) {
      final w = i < _widths.length ? _widths[i] : 0.0;
      child.layout(BoxConstraints.tightFor(width: w, height: h), parentUsesSize: true);
      (child.parentData! as _EqualHeightParentData).offset = Offset(x, 0);
      x += w + _gap;
      child = childAfter(child);
      i++;
    }
    size = constraints.constrain(Size(constraints.maxWidth.isFinite ? constraints.maxWidth : x - _gap, h));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class StatsKpiGrid extends StatelessWidget {
  final List<StatsKpi> kpis;

  /// Columnas según el ancho disponible; si no se indica, 6 / 3 / 2.
  final int Function(double width)? columns;
  const StatsKpiGrid(this.kpis, {this.columns, super.key});

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    return LayoutBuilder(builder: (context, c) {
      final cols = columns?.call(c.maxWidth) ?? (c.maxWidth >= 1000 ? 6 : (c.maxWidth >= 600 ? 3 : 2));
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      final tiles = [
          for (final k in kpis)
            Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    const SizedBox(height: AppSpace.s4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(k.value,
                          style: TextStyle(
                              fontSize: AppType.title, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(k.note ?? ' ',
                        maxLines: 2,
                        style: TextStyle(
                            fontSize: AppType.label,
                            color: k.tone > 0
                                ? AppColors.success
                                : k.tone < 0
                                    ? AppColors.error
                                    : AppColors.textSecondary)),
                  ],
                ),
              ),
      ];
      // Filas de igual altura: los recuadros quedan parejos aunque la nota
      // ocupe una o dos líneas.
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < tiles.length; i += cols) ...[
          if (i > 0) const SizedBox(height: gap),
          StatsEqualHeightRow(
            widths: [for (var j = i; j < tiles.length && j < i + cols; j++) w],
            gap: gap,
            children: tiles.sublist(i, math.min(i + cols, tiles.length)),
          ),
        ],
      ]);
    });
  }
}

class StatsCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  /// Acción a la derecha del título (p. ej. «Ver calendario»).
  final Widget? action;
  const StatsCard({required this.title, this.subtitle, required this.child, this.action, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
            ),
            if (action != null) action!,
          ]),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpace.s2),
            Text(subtitle!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: AppSpace.s12),
          child,
        ],
      ),
    );
  }
}

class StatsMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const StatsMessage({required this.icon, required this.text, this.action, super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s40),
        child: Column(
          children: [
            Icon(icon, size: 40, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s8),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            if (action != null) action!,
          ],
        ),
      );
}

class StatsLegend extends StatelessWidget {
  final List<(String, Color)> items;
  const StatsLegend(this.items, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s8),
        child: Wrap(
          spacing: AppSpace.s12,
          runSpacing: AppSpace.s4,
          children: [
            for (final (name, color) in items)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: AppSpace.s4),
                Text(name, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
          ],
        ),
      );
}

class StatsTable extends StatelessWidget {
  final List<String> headers;
  final List<List<Widget>> rows;
  final List<VoidCallback?>? onTap;
  final List<List<Color?>>? backgrounds;

  const StatsTable({required this.headers, required this.rows, this.onTap, this.backgrounds, super.key});

  @override
  Widget build(BuildContext context) {
    Widget cell(Widget child, {bool first = false, Color? bg}) => Container(
          color: bg,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s8),
          alignment: first ? Alignment.centerLeft : Alignment.center,
          child: child,
        );

    return Table(
      columnWidths: const {0: FlexColumnWidth(1.6)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(horizontalInside: BorderSide(color: AppColors.border)),
      children: [
        TableRow(children: [
          for (final (i, h) in headers.indexed)
            cell(
                Text(h,
                    style: TextStyle(
                        fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                first: i == 0),
        ]),
        for (final (r, row) in rows.indexed)
          TableRow(children: [
            for (final (i, v) in row.indexed)
              TableRowInkWell(
                onTap: onTap?[r],
                child: cell(v, first: i == 0, bg: backgrounds?[r][i]),
              ),
          ]),
      ],
    );
  }
}


/// Botón de filtro "Rango de fechas": abre el selector de rango y muestra el rango
/// elegido (por ejemplo "01/08/26 – 30/11/26"). Queda marcado cuando hay rango.
class DateRangeChip extends StatelessWidget {
  final DateTime? from;
  final DateTime? to;

  /// Primer día que se puede elegir (por ejemplo, la evaluación más antigua).
  final DateTime? firstDate;
  final ValueChanged<DateTimeRange> onChanged;

  const DateRangeChip({super.key, this.from, this.to, this.firstDate, required this.onChanged});

  static String _d(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${(d.year % 100).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final selected = from != null && to != null;
    return ChoiceChip(
      avatar: Icon(Symbols.date_range_rounded, size: 18, color: selected ? AppColors.white : AppColors.primary),
      label: Text(selected ? '${_d(from!)} – ${_d(to!)}' : 'sl.rango'.tr),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) async {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final first = firstDate == null || firstDate!.isAfter(today.subtract(const Duration(days: 365)))
            ? DateTime(today.year - 2, today.month, today.day)
            : DateTime(firstDate!.year, firstDate!.month, firstDate!.day);
        final initial = selected
            ? DateTimeRange(start: from!, end: to!.isAfter(today) ? today : to!)
            : DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today);
        final picked = await showDateRangePicker(
          context: context,
          firstDate: first.isAfter(initial.start) ? initial.start : first,
          lastDate: today,
          initialDateRange: initial,
          helpText: 'sl.rango'.tr,
          saveText: 'sl.aplicar'.tr,
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}
