import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/statistics.dart';
import 'charts/live_stats_widgets.dart';
import 'evaluation_hand_widgets.dart' show distanceLabel;
import '../../core/theme/app_dimens.dart';

/// Tipo de prueba: cambia la gráfica de dispersión.
enum LiveEvaluationKind { force, direction }

/// Estadísticas EN VIVO de las pruebas de fuerza y dirección: se actualizan
/// con cada lanzamiento registrado.
class StatisticsPanel extends StatelessWidget {
  final Statistics stats;
  final LiveEvaluationKind kind;

  /// Lanzamientos de la prueba (36, o 72 con ambas manos).
  final int totalThrows;

  /// Comparación derecha / izquierda (evaluación simultánea con ambas manos).
  final Widget? handComparison;

  const StatisticsPanel({
    super.key,
    required this.stats,
    this.kind = LiveEvaluationKind.force,
    this.totalThrows = 36,
    this.handComparison,
  });

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final points = stats.points;
    final done = stats.effectiveThrows + stats.failedThrows;
    final totalPoints = points.fold<int>(0, (a, p) => a + p.score);
    final avg = done == 0 ? 0.0 : totalPoints / done;
    final hasData = done > 0;

    return Container(
      color: AppColors.background,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16 + topPadding, AppSpace.s16, AppSpace.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LiveStatsHeader(
            title: kind == LiveEvaluationKind.force ? 'ev.tituloFuerza'.tr : 'ev.tituloDireccion'.tr,
            subtitle: hasData ? 'ep.seActualiza'.tr : 'ep.registraPrimero'.tr,
            done: done,
            total: totalThrows,
          ),
          const SizedBox(height: AppSpace.s12),

          // ── Indicadores ───────────────────────────────────────────
          KpiGrid(tiles: [
            KpiTile(
              label: 'ep.efectividad'.tr,
              value: '${stats.generalEffectiveness.toStringAsFixed(0)}%',
              caption: 'ep.puntosDe'.trParams({'n': '$totalPoints', 'm': '${done * 5}'}),
              color: AppColors.primary,
              icon: Symbols.insights_rounded,
              ring: stats.generalEffectiveness / 100,
            ),
            KpiTile(
              label: 'ep.precision'.tr,
              value: '${stats.precision.toStringAsFixed(0)}%',
              caption: 'ep.precisionSub'.tr,
              color: AppColors.chart2,
              icon: Symbols.gps_fixed_rounded,
              ring: stats.precision / 100,
            ),
            KpiTile(
              label: 'ep.promedio'.tr,
              value: '${avg.toStringAsFixed(1)} / 5',
              caption: 'ep.promedioSub'.tr,
              color: averageColor(avg),
              icon: Symbols.star_rounded,
            ),
            KpiTile(
              label: 'ep.efectivosFallidos'.tr,
              value: '${stats.effectiveThrows} · ${stats.failedThrows}',
              caption: _streakCaption(points),
              color: AppColors.chart3,
              icon: Symbols.check_circle_rounded,
            ),
          ]),

          if (handComparison != null) ...[
            const SizedBox(height: AppSpace.s12),
            handComparison!,
          ],

          // ── Últimos lanzamientos ──────────────────────────────────
          LiveSection(
            title: 'ep.ultimos'.tr,
            icon: Symbols.timeline_rounded,
            caption: 'ep.ultimosSub'.tr,
            child: hasData ? RecentScoresStrip(scores: [for (final p in points) p.score]) : LiveEmpty('ep.sinLanzamientos'.tr),
          ),

          // ── Por distancia ─────────────────────────────────────────
          LiveSection(
            title: 'ep.porDistancia'.tr,
            icon: Symbols.straighten_rounded,
            caption: 'ep.porDistanciaSub'.tr,
            child: Column(children: [
              _distanceRow(stats.shortStats, AppColors.distanceShort),
              _distanceRow(stats.mediumStats, AppColors.distanceMedium),
              _distanceRow(stats.longStats, AppColors.distanceLong),
            ]),
          ),

          // ── Puntaje por distancia objetivo ────────────────────────
          LiveSection(
            title: 'ep.porObjetivo'.tr,
            icon: Symbols.bar_chart_rounded,
            caption: 'ep.porObjetivoSub'.tr,
            child: hasData ? _byTargetDistance(points) : LiveEmpty('ep.aparece'.tr),
          ),

          // ── Rendimiento por bloque ────────────────────────────────
          LiveSection(
            title: 'ep.porBloque'.tr,
            icon: Symbols.show_chart_rounded,
            caption: 'ep.porBloqueSub'.tr,
            child: hasData
                ? BlockTrendChart(averages: [
                    for (var i = 0; i < stats.scoreByBlock.length; i++)
                      stats.blockCounts.length > i && stats.blockCounts[i] > 0 ? stats.scoreByBlock[i] : null,
                  ])
                : LiveEmpty('ep.aparece'.tr),
          ),

          // ── Distribución ──────────────────────────────────────────
          LiveSection(
            title: 'ep.distribucion'.tr,
            icon: Symbols.stacked_bar_chart_rounded,
            caption: 'ep.distribucionSub'.tr,
            child: ScoreDistributionChart(counts: stats.scoreDistribution),
          ),

          // ── Dispersión ────────────────────────────────────────────
          LiveSection(
            title: kind == LiveEvaluationKind.force ? 'ep.dondeCaen'.tr : 'ep.desvioLateral'.tr,
            icon: Symbols.scatter_plot_rounded,
            caption: kind == LiveEvaluationKind.force ? 'ep.dondeCaenSub'.tr : 'ep.desvioLateralSub'.tr,
            child: hasData
                ? (kind == LiveEvaluationKind.force
                    ? ForceImpactScatter(points: _impacts(points))
                    : DirectionImpactScatter(points: _impacts(points)))
                : LiveEmpty('ep.aparece'.tr),
          ),
        ]),
      ),
    );
  }

  static List<ImpactPoint> _impacts(List<ThrowPoint> points) => [
        for (var i = 0; i < points.length; i++)
          ImpactPoint(points[i].x, points[i].y, points[i].score, latest: i == points.length - 1),
      ];

  static String? _streakCaption(List<ThrowPoint> points) {
    if (points.isEmpty) return null;
    var streak = 0;
    for (final p in points.reversed) {
      if (p.score >= 3) {
        streak++;
      } else {
        break;
      }
    }
    return streak >= 2 ? 'ep.racha'.trParams({'n': '$streak'}) : null;
  }

  Widget _distanceRow(DistanceStats d, Color color) => LiveBarRow(
        label: distanceLabel(d.label),
        fraction: d.total == 0 ? 0 : d.totalPoints / (d.total * 5),
        value: d.total == 0 ? '—' : '${d.effectivenessByPoints.toStringAsFixed(0)}%',
        color: color,
        caption: d.total == 0
            ? 'ep.sinLanzamientosDist'.tr
            : 'ep.efectivosDe'.trParams({'n': '${d.hits}', 'm': '${d.total}', 'pts': '${d.totalPoints}'}),
      );

  Widget _byTargetDistance(List<ThrowPoint> points) {
    final distances = points.map((p) => p.distance).toSet().toList()..sort();
    final avgs = <double?>[];
    final counts = <int>[];
    for (final d in distances) {
      final list = points.where((p) => p.distance == d).toList();
      counts.add(list.length);
      avgs.add(list.isEmpty ? null : list.fold<int>(0, (a, p) => a + p.score) / list.length);
    }
    String label(double d) => d == d.roundToDouble() ? '${d.toInt()}' : d.toStringAsFixed(1);
    Color colorFor(double d) => d <= 4
        ? AppColors.distanceShort
        : d <= 7
            ? AppColors.distanceMedium
            : AppColors.distanceLong;
    return Column(children: [
      AverageBarChart(
        labels: [for (final d in distances) label(d)],
        averages: avgs,
        counts: counts,
        colors: [for (final d in distances) colorFor(d)],
      ),
      const SizedBox(height: AppSpace.s4),
      Text('ep.distanciaM'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
    ]);
  }
}
