import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/reports/athlete_home.dart';
import '../../../core/theme/app_colors.dart';
import '../../shared/widgets/stats_layout.dart';
import '../../../core/theme/app_dimens.dart';

/// "Mi bienestar" del inicio del atleta: puntaje de hoy, resumen del período
/// (14, 30 o 90 días), evolución diaria sobre franjas de estado, dimensiones del
/// cuestionario de McLean y un consejo con la dimensión más baja.
class WellnessPanel extends StatefulWidget {
  final List<HomeWellness> entries;
  final DateTime today;
  /// Claves opcionales para que el recorrido de la pantalla señale el rango,
  /// el resumen y las dimensiones.
  final Key? rangeKey;
  final Key? summaryKey;
  final Key? dimensionsKey;
  const WellnessPanel({
    super.key,
    required this.entries,
    required this.today,
    this.rangeKey,
    this.summaryKey,
    this.dimensionsKey,
  });

  @override
  State<WellnessPanel> createState() => _WellnessPanelState();
}

class _WellnessPanelState extends State<WellnessPanel> {
  int _days = 30;

  static Color get _green => AppColors.success;
  static const _yellow = Color(0xFFE8B13D);
  static Color get _red => AppColors.teamRed;
  static TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);

  static get _dimColors => {
    WellnessDimension.sleep: AppColors.chart3,
    WellnessDimension.fatigue: AppColors.warning,
    WellnessDimension.musclePain: Color(0xFFC0392B),
    WellnessDimension.stress: AppColors.chart2,
    WellnessDimension.mood: Color(0xFF2E86C1),
  };

  static Color levelColor(String level) => switch (level) {
        'Green' => _green,
        'Yellow' => _yellow,
        _ => _red,
      };

  static String levelName(String level) => switch (level) {
        'Green' => 'Óptimo',
        'Yellow' => 'Precaución',
        _ => 'Riesgo',
      };

  static String _n(double v, [int dec = 1]) => v.toStringAsFixed(dec).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final p = WellnessPeriod(widget.entries, widget.today, _days);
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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: AppSpace.s8,
            spacing: AppSpace.s12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Mi bienestar', style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
                  SizedBox(height: AppSpace.s2),
                  Text('Cuestionario diario de McLean · más alto es mejor (1 a 5)',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ],
              ),
              SegmentedButton<int>(
                key: widget.rangeKey,
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 14, label: Text('14 días')),
                  ButtonSegment(value: 30, label: Text('30 días')),
                  ButtonSegment(value: 90, label: Text('90 días')),
                ],
                selected: {_days},
                onSelectionChanged: (s) => setState(() => _days = s.first),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          if (p.answered == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s24),
              child: Center(
                child: Text('No respondiste el cuestionario en los últimos $_days días.',
                    style: TextStyle(color: AppColors.textSecondary)),
              ),
            )
          else
            LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 820;
              final summary = KeyedSubtree(key: widget.summaryKey, child: _summary(p));
              final daily = _section('Evolución diaria', _dailyChart(p));
              final dims = _section('Por dimensión', _dimensionBars(p));
              final dimLines = _section('Dimensiones en el tiempo', _dimensionChart(p));
              final tip = _tip(p);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 330, child: summary),
                      const SizedBox(width: AppSpace.s16),
                      Expanded(child: daily),
                    ])
                  else ...[summary, const SizedBox(height: AppSpace.s16), daily],
                  if (p.entries.any((w) => w.hasDimensions)) ...[
                    const SizedBox(height: AppSpace.s16),
                    if (wide)
                      Row(key: widget.dimensionsKey, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: dims),
                        const SizedBox(width: AppSpace.s24),
                        Expanded(child: dimLines),
                      ])
                    else ...[KeyedSubtree(key: widget.dimensionsKey, child: dims), const SizedBox(height: AppSpace.s16), dimLines],
                  ],
                  if (tip != null) ...[
                    const SizedBox(height: AppSpace.s12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                      decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
                      child: Text.rich(tip, style: TextStyle(fontSize: AppType.bodySm, height: 1.4, color: AppColors.textPrimary)),
                    ),
                  ],
                ],
              );
            }),
        ],
      ),
    );
  }

  Widget _section(String title, Widget child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          const SizedBox(height: AppSpace.s8),
          child,
        ],
      );

  // ── Resumen: indicador del día, datos rápidos y días por estado ─────

  Widget _summary(WellnessPeriod p) {
    final last = p.latest!;
    final level = WellnessPeriod.levelOf(last);
    final color = levelColor(level);
    final isToday = last.date == widget.today;
    final before = p.average7Before(last);
    final diff = before == null ? null : last.score - before;
    final dropped = p.droppedToday;
    final dist = p.distribution;
    final total = math.max(1, dist.green + dist.yellow + dist.red);
    const days = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

    Widget mini(String label, String value, String suffix) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s2),
              Text.rich(TextSpan(children: [
                TextSpan(text: value, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
                TextSpan(text: suffix, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ])),
            ]),
          ),
        );

    Widget seg(int n, Color c) => n == 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(color: c));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(children: [
            SizedBox(
              width: 88,
              height: 88,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: (last.score / 5).clamp(0, 1).toDouble(),
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    color: color,
                    backgroundColor: AppColors.surfaceVariant,
                  ),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_n(last.score), style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w800)),
                  Text('de 5', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ]),
              ]),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isToday ? 'Hoy · ${days[last.date.weekday - 1]} ${last.date.day}' : 'Último registro · ${last.date.day}/${last.date.month}',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Text(levelName(level), style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: color)),
                ),
                if (diff != null) ...[
                  const SizedBox(height: AppSpace.s6),
                  Text(
                    '${diff >= 0 ? '▲' : '▼'} ${_n(diff.abs())} vs tu promedio de 7 días',
                    style: TextStyle(
                        fontSize: AppType.label,
                        color: diff.abs() < 0.05 ? AppColors.textSecondary : (diff > 0 ? AppColors.success : AppColors.error)),
                  ),
                ],
                if (dropped.isNotEmpty)
                  Text('${'bn.bajo'.tr} ${dropped.map((d) => d.trLabel.toLowerCase()).join(' ${'bn.y'.tr} ')}',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          mini('Promedio', _n(p.average!), ' /5'),
          const SizedBox(width: AppSpace.s8),
          mini('Respondiste', '${p.answered}', '/$_days'),
          const SizedBox(width: AppSpace.s8),
          mini('Racha', '${p.streak}', p.streak == 1 ? ' día' : ' días'),
        ]),
        const SizedBox(height: AppSpace.s12),
        Text('Días por estado', style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
        const SizedBox(height: AppSpace.s8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            height: 12,
            child: Row(children: [seg(dist.green, _green), seg(dist.yellow, _yellow), seg(dist.red, _red)]),
          ),
        ),
        StatsLegend([
          ('Óptimo ${_n(dist.green * 100 / total, 0)} %', _green),
          ('Precaución ${_n(dist.yellow * 100 / total, 0)} %', _yellow),
          ('Riesgo ${_n(dist.red * 100 / total, 0)} %', _red),
        ]),
      ],
    );
  }

  // ── Evolución diaria ───────────────────────────────────────────────

  Widget _dailyChart(WellnessPeriod p) {
    final line = p.timeline;
    final ma = p.movingAverage;
    final last = (line.length - 1).toDouble();
    final step = math.max(1, (line.length / 4).ceil());
    String label(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: math.max(1, last),
              minY: 1,
              maxY: 5,
              rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
                HorizontalRangeAnnotation(y1: 4, y2: 5, color: _green.withValues(alpha: 0.07)),
                HorizontalRangeAnnotation(y1: 3, y2: 4, color: _yellow.withValues(alpha: 0.10)),
                HorizontalRangeAnnotation(y1: 1, y2: 3, color: _red.withValues(alpha: 0.06)),
              ]),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 1,
                getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 1,
                    getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: _axis),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: 24,
                    getTitlesWidget: (v, m) {
                      final i = v.round();
                      if (v != i.toDouble() || i < 0 || i >= line.length) return const SizedBox.shrink();
                      final isLast = i == line.length - 1;
                      if (!isLast && (i % step != 0 || line.length - 1 - i < step / 2)) return const SizedBox.shrink();
                      return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(label(line[i].$1), style: _axis));
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      s.barIndex == 0
                          ? LineTooltipItem(
                              '${label(line[s.x.round()].$1)}\n${_n(s.y)} · '
                              '${levelName(WellnessPeriod.levelOf(line[s.x.round()].$2!))}',
                              const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                            )
                          : LineTooltipItem('Promedio 7 días: ${_n(s.y)}',
                              const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white70, fontSize: AppType.caption)),
                  ],
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (final (i, (_, w)) in line.indexed)
                      w == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), w.score.clamp(1, 5).toDouble()),
                  ],
                  isCurved: true,
                  curveSmoothness: 0.2,
                  preventCurveOverShooting: true,
                  color: AppColors.primary,
                  barWidth: 2.5,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, pct, bar, i) => FlDotCirclePainter(
                      radius: _days > 30 ? 2.6 : 3.6,
                      color: spot.y >= 4 ? _green : (spot.y >= 3 ? _yellow : _red),
                      strokeWidth: 1.5,
                      strokeColor: AppColors.surface,
                    ),
                  ),
                ),
                LineChartBarData(
                  spots: [
                    for (final (i, v) in ma.indexed) v == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), v.clamp(1, 5).toDouble()),
                  ],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: AppColors.iconMuted,
                  barWidth: 2,
                  dashArray: const [5, 4],
                  dotData: FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
        StatsLegend([('Puntaje del día', AppColors.primary), ('Promedio de 7 días', AppColors.iconMuted)]),
      ],
    );
  }

  // ── Dimensiones ────────────────────────────────────────────────────

  Widget _dimensionBars(WellnessPeriod p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final d in WellnessDimension.values)
          () {
            final v = p.dimensionAverage(d);
            final prev = p.dimensionPrevious(d);
            final delta = v == null || prev == null ? null : v - prev;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
              child: Row(children: [
                SizedBox(width: 112, child: Text(d.trLabel, style: const TextStyle(fontSize: AppType.bodySm))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: LinearProgressIndicator(
                      value: v == null ? 0 : (v / 5).clamp(0, 1).toDouble(),
                      minHeight: 10,
                      color: _dimColors[d],
                      backgroundColor: AppColors.surfaceVariant,
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(v == null ? '–' : _n(v),
                      textAlign: TextAlign.right, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
                ),
                SizedBox(
                  width: 52,
                  child: Text(
                    delta == null ? '' : (delta.abs() < 0.05 ? '= 0,0' : '${delta > 0 ? '▲' : '▼'} ${_n(delta.abs())}'),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: AppType.label,
                        color: delta == null || delta.abs() < 0.05
                            ? AppColors.textSecondary
                            : (delta > 0 ? AppColors.success : AppColors.error)),
                  ),
                ),
              ]),
            );
          }(),
        const SizedBox(height: AppSpace.s4),
        Text('Promedio del período y cambio frente al período anterior.',
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _dimensionChart(WellnessPeriod p) {
    final series = p.dimensionSeries;
    if (series.length < 2) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpace.s20),
        child: Text('Se necesitan más respuestas para ver la tendencia.',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    final step = math.max(1, (series.length / 5).ceil());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 180,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: (series.length - 1).toDouble(),
              minY: 1,
              maxY: 5,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 1,
                getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 1,
                    getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: _axis),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: 24,
                    getTitlesWidget: (v, m) {
                      final i = v.round();
                      if (v != i.toDouble() || i < 0 || i >= series.length || i % step != 0) return const SizedBox.shrink();
                      return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(series[i].$1, style: _axis));
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        '${s.barIndex == 0 ? '${_days <= 14 ? '' : 'Semana del '}${series[s.x.round()].$1}\n' : ''}'
                        '${WellnessDimension.values[s.barIndex].label}: ${_n(s.y)}',
                        TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final d in WellnessDimension.values)
                  LineChartBarData(
                    spots: [for (final (i, (_, m)) in series.indexed) FlSpot(i.toDouble(), m[d]!.clamp(1, 5).toDouble())],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: _dimColors[d],
                    barWidth: 2.2,
                    dotData: FlDotData(show: false),
                  ),
              ],
            ),
          ),
        ),
        StatsLegend([for (final d in WellnessDimension.values) (d.label, _dimColors[d]!)]),
      ],
    );
  }

  // ── Consejo ────────────────────────────────────────────────────────

  static const _advice = {
    WellnessDimension.sleep: 'Dormir bien antes de entrenar te ayuda a recuperarte y a concentrarte.',
    WellnessDimension.fatigue: 'Cuida tu descanso entre sesiones y cuéntale a tu entrenador si sigues cansado.',
    WellnessDimension.musclePain: 'Haz tu calentamiento y estiramientos, y avisa a tu entrenador si el dolor sigue.',
    WellnessDimension.stress: 'Respira profundo antes de cada lanzamiento y habla con tu entrenador si algo te preocupa.',
    WellnessDimension.mood: 'Comparte con tu equipo y tu entrenador cómo te sientes: no tienes que cargarlo solo.',
  };

  TextSpan? _tip(WellnessPeriod p) {
    final low = p.lowest;
    if (low == null || low.$2 >= 4.2) return null;
    return TextSpan(children: [
      const TextSpan(text: '💡 Tu '),
      TextSpan(text: low.$1.label.toLowerCase(), style: const TextStyle(fontWeight: FontWeight.w700)),
      TextSpan(text: ' es la dimensión más baja del período (${_n(low.$2)} / 5). ${_advice[low.$1]}'),
    ]);
  }
}
