import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/training_indicators.dart';
import '../widgets/stats_layout.dart';
import '../../../core/theme/app_dimens.dart';

/// Estadísticas › Entrenamiento: análisis de los ejercicios según su montaje
/// (distancia, metros, cajón, mano, color, modalidad, diagonal), el momento de la
/// sesión, las metas de las series, la validación del entrenador, el esfuerzo y
/// el día de la semana.
class TrainingAnalysisView extends StatelessWidget {
  final TrainingIndicators data;
  const TrainingAnalysisView({super.key, required this.data});

  static Color get _red => AppColors.teamRed;
  static Color get _yellow => AppColors.warning;
  static get _rangeColors => {
    'corta': AppColors.distanceShort,
    'media': AppColors.distanceMedium,
    'larga': AppColors.distanceLong,
  };

  static String _thousands(int v) {
    final s = v.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final a = data.analysis;
    final insights = a.insights();
    final cells = <StatsCell>[
      if (insights.isNotEmpty)
        StatsCell.wide(StatsCard(
          title: 'sa.hallazgos'.tr,
          subtitle: 'trainingAnalysis.calculadosConEjerciciosPeriodo'.tr,
          child: _Insights(insights),
        )),
      if (a.byRange.isNotEmpty)
        StatsCell(3, StatsCard(
          title: 'ep.porDistancia'.tr,
          subtitle: 'trainingAnalysis.aciertosLanzamientosPorRango'.tr,
          child: _PctBars(
            groups: a.byRange,
            colorOf: (g) => _rangeColors[g.key] ?? AppColors.primary,
            labelOf: (g) => '${g.label} (${_thousands(g.v.done)})',
          ),
        )),
      if (a.byMeters.length >= 2)
        StatsCell(3, StatsCard(
          title: 'trainingAnalysis.porMetros'.tr,
          subtitle: 'trainingAnalysis.aciertosSegunDistanciaMetros'.tr,
          child: _MetersLine(a.byMeters),
        )),
      if (a.byBox.isNotEmpty)
        StatsCell(2, StatsCard(
          title: 'trainingAnalysis.porCajon'.tr,
          subtitle: 'trainingAnalysis.aciertosDesdeCadaCajon'.tr,
          child: _Court(a.byBox),
        )),
      if (a.byHand.isNotEmpty || a.byColor.isNotEmpty || a.byModality.isNotEmpty || a.byDiagonal.isNotEmpty)
        StatsCell(4, StatsCard(
          title: 'trainingAnalysis.comparativos'.tr,
          subtitle: 'trainingAnalysis.aciertosSegunMontajeEjercicio'.tr,
          child: _Comparatives(a),
        )),
      if (a.bySessionMoment.any((g) => g.v.effectiveness != null))
        StatsCell(2, StatsCard(
          title: 'trainingAnalysis.dentroSesion'.tr,
          subtitle: 'trainingAnalysis.aciertosSegunMomentoSesion'.tr,
          child: _PctBars(
            groups: a.bySessionMoment,
            colorOf: (_) => AppColors.primary,
            labelOf: (g) => g.label,
            height: 170,
          ),
        )),
      if (a.validatedSets > 0)
        StatsCell(2, StatsCard(
          title: 'trainingAnalysis.atletaVsEntrenador'.tr,
          subtitle: 'trainingAnalysis.aciertosRegistraAtletaValida'.tr,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _PctBars(
              groups: [
                TrainingGroup('atleta', 'bc.atleta'.tr,
                    TrainingVolume(scored: a.validatedThrows, hits: a.validatedAthleteHits,
                        effectiveness: a.validatedAthleteHits * 100 / a.validatedThrows)),
                TrainingGroup('entrenador', 'nav.entrenador'.tr,
                    TrainingVolume(scored: a.validatedThrows, hits: a.validatedCoachHits,
                        effectiveness: a.validatedCoachHits * 100 / a.validatedThrows)),
              ],
              colorOf: (g) => g.key == 'atleta' ? AppColors.primary : AppColors.warning,
              labelOf: (g) => g.label,
              height: 150,
            ),
            Text('trainingAnalysis.seriesConDosMarcas'.trParams({'a': '${a.validatedSets}'}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        )),
      if (a.goals > 0)
        StatsCell(2, StatsCard(
          title: 'trainingAnalysis.objetivosSeries'.tr,
          subtitle: 'trainingAnalysis.seriesConMetaAciertos'.trParams({'a': '${a.goals}'}),
          child: _PctBars(
            groups: [
              TrainingGroup('meta', 'trainingAnalysis.llegoMeta'.tr, TrainingVolume(effectiveness: a.goalsReached * 100 / a.goals, hits: a.goalsReached)),
              TrainingGroup('minimo', 'trainingAnalysis.minimo'.tr, TrainingVolume(effectiveness: a.goalsMinimum * 100 / a.goals, hits: a.goalsMinimum)),
              TrainingGroup('no', 'trainingAnalysis.noLlego'.tr, TrainingVolume(effectiveness: a.goalsMissed * 100 / a.goals, hits: a.goalsMissed)),
            ],
            colorOf: (g) => switch (g.key) { 'meta' => AppColors.success, 'minimo' => _yellow, _ => _red },
            labelOf: (g) => g.label,
            tooltipOf: (g) => '${g.label}\n${'ta.nSeries'.trParams({'a': '${g.v.hits}'})}',
            height: 170,
          ),
        )),
      if (a.rpeWeeks.length >= 2)
        StatsCell(3, StatsCard(
          title: 'trainingAnalysis.esfuerzoFatiga'.tr,
          subtitle: 'trainingAnalysis.rpePlanificadoPercibidoFatiga'.tr,
          child: _RpeLines(a.rpeWeeks),
        )),
      if (a.byWeekday.isNotEmpty)
        StatsCell(3, StatsCard(
          title: 'trainingAnalysis.porDiaSemana'.tr,
          subtitle: 'trainingAnalysis.aciertosSesionesHechasPor'.tr,
          child: _PctBars(
            groups: a.byWeekday,
            colorOf: (_) => AppColors.primary,
            labelOf: (g) => '${g.label} (${g.sessions})',
          ),
        )),
    ];
    if (cells.isEmpty) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: AppSpace.s12), child: StatsGrid(cells));
  }
}

