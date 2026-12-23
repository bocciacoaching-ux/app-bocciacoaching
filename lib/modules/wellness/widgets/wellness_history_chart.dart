import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/wellness.dart';
import 'readiness_style.dart';
import '../../../core/theme/app_dimens.dart';

/// Evolucion del `totalScore` con bandas de color: rojo (5–14), amarillo
/// (15–19) y verde (20–25). Solo usa registros de la escala actual.
class WellnessHistoryChart extends StatelessWidget {
  /// Del mas reciente al mas antiguo (como llegan de la API).
  final List<WellnessAssessment> records;
  final double minY;
  final double maxY;

  const WellnessHistoryChart({
    super.key,
    required this.records,
    this.minY = 5,
    this.maxY = 25,
  });

  @override
  Widget build(BuildContext context) {
    final points = records
        .where((r) => r.hasReadiness && r.assessmentDate != null)
        .toList()
        .reversed // del mas antiguo al mas reciente
        .toList();

    if (points.length < 2) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'wellnessHistoryChart.graficaApareceraCuandoTengas'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    final last = points.last;
    final labelEvery = (points.length / 6).ceil().clamp(1, 1000);

    return Semantics(
      label: 'wellnessHistoryChart.graficaPuntajeTotalDias'.trParams({'a': '${points.length}', 'b': '${last.totalScore}', 'c': '${maxY.toInt()}'}),
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1.7,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: (points.length - 1).toDouble(),
            minY: minY,
            maxY: maxY,
            rangeAnnotations: RangeAnnotations(
              horizontalRangeAnnotations: [
                HorizontalRangeAnnotation(
                    y1: minY,
                    y2: 15,
                    color: ReadinessStyle.red.withValues(alpha: 0.08)),
                HorizontalRangeAnnotation(
                    y1: 15,
                    y2: 20,
                    color: ReadinessStyle.amber.withValues(alpha: 0.10)),
                HorizontalRangeAnnotation(
                    y1: 20,
                    y2: maxY,
                    color: ReadinessStyle.green.withValues(alpha: 0.08)),
              ],
            ),
            extraLinesData: ExtraLinesData(horizontalLines: [
              HorizontalLine(
                  y: 20,
                  color: ReadinessStyle.green.withValues(alpha: 0.6),
                  strokeWidth: 1,
                  dashArray: [6, 4]),
              HorizontalLine(
                  y: 15,
                  color: ReadinessStyle.red.withValues(alpha: 0.6),
                  strokeWidth: 1,
                  dashArray: [6, 4]),
            ]),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(
              show: true,
              border: Border(
                bottom: BorderSide(color: AppColors.border),
                left: BorderSide(color: AppColors.border),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 5,
                  reservedSize: 30,
                  getTitlesWidget: (value, meta) => Text(
                    value.toInt().toString(),
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 26,
                  getTitlesWidget: (value, meta) {
                    final i = value.toInt();
                    if (i < 0 || i >= points.length || i % labelEvery != 0) {
                      return const SizedBox.shrink();
                    }
                    final d = points[i].assessmentDate!;
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s6),
                      child: Text(
                        '${d.day}/${d.month}',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < points.length; i++)
                    FlSpot(i.toDouble(), points[i].totalScore.toDouble()),
                ],
                isCurved: false,
                color: AppColors.primary,
                barWidth: 2.5,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (spot, percent, bar, index) =>
                      FlDotCirclePainter(
                    radius: 4.5,
                    color: ReadinessStyle.of(points[index].readinessLevel)
                        .color,
                    strokeWidth: 1.5,
                    strokeColor: Colors.white,
                  ),
                ),
              ),
            ],
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                tooltipRoundedRadius: 8,
                getTooltipItems: (spots) => spots.map((s) {
                  final r = points[s.spotIndex];
                  final d = r.assessmentDate!;
                  return LineTooltipItem(
                    '${d.day}/${d.month}: ${r.totalScore}',
                    AppTextStyles.bodySmall.copyWith(
                        color: AppColors.white, fontWeight: FontWeight.w600),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
