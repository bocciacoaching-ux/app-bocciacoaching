import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/reports/athlete_home.dart';
import '../../../core/reports/team_wellness.dart';
import '../../../core/theme/app_colors.dart';
import '../../shared/widgets/stats_layout.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/i18n/i18n_dates.dart';

/// Colores y formatos compartidos por las tarjetas del bienestar del equipo.
abstract final class TeamWellnessStyle {
  static Color get green => AppColors.success;
  static const yellow = Color(0xFFE8B13D);
  static Color get red => AppColors.teamRed;
  static Color get empty => AppColors.border;

  static get dimColors => {
    WellnessDimension.sleep: AppColors.chart3,
    WellnessDimension.fatigue: AppColors.warning,
    WellnessDimension.musclePain: Color(0xFFC0392B),
    WellnessDimension.stress: AppColors.chart2,
    WellnessDimension.mood: Color(0xFF2E86C1),
  };

  static Color levelColor(String? level) => switch (level) {
        'Green' => green,
        'Yellow' => yellow,
        'Red' => red,
        _ => AppColors.iconMuted,
      };

  static String levelName(String? level) => switch (level) {
        'Green' => 'ih.optimo'.tr,
        'Yellow' => 'ih.precaucion'.tr,
        'Red' => 'ih.riesgo'.tr,
        _ => 'ic.sinSemaforo'.tr,
      };

  static String n(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
  static String day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  static List<String> get weekdays => [for (var d = 1; d <= 7; d++) diaTres(d)];

  static List<(String, Color)> get legend => [
    ('ih.optimo'.tr, green),
    ('ih.precaucion'.tr, yellow),
    ('ih.riesgo'.tr, red),
    ('ic.sinRespuesta'.tr, AppColors.borderStrong),
  ];
}

/// Mapa de calor: un atleta por fila y un día por columna.
class TeamWellnessHeatmap extends StatelessWidget {
  final TeamWellnessAnalytics analytics;
  final void Function(TeamWellnessAthlete athlete) onAthlete;
  const TeamWellnessHeatmap({required this.analytics, required this.onAthlete, super.key});

  static final _cellW = 40.0;
  static final _cellH = 32.0;
  static final _nameW = 128.0;
  static final _gap = 3.0;

  @override
  Widget build(BuildContext context) {
    final cols = analytics.days(14);
    final rows = analytics.heatmap(14);
    final head = TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.2);

    Widget cell(HomeWellness? w, DateTime d, String name, double cw) {
      final color = w == null ? TeamWellnessStyle.empty : TeamWellnessStyle.levelColor(w.level);
      final text = w == null ? '·' : TeamWellnessStyle.n(w.score);
      final label = w == null
          ? 'teamWellnessInsights.sinRespuesta'.trParams({'a': '$name', 'b': '${TeamWellnessStyle.day(d)}'})
          : '$name, ${TeamWellnessStyle.day(d)}: ${TeamWellnessStyle.n(w.score)}, ${TeamWellnessStyle.levelName(w.level)}';
      return Tooltip(
        message: label,
        child: Semantics(
          label: label,
          excludeSemantics: true,
          child: Container(
            width: cw,
            height: _cellH,
            margin: EdgeInsets.all(_gap / AppSpace.s2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: w != null && w.level != 'Yellow' ? AppColors.fillOf(color) : color,
                borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Text(text,
                style: TextStyle(
                  fontSize: AppType.caption,
                  fontWeight: FontWeight.w600,
                  color: w == null
                      ? AppColors.textSecondary
                      : (w.level == 'Yellow' ? Colors.black87 : Colors.white),
                )),
          ),
        ),
      );
    }

    Widget table(double cw) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          SizedBox(width: _nameW),
          for (final d in cols)
            SizedBox(
              width: cw + _gap,
              child: Text('${TeamWellnessStyle.weekdays[d.weekday - 1]}\n${d.day}',
                  textAlign: TextAlign.center, style: head),
            ),
          SizedBox(width: 48, child: Text('teamWellnessInsights.prom'.tr, textAlign: TextAlign.center, style: head)),
        ]),
        const SizedBox(height: AppSpace.s4),
        for (final r in rows)
          Row(children: [
            SizedBox(
              width: _nameW,
              child: InkWell(
                onTap: () => onAthlete(r.athlete),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s2),
                  child: Text(r.athlete.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.primary, fontWeight: FontWeight.w500)),
                ),
              ),
            ),
            for (final (i, d) in cols.indexed) cell(r.cells[i], d, r.athlete.name, cw),
            SizedBox(
              width: 48,
              child: Text(r.average == null ? '-' : TeamWellnessStyle.n(r.average!),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
            ),
          ]),
      ],
    );

    return StatsCard(
      title: 'teamWellnessInsights.mapaUltimos14Dias'.tr,
      subtitle: 'teamWellnessInsights.puntajeDiarioCadaAtleta'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rows.isEmpty)
            StatsMessage(icon: Symbols.groups_rounded, text: 'teamWellnessInsights.equipoNoTieneAtletas'.tr)
          else
            // Las celdas se achican un poco (hasta 32) para que entre todo en
            // iPad; si aun así no entra, se desplaza de lado.
            LayoutBuilder(builder: (context, c) {
              final fit = (c.maxWidth - _nameW - 48) / cols.length - _gap;
              final cw = fit.clamp(32.0, _cellW);
              return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table(cw));
            }),
          const SizedBox(height: AppSpace.s8),
          StatsLegend(TeamWellnessStyle.legend),
        ],
      ),
    );
  }
}