// ═══════════════════════════════════════════════════════════════════
// Piezas
// ═══════════════════════════════════════════════════════════════════

TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);

class _Insights extends StatelessWidget {
  final List<String> items;
  const _Insights(this.items);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: EdgeInsets.only(top: AppSpace.s2, right: AppSpace.s8),
                  child: Icon(Symbols.lightbulb_outline_rounded, size: 16, color: AppColors.warning),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      for (final (i, part) in s.split('**').indexed)
                        if (part.isNotEmpty)
                          TextSpan(text: part, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
                    ]),
                    style: TextStyle(fontSize: AppType.bodySm, height: 1.35, color: AppColors.textPrimary),
                  ),
                ),
              ]),
            ),
        ],
      );
}

/// Barras de % de aciertos por grupo, con tooltip de aciertos y lanzamientos.
class _PctBars extends StatelessWidget {
  final List<TrainingGroup> groups;
  final Color Function(TrainingGroup) colorOf;
  final String Function(TrainingGroup) labelOf;
  final String Function(TrainingGroup)? tooltipOf;
  final double height;

  const _PctBars({
    required this.groups,
    required this.colorOf,
    required this.labelOf,
    this.tooltipOf,
    this.height = 190,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final slot = (c.maxWidth - 40) / math.max(1, groups.length);
      final barW = (slot * 0.55).clamp(10.0, 56.0);
      return SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            maxY: 100,
            minY: 0,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: 25,
              getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 36,
                  interval: 25,
                  getTitlesWidget: (v, m) => Text('${v.toInt()}%', style: _axis),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  getTitlesWidget: (v, m) {
                    final i = v.toInt();
                    if (i < 0 || i >= groups.length) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s6),
                      child: SizedBox(
                        width: slot,
                        child: Text(labelOf(groups[i]),
                            textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: _axis),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, gi, rod, ri) {
                  final g = groups[group.x];
                  final text = tooltipOf?.call(g) ??
                      '${g.label}\n${(g.v.effectiveness ?? 0).toStringAsFixed(1).replaceAll('.', ',')} % · '
                          'ta.deAciertos'.trParams({'a': '${g.v.hits}', 'b': '${g.v.scored}'});
                  return BarTooltipItem(text, const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption));
                },
              ),
            ),
            barGroups: [
              for (final (i, g) in groups.indexed)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: (g.v.effectiveness ?? 0).clamp(0, 100).toDouble(),
                    width: barW,
                    color: colorOf(g),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                  ),
                ]),
            ],
          ),
        ),
      );
    });
  }
}

