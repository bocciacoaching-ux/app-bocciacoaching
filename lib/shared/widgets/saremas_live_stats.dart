import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/saremas_plan.dart';
import '../../data/models/saremas_throw.dart';
import 'charts/live_stats_widgets.dart';
import '../../core/theme/app_dimens.dart';

/// Estadísticas EN VIVO de la evaluación SAREMAS+: se actualizan con cada
/// lanzamiento calificado.
class SaremasLiveStats extends StatelessWidget {
  final List<SaremasThrow> throws;
  final SaremasPlan plan;
  final String templateName;

  /// Lanzamientos totales (el doble con ambas manos).
  final int totalShots;
  final int blockSize;

  /// Comparación derecha / izquierda (evaluación con ambas manos).
  final Widget? handComparison;

  const SaremasLiveStats({
    super.key,
    required this.throws,
    required this.plan,
    required this.templateName,
    required this.totalShots,
    this.blockSize = 7,
    this.handComparison,
  });

  static Color get _red => AppColors.teamRed;
  static Color get _blue => AppColors.teamBlue;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final done = throws.length;
    final points = throws.fold<int>(0, (a, t) => a + t.scoreObtained);
    final effective = throws.where((t) => t.scoreObtained >= 3).length;
    final eff = done == 0 ? 0.0 : points / (done * 5);
    final prec = done == 0 ? 0.0 : effective / done;
    final avg = done == 0 ? 0.0 : points / done;
    final hasData = done > 0;

    // Distribución 0-5
    final dist = List.filled(6, 0);
    for (final t in throws) {
      dist[t.scoreObtained.clamp(0, 5).toInt()]++;
    }

    // Por bloque de [blockSize] lanzamientos de la prueba
    final nBlocks = (plan.length + blockSize - 1) ~/ blockSize;
    final blockAvg = <double?>[
      for (var b = 0; b < nBlocks; b++)
        () {
          final list = throws.where((t) => (t.throwNumber - 1) ~/ blockSize == b).toList();
          return list.isEmpty ? null : list.fold<int>(0, (a, t) => a + t.scoreObtained) / list.length;
        }(),
    ];

    // Causas de fallo
    final failures = throws.where((t) => t.scoreObtained <= 2).toList();
    final causes = <String, int>{};
    for (final t in throws) {
      for (final tag in t.failureTags) {
        causes[tag] = (causes[tag] ?? 0) + 1;
      }
    }
    final causeList = causes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      color: AppColors.background,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16 + topPadding, AppSpace.s16, AppSpace.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LiveStatsHeader(
            title: 'SAREMAS+ · $templateName',
            subtitle: hasData ? 'Se actualiza con cada lanzamiento' : 'Califica el primer lanzamiento para ver datos',
            done: done,
            total: totalShots,
          ),
          const SizedBox(height: AppSpace.s12),
          KpiGrid(tiles: [
            KpiTile(
              label: 'Efectividad',
              value: '${(eff * 100).toStringAsFixed(0)}%',
              caption: '$points de ${done * 5} puntos',
              color: AppColors.primary,
              icon: Icons.insights_rounded,
              ring: eff,
            ),
            KpiTile(
              label: 'Precisión',
              value: '${(prec * 100).toStringAsFixed(0)}%',
              caption: 'Lanzamientos de 3 o más',
              color: AppColors.chart2,
              icon: Icons.gps_fixed_rounded,
              ring: prec,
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
              value: '$effective · ${done - effective}',
              caption: 'Fallido = 2 o menos',
              color: AppColors.chart3,
              icon: Icons.check_circle_outline_rounded,
            ),
          ]),
          if (handComparison != null) ...[
            const SizedBox(height: AppSpace.s12),
            handComparison!,
          ],
          LiveSection(
            title: 'Últimos lanzamientos',
            icon: Icons.timeline_rounded,
            caption: 'Puntaje de los 12 más recientes (el último a la derecha).',
            child: hasData
                ? RecentScoresStrip(scores: [for (final t in throws) t.scoreObtained])
                : const LiveEmpty('Aún no hay lanzamientos.'),
          ),
          LiveSection(
            title: 'Por componente técnico',
            icon: Icons.category_outlined,
            caption: 'Promedio de cada componente de la prueba (de 0 a 5).',
            child: hasData ? _byComponent() : const LiveEmpty('Aparece al calificar lanzamientos.'),
          ),
          LiveSection(
            title: 'Por diagonal',
            icon: Icons.swap_horiz_rounded,
            caption: 'Rendimiento en la diagonal roja y en la azul.',
            child: hasData ? _byDiagonal() : const LiveEmpty('Aparece al calificar lanzamientos.'),
          ),
          LiveSection(
            title: 'Rendimiento por bloque',
            icon: Icons.show_chart_rounded,
            caption: 'Promedio cada $blockSize lanzamientos: si baja al final puede ser fatiga.',
            child: hasData ? BlockTrendChart(averages: blockAvg) : const LiveEmpty('Aparece al calificar lanzamientos.'),
          ),
          LiveSection(
            title: 'Distribución de puntajes',
            icon: Icons.stacked_bar_chart_rounded,
            caption: 'Cuántos lanzamientos hubo de cada nivel.',
            child: ScoreDistributionChart(counts: dist),
          ),
          LiveSection(
            title: 'Causas de fallo',
            icon: Icons.report_gmailerrorred_rounded,
            caption: failures.isEmpty
                ? 'Se registran en los lanzamientos de 2 o menos.'
                : '${failures.length} ${failures.length == 1 ? 'lanzamiento fallido' : 'lanzamientos fallidos'}.',
            child: causeList.isEmpty
                ? const LiveEmpty('Sin causas registradas.')
                : Column(children: [
                    for (final c in causeList)
                      LiveBarRow(
                        label: c.key,
                        fraction: c.value / (failures.isEmpty ? c.value : failures.length),
                        value: '${c.value}',
                        color: AppColors.chart4,
                      ),
                  ]),
          ),
        ]),
      ),
    );
  }

  Widget _byComponent() {
    final rows = <Widget>[];
    for (final c in plan.components) {
      final list = throws.where((t) => t.technicalComponent == c).toList();
      final planned = plan.items.where((i) => i.component == c).length;
      if (list.isEmpty) {
        rows.add(LiveBarRow(
          label: c,
          fraction: 0,
          value: '—',
          color: AppColors.iconMuted,
          caption: '0 de $planned lanzamientos',
        ));
        continue;
      }
      final avg = list.fold<int>(0, (a, t) => a + t.scoreObtained) / list.length;
      rows.add(LiveBarRow(
        label: c,
        fraction: avg / 5,
        value: '${avg.toStringAsFixed(1)} / 5',
        color: averageColor(avg),
        caption: '${list.length} de $planned lanzamientos',
      ));
    }
    return Column(children: rows);
  }

  Widget _byDiagonal() {
    Widget row(String d, Color color) {
      final list = throws.where((t) => t.diagonal == d).toList();
      final pts = list.fold<int>(0, (a, t) => a + t.scoreObtained);
      return LiveBarRow(
        label: 'Diagonal $d',
        fraction: list.isEmpty ? 0 : pts / (list.length * 5),
        value: list.isEmpty ? '—' : '${(100 * pts / (list.length * 5)).toStringAsFixed(0)}%',
        color: color,
        caption: list.isEmpty ? 'Sin lanzamientos todavía' : '$pts de ${list.length * 5} puntos',
      );
    }

    return Column(children: [row('Roja', _red), row('Azul', _blue)]);
  }
}
