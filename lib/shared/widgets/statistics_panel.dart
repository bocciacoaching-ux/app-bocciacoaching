import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/statistics.dart';
import 'charts/live_stats_widgets.dart';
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
            title: kind == LiveEvaluationKind.force ? 'Prueba de fuerza' : 'Prueba de dirección',
            subtitle: hasData ? 'Se actualiza con cada lanzamiento' : 'Registra el primer lanzamiento para ver datos',
            done: done,
            total: totalThrows,
          ),
          const SizedBox(height: AppSpace.s12),

          // ── Indicadores ───────────────────────────────────────────
          KpiGrid(tiles: [
            KpiTile(
              label: 'Efectividad',
              value: '${stats.generalEffectiveness.toStringAsFixed(0)}%',
              caption: '$totalPoints de ${done * 5} puntos',
              color: AppColors.primary,
              icon: Icons.insights_rounded,
              ring: stats.generalEffectiveness / 100,
            ),
            KpiTile(
              label: 'Precisión',
              value: '${stats.precision.toStringAsFixed(0)}%',
              caption: 'Lanzamientos de 3 o más',
              color: AppColors.chart2,
              icon: Icons.gps_fixed_rounded,
              ring: stats.precision / 100,
            ),
            KpiTile(
              label: 'Promedio',
              value: '${avg.toStringAsFixed(1)} / 5',
              caption: 'Puntos por lanzamiento',
              color: averageColor(avg),
              icon: Icons.star_rounded,
            ),
            KpiTile(
              label: 'Efectivos · fallidos',
              value: '${stats.effectiveThrows} · ${stats.failedThrows}',
              caption: _streakCaption(points),
              color: AppColors.chart3,
              icon: Icons.check_circle_outline_rounded,
            ),
          ]),

          if (handComparison != null) ...[
            const SizedBox(height: AppSpace.s12),
            handComparison!,
          ],

          // ── Últimos lanzamientos ──────────────────────────────────
          LiveSection(
            title: 'Últimos lanzamientos',
            icon: Icons.timeline_rounded,
            caption: 'Puntaje de los 12 más recientes (el último a la derecha).',
            child: hasData ? RecentScoresStrip(scores: [for (final p in points) p.score]) : const LiveEmpty('Aún no hay lanzamientos.'),
          ),

          // ── Por distancia ─────────────────────────────────────────
          LiveSection(
            title: 'Por distancia',
            icon: Icons.straighten_rounded,
            caption: 'Corta hasta 4 m · Media hasta 7 m · Larga más de 7 m.',
            child: Column(children: [
              _distanceRow(stats.shortStats, AppColors.distanceShort),
              _distanceRow(stats.mediumStats, AppColors.distanceMedium),
              _distanceRow(stats.longStats, AppColors.distanceLong),
            ]),
          ),

          // ── Puntaje por distancia objetivo ────────────────────────
          LiveSection(
            title: 'Puntaje por distancia objetivo',
            icon: Icons.bar_chart_rounded,
            caption: 'Promedio en cada distancia de la prueba: dónde controla mejor la fuerza.',
            child: hasData ? _byTargetDistance(points) : const LiveEmpty('Aparece al registrar lanzamientos.'),
          ),

          // ── Rendimiento por bloque ────────────────────────────────
          LiveSection(
            title: 'Rendimiento por bloque',
            icon: Icons.show_chart_rounded,
            caption: 'Promedio cada 6 lanzamientos: si baja al final puede ser fatiga.',
            child: hasData
                ? BlockTrendChart(averages: [
                    for (var i = 0; i < stats.scoreByBlock.length; i++)
                      stats.blockCounts.length > i && stats.blockCounts[i] > 0 ? stats.scoreByBlock[i] : null,
                  ])
                : const LiveEmpty('Aparece al registrar lanzamientos.'),
          ),

          // ── Distribución ──────────────────────────────────────────
          LiveSection(
            title: 'Distribución de puntajes',
            icon: Icons.stacked_bar_chart_rounded,
            caption: 'Cuántos lanzamientos hubo de cada puntaje.',
            child: ScoreDistributionChart(counts: stats.scoreDistribution),
          ),

          // ── Dispersión ────────────────────────────────────────────
          LiveSection(
            title: kind == LiveEvaluationKind.force ? 'Dónde caen las bolas' : 'Desvío lateral',
            icon: Icons.scatter_plot_rounded,
            caption: kind == LiveEvaluationKind.force
                ? 'Todos los impactos sobre la diana; la cruz azul es el centro del agrupamiento.'
                : 'Todos los impactos sobre las zonas; la cruz azul es el centro del agrupamiento.',
            child: hasData
                ? (kind == LiveEvaluationKind.force
                    ? ForceImpactScatter(points: _impacts(points))
                    : DirectionImpactScatter(points: _impacts(points)))
                : const LiveEmpty('Aparece al registrar lanzamientos.'),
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
    return streak >= 2 ? 'Racha: $streak efectivos seguidos' : null;
  }

  Widget _distanceRow(DistanceStats d, Color color) => LiveBarRow(
        label: d.label,
        fraction: d.total == 0 ? 0 : d.totalPoints / (d.total * 5),
        value: d.total == 0 ? '—' : '${d.effectivenessByPoints.toStringAsFixed(0)}%',
        color: color,
        caption: d.total == 0
            ? 'Sin lanzamientos todavía'
            : '${d.hits} de ${d.total} efectivos · ${d.totalPoints} pts',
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
      Text('Distancia (m)', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
    ]);
  }
}