/// Promedio diario del equipo (30 días) con el % de respuesta en un gráfico aparte.
class TeamWellnessTrend extends StatelessWidget {
  final TeamWellnessAnalytics analytics;
  const TeamWellnessTrend({required this.analytics, super.key});

  static TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);

  @override
  Widget build(BuildContext context) {
    final days = analytics.trend(30);
    final last = days.length - 1;
    final answered = days.where((d) => d.average != null).length;

    Widget bottom(double v, TitleMeta m) {
      final i = v.round();
      if (v != i.toDouble() || i < 0 || i > last) return const SizedBox.shrink();
      if (i != last && (i % 7 != 0 || last - i < 4)) return const SizedBox.shrink();
      return Padding(
          padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(TeamWellnessStyle.day(days[i].date), style: _axis));
    }

    final spots = [
      for (final (i, d) in days.indexed) d.average == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), d.average!),
    ];

    final average = LineChart(LineChartData(
      minX: 0,
      maxX: last.toDouble(),
      minY: 1,
      maxY: 5,
      rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
        HorizontalRangeAnnotation(y1: 4, y2: 5, color: TeamWellnessStyle.green.withValues(alpha: 0.07)),
        HorizontalRangeAnnotation(y1: 3, y2: 4, color: TeamWellnessStyle.yellow.withValues(alpha: 0.10)),
        HorizontalRangeAnnotation(y1: 1, y2: 3, color: TeamWellnessStyle.red.withValues(alpha: 0.06)),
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
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 1, reservedSize: 24, getTitlesWidget: bottom)),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (spots) => [
            for (final s in spots)
              LineTooltipItem(
                'teamWellnessInsights.nequipoRespondio'.trParams({'a': '${TeamWellnessStyle.day(days[s.x.round()].date)}', 'b': '${TeamWellnessStyle.n(s.y)}', 'c': '${days[s.x.round()].responseRate.round()}'}),
                const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
              ),
          ],
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          preventCurveOverShooting: true,
          color: AppColors.primary,
          barWidth: 2.5,
          dotData: FlDotData(
            show: true,
            getDotPainter: (s, p, b, i) => FlDotCirclePainter(radius: 2.5, color: AppColors.primary, strokeWidth: 0),
          ),
        ),
      ],
    ));

    final rate = BarChart(BarChartData(
      minY: 0,
      maxY: 100,
      gridData: FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: 100,
            getTitlesWidget: (v, m) => Text('${v.toInt()}', style: _axis),
          ),
        ),
      ),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
            'teamWellnessInsights.respondio'.trParams({'a': '${TeamWellnessStyle.day(days[g.x].date)}', 'b': '${r.toY.round()}'}),
            const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
          ),
        ),
      ),
      barGroups: [
        for (final (i, d) in days.indexed)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: d.responseRate,
              width: 6,
              color: AppColors.primary.withValues(alpha: 0.35),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
            ),
          ]),
      ],
    ));

    return StatsCard(
      title: 'teamWellnessInsights.tendenciaEquipo'.tr,
      subtitle: 'teamWellnessInsights.puntajePromedioDiario1'.tr,
      child: answered == 0
          ? StatsMessage(icon: Symbols.show_chart_rounded, text: 'teamWellnessInsights.aunNoHayRespuestas'.tr)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 200, child: average),
                const SizedBox(height: AppSpace.s12),
                Text('teamWellnessInsights.atletasRespondieron'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s6),
                SizedBox(height: 56, child: rate),
              ],
            ),
    );
  }
}

/// Lista de atletas a vigilar.
class TeamWellnessAlerts extends StatelessWidget {
  final List<TeamWellnessAlert> alerts;
  final void Function(TeamWellnessAthlete athlete) onAthlete;
  const TeamWellnessAlerts({required this.alerts, required this.onAthlete, super.key});

  @override
  Widget build(BuildContext context) {
    return StatsCard(
      title: 'teamWellnessInsights.atletasVigilar'.tr,
      subtitle: 'teamWellnessInsights.segunSusUltimos7'.tr,
      child: alerts.isEmpty
          ? StatsMessage(icon: Symbols.verified_rounded, text: 'teamWellnessInsights.nadieNecesitaAtencionEspecial'.tr)
          : Column(children: [
              for (final (i, a) in alerts.take(8).indexed) ...[
                if (i > 0) Divider(height: 1, color: AppColors.background),
                InkWell(
                  onTap: () => onAthlete(a.athlete),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s2),
                        child: Icon(
                          a.severity >= 2 ? Symbols.error_rounded : Symbols.warning_amber_rounded,
                          size: 16,
                          color: a.severity >= 2 ? TeamWellnessStyle.red : AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${a.athlete.name} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: a.text),
                          ]),
                          style: TextStyle(fontSize: AppType.bodySm, height: 1.35, color: AppColors.textPrimary),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ]),
    );
  }
}