class _MetersLine extends StatelessWidget {
  final List<TrainingGroup> meters;
  const _MetersLine(this.meters);

  @override
  Widget build(BuildContext context) {
    final step = math.max(1, (meters.length / 8).ceil());
    return SizedBox(
      height: 190,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 100,
          minX: 0,
          maxX: (meters.length - 1).toDouble(),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: 25,
            getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                interval: 25,
                getTitlesWidget: (v, m) => Text('${v.toInt()}%', style: _axis),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 24,
                getTitlesWidget: (v, m) {
                  final i = v.round();
                  if (v != i.toDouble() || i < 0 || i >= meters.length || i % step != 0) return const SizedBox.shrink();
                  return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(meters[i].label, style: _axis));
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
                  () {
                    final g = meters[s.x.round()];
                    return LineTooltipItem(
                      '${g.label}\n${s.y.toStringAsFixed(1).replaceAll('.', ',')} % · ${g.v.hits} de ${g.v.scored}',
                      const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                    );
                  }(),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (final (i, g) in meters.indexed)
                  g.v.effectiveness == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), g.v.effectiveness!.clamp(0, 100).toDouble()),
              ],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.success,
              barWidth: 2.5,
              belowBarData: BarAreaData(show: true, color: AppColors.success.withValues(alpha: 0.08)),
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, p, bar, i) => FlDotCirclePainter(
                  radius: 3.2,
                  color: AppColors.surface,
                  strokeWidth: 2,
                  strokeColor: AppColors.success,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Los 6 cajones de la cancha con su % de aciertos.
class _Court extends StatelessWidget {
  final List<TrainingGroup> boxes;
  const _Court(this.boxes);

  static Color _bg(double? v) => v == null
      ? AppColors.surfaceVariant
      : HSLColor.fromAHSL(1, (v * 1.2).clamp(0, 120).toDouble(), 0.55, 0.86 - v * 0.0015).toColor();

  @override
  Widget build(BuildContext context) {
    final byKey = {for (final b in boxes) b.key: b};
    return Column(children: [
      Row(children: [
        for (var i = 1; i <= 6; i++) ...[
          if (i > 1) const SizedBox(width: AppSpace.s4),
          Expanded(
            child: Tooltip(
              message: byKey['$i'] == null
                  ? 'trainingAnalysis.cajonSinEjercicios'.trParams({'a': '$i'})
                  : 'ta.cajonAciertos'.trParams({'a': '$i', 'b': '${byKey['$i']!.v.hits}', 'c': '${byKey['$i']!.v.scored}'}),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s2),
                decoration: BoxDecoration(color: _bg(byKey['$i']?.v.effectiveness), borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Column(children: [
                  Text('$i', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  FittedBox(
                    child: Text(
                      byKey['$i']?.v.effectiveness == null
                          ? '–'
                          : '${byKey['$i']!.v.effectiveness!.toStringAsFixed(0)}%',
                      style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold),
                    ),
                  ),
                  FittedBox(
                    child: Text(byKey['$i'] == null ? '' : 'ta.lanz'.trParams({'a': '${byKey['$i']!.v.done}'}),
                        style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ]),
      // Campo de juego (vista superior) con la V de la zona de lanzamiento.
      Container(
        height: 110,
        margin: const EdgeInsets.only(top: AppSpace.s4),
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border(
            left: BorderSide(color: AppColors.borderStrong, width: 2),
            right: BorderSide(color: AppColors.borderStrong, width: 2),
            bottom: BorderSide(color: AppColors.borderStrong, width: 2),
          ),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppRadius.sm)),
        ),
        alignment: Alignment.center,
        child: Text('V', style: TextStyle(fontSize: 40, color: AppColors.borderStrong)),
      ),
    ]);
  }
}

class _Comparatives extends StatelessWidget {
  final TrainingAnalysis a;
  const _Comparatives(this.a);

  static get _colors => {
    'derecha': AppColors.primary,
    'izquierda': AppColors.warning,
    'mixta': AppColors.chart2,
    'roja': AppColors.teamRed,
    'azul': AppColors.teamBlue,
    'individual': AppColors.primary,
    'pares': AppColors.chart2,
    'equipos': AppColors.chart3,
    'propia': AppColors.success,
    'contraria': Color(0xFFE8B13D),
  };

  Widget _group(String title, List<TrainingGroup> groups) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s2),
            child: Text(title.toUpperCase(),
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.3)),
          ),
          for (final g in groups)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
              child: Row(children: [
                SizedBox(width: 84, child: Text(g.label, style: const TextStyle(fontSize: AppType.bodySm))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: LinearProgressIndicator(
                      value: ((g.v.effectiveness ?? 0) / 100).clamp(0, 1).toDouble(),
                      minHeight: 11,
                      color: _colors[g.key] ?? AppColors.primary,
                      backgroundColor: AppColors.surfaceVariant,
                    ),
                  ),
                ),
                SizedBox(
                  width: 50,
                  child: Text(g.v.effectiveness == null ? '–' : '${g.v.effectiveness!.toStringAsFixed(0)} %',
                      textAlign: TextAlign.right, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
                ),
                SizedBox(
                  width: 70,
                  child: Text('trainingAnalysis.lanz'.trParams({'a': '${g.v.done}'}),
                      textAlign: TextAlign.right, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ),
              ]),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final blocks = [
      if (a.byHand.isNotEmpty) _group('ae.mano'.tr, a.byHand),
      if (a.byColor.isNotEmpty) _group('trainingAnalysis.colorBola'.tr, a.byColor),
      if (a.byModality.isNotEmpty) _group('comp.modalidad'.tr, a.byModality),
      if (a.byDiagonal.isNotEmpty) _group('ta.diagonal'.tr, a.byDiagonal),
    ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 560) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: blocks);
      final left = <Widget>[], right = <Widget>[];
      for (final (i, b) in blocks.indexed) {
        (i.isEven ? left : right).add(b);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: left)),
        const SizedBox(width: AppSpace.s24),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: right)),
      ]);
    });
  }
}

