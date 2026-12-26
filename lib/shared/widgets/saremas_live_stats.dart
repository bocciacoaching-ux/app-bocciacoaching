import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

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
            title: 'saremasLiveStats.saremas'.trParams({'a': '$templateName'}),
            subtitle: hasData ? 'ep.seActualiza'.tr : 'saremasLiveStats.calificaPrimerLanzamientoPara'.tr,
            done: done,
            total: totalShots,
          ),
          const SizedBox(height: AppSpace.s12),
          KpiGrid(tiles: [
            KpiTile(
              label: 'ep.efectividad'.tr,
              value: '${(eff * 100).toStringAsFixed(0)}%',
              caption: 'saremasLiveStats.puntos'.trParams({'a': '$points', 'b': '${done * 5}'}),
              color: AppColors.primary,
              icon: Symbols.insights_rounded,
              ring: eff,
            ),
            KpiTile(
              label: 'ep.precision'.tr,
              value: '${(prec * 100).toStringAsFixed(0)}%',
              caption: 'ep.precisionSub'.tr,
              color: AppColors.chart2,
              icon: Symbols.gps_fixed_rounded,
              ring: prec,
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
              value: '$effective · ${done - effective}',
              caption: 'saremasLiveStats.fallido2Menos'.tr,
              color: AppColors.chart3,
              icon: Symbols.check_circle_rounded,
            ),
          ]),
          if (handComparison != null) ...[
            const SizedBox(height: AppSpace.s12),
            handComparison!,
          ],
          LiveSection(
            title: 'ep.ultimos'.tr,
            icon: Symbols.timeline_rounded,
            caption: 'ep.ultimosSub'.tr,
            child: hasData
                ? RecentScoresStrip(scores: [for (final t in throws) t.scoreObtained])
                : LiveEmpty('ep.sinLanzamientos'.tr),
          ),
          LiveSection(
            title: 'saremasLiveStats.porComponenteTecnico'.tr,
            icon: Symbols.category_rounded,
            caption: 'saremasLiveStats.promedioCadaComponentePrueba'.tr,
            child: hasData ? _byComponent() : LiveEmpty('saremasLiveStats.apareceCalificarLanzamientos'.tr),
          ),
          LiveSection(
            title: 'saremasLiveStats.porDiagonal'.tr,
            icon: Symbols.swap_horiz_rounded,
            caption: 'saremasLiveStats.rendimientoDiagonalRojaAzul'.tr,
            child: hasData ? _byDiagonal() : LiveEmpty('saremasLiveStats.apareceCalificarLanzamientos'.tr),
          ),
          LiveSection(
            title: 'ep.porBloque'.tr,
            icon: Symbols.show_chart_rounded,
            caption: 'saremasLiveStats.promedioCadaLanzamientosSi'.trParams({'a': '$blockSize'}),
            child: hasData ? BlockTrendChart(averages: blockAvg) : LiveEmpty('saremasLiveStats.apareceCalificarLanzamientos'.tr),
          ),
          LiveSection(
            title: 'ep.distribucion'.tr,
            icon: Symbols.stacked_bar_chart_rounded,
            caption: 'saremasLiveStats.cuantosLanzamientosHuboCada'.tr,
            child: ScoreDistributionChart(counts: dist),
          ),
          LiveSection(
            title: 'saremasLiveStats.causasFallo'.tr,
            icon: Symbols.report_gmailerrorred_rounded,
            caption: failures.isEmpty
                ? 'saremasLiveStats.registranLanzamientos2Menos'.tr
                : '${failures.length} ${failures.length == 1 ? 'lanzamiento fallido' : 'lanzamientos fallidos'}.',
            child: causeList.isEmpty
                ? LiveEmpty('saremasLiveStats.sinCausasRegistradas'.tr)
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
          caption: 'saremasLiveStats.n0Lanzamientos'.trParams({'a': '$planned'}),
        ));
        continue;
      }
      final avg = list.fold<int>(0, (a, t) => a + t.scoreObtained) / list.length;
      rows.add(LiveBarRow(
        label: c,
        fraction: avg / 5,
        value: '${avg.toStringAsFixed(1)} / 5',
        color: averageColor(avg),
        caption: 'trainingIndicators.lanzamientos'.trParams({'a': '${list.length}', 'b': '$planned'}),
      ));
    }
    return Column(children: rows);
  }

  Widget _byDiagonal() {
    Widget row(String d, Color color) {
      final list = throws.where((t) => t.diagonal == d).toList();
      final pts = list.fold<int>(0, (a, t) => a + t.scoreObtained);
      return LiveBarRow(
        label: 'saremasLiveStats.diagonal'.trParams({'a': '$d'}),
        fraction: list.isEmpty ? 0 : pts / (list.length * 5),
        value: list.isEmpty ? '—' : '${(100 * pts / (list.length * 5)).toStringAsFixed(0)}%',
        color: color,
        caption: list.isEmpty ? 'ep.sinLanzamientosDist'.tr : 'saremasLiveStats.puntos'.trParams({'a': '$pts', 'b': '${list.length * 5}'}),
      );
    }

    return Column(children: [row('Roja', _red), row('Azul', _blue)]);
  }
}