/// Las cinco dimensiones del día frente a los 7 días anteriores.
class TeamWellnessDimensions extends StatelessWidget {
  final List<TeamDimension> dimensions;
  const TeamWellnessDimensions({required this.dimensions, super.key});

  @override
  Widget build(BuildContext context) {
    final any = dimensions.any((d) => d.value != null);
    return StatsCard(
      title: 'teamWellnessInsights.dimensionesEquipo'.tr,
      subtitle: 'teamWellnessInsights.promedioDia15'.tr,
      child: !any
          ? StatsMessage(icon: Symbols.tune_rounded, text: 'teamWellnessInsights.nadieHaRespondidoEste'.tr)
          : Column(children: [
              for (final d in dimensions)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                  child: Row(children: [
                    SizedBox(
                      width: 116,
                      child: Text(d.dimension.label, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: LinearProgressIndicator(
                          value: d.value == null ? 0 : (d.value! / 5).clamp(0.0, 1.0),
                          minHeight: 10,
                          color: TeamWellnessStyle.dimColors[d.dimension],
                          backgroundColor: AppColors.surfaceVariant,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(d.value == null ? '-' : TeamWellnessStyle.n(d.value!),
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
                    ),
                    SizedBox(width: 64, child: _Delta(d.diff)),
                  ]),
                ),
            ]),
    );
  }
}

class _Delta extends StatelessWidget {
  final double? diff;
  const _Delta(this.diff);

  @override
  Widget build(BuildContext context) {
    final d = diff;
    if (d == null) return const SizedBox.shrink();
    final flat = d.abs() < 0.05;
    final color = flat ? AppColors.textSecondary : (d > 0 ? AppColors.success : AppColors.error);
    final arrow = flat ? '=' : (d > 0 ? '▲' : '▼');
    return Text('$arrow ${TeamWellnessStyle.n(d.abs())}',
        textAlign: TextAlign.right, style: TextStyle(fontSize: AppType.label, color: color));
  }
}

/// Indicadores de cabecera.
List<StatsKpi> teamWellnessKpis({
  required int completed,
  required int total,
  required List<String> pendingNames,
  required int green,
  required int yellow,
  required int red,
  required int redFlags,
  TeamWellnessAnalytics? analytics,
}) {
  String firstNames(List<String> names) {
    final shown = names.take(2).map((n) => n.split(' ').first).join(' y ');
    return names.length > 2 ? 'teamWellnessInsights.mas'.trParams({'a': '$shown', 'b': '${names.length - 2}'}) : shown;
  }

  final avg = analytics?.average;
  final prev = analytics?.averagePrevious7;
  final diff = avg == null || prev == null ? null : avg - prev;
  final respondedPct = total == 0 ? 0 : (completed * 100 / total).round();
  final answered = math.max(1, completed);
  return [
    StatsKpi('twi.respondieron'.tr, 'teamOverview.de'.trParams({'a': '$completed', 'b': '$total'}),
        note: pendingNames.isEmpty ? 'teamWellnessInsights.equipo'.trParams({'a': '$respondedPct'}) : 'teamWellnessInsights.faltan'.trParams({'a': '${firstNames(pendingNames)}'}),
        tone: pendingNames.isEmpty ? 1 : -1),
    StatsKpi('teamWellnessInsights.promedioEquipo'.tr, avg == null ? '-' : '${TeamWellnessStyle.n(avg)} / 5',
        note: diff == null
            ? 'teamWellnessInsights.sinDatos7Dias'.tr
            : 'twi.vs7Dias'.trParams({'a': '${diff >= 0 ? '▲' : '▼'} ${TeamWellnessStyle.n(diff.abs())}'}),
        tone: diff == null || diff.abs() < 0.05 ? 0 : (diff > 0 ? 1 : -1)),
    StatsKpi('ih.optimo'.tr, '$green', note: 'teamWellnessInsights.respondieron'.trParams({'a': '${(green * 100 / answered).round()}'})),
    StatsKpi('ih.precaucion'.tr, '$yellow', note: 'teamWellnessInsights.respondieron'.trParams({'a': '${(yellow * 100 / answered).round()}'})),
    StatsKpi('ih.riesgo'.tr, '$red', note: red == 0 ? 'teamWellnessInsights.nadieRiesgo'.tr : 'teamWellnessInsights.revisaSuDetalle'.tr, tone: red == 0 ? 1 : -1),
    StatsKpi('twi.banderas'.tr, '$redFlags',
        note: redFlags == 0 ? 'teamWellnessInsights.sinDolorRequieraAtencion'.tr : 'teamWellnessInsights.seguimientoDolor'.tr, tone: redFlags == 0 ? 1 : -1),
  ];
}