class _RpeLines extends StatelessWidget {
  final List<TrainingRpeWeek> weeks;
  const _RpeLines(this.weeks);

  @override
  Widget build(BuildContext context) {
    final series = <(String, Color, List<double?>, bool)>[
      ('ta.rpePlan'.tr, AppColors.iconMuted, [for (final w in weeks) w.plannedRpe], true),
      ('ta.rpePerc'.tr, AppColors.warning, [for (final w in weeks) w.reportedRpe], false),
      ('trainingAnalysis.fatigaIniciar'.tr, AppColors.chart2, [for (final w in weeks) w.startFatigue], false),
      ('trainingAnalysis.fatigaTerminar'.tr, AppColors.teamRed, [for (final w in weeks) w.endFatigue], false),
    ].where((s) => s.$3.any((v) => v != null)).toList();
    final step = math.max(1, (weeks.length / 6).ceil());
    String label(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: 10,
            minX: 0,
            maxX: (weeks.length - 1).toDouble(),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: 2.5,
              getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: 2.5,
                  getTitlesWidget: (v, m) => Text(v.toStringAsFixed(v % 1 == 0 ? 0 : 1).replaceAll('.', ','), style: _axis),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 24,
                  getTitlesWidget: (v, m) {
                    final i = v.round();
                    if (v != i.toDouble() || i < 0 || i >= weeks.length || i % step != 0) return const SizedBox.shrink();
                    return Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(label(weeks[i].weekStart), style: _axis));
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
                      '${s.barIndex == 0 ? 'Semana del ${label(weeks[s.x.round()].weekStart)}\n' : ''}'
                      '${series[s.barIndex].$1}: ${s.y.toStringAsFixed(1).replaceAll('.', ',')}',
                      const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                    ),
                ],
              ),
            ),
            lineBarsData: [
              for (final s in series)
                LineChartBarData(
                  spots: [
                    for (final (i, v) in s.$3.indexed) v == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), v.clamp(0, 10).toDouble()),
                  ],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: s.$2,
                  barWidth: 2.3,
                  dashArray: s.$4 ? const [5, 4] : null,
                  dotData: FlDotData(show: weeks.length <= 16),
                ),
            ],
          ),
        ),
      ),
      StatsLegend([for (final s in series) (s.$1, s.$2)]),
    ]);
  }
}
