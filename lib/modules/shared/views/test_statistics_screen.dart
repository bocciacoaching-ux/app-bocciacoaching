import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
class TestStatisticsScreen extends StatefulWidget {
  final String evaluationType;
  final List<String> athletes;
  final Map<String, List<Map<String, dynamic>>> results;

  const TestStatisticsScreen({
    super.key,
    required this.evaluationType,
    required this.athletes,
    required this.results,
  });

  @override
  State<TestStatisticsScreen> createState() => _TestStatisticsScreenState();
}

class _TestStatisticsScreenState extends State<TestStatisticsScreen> {
  String _getEvaluationTitle() {
    return widget.evaluationType == 'strength'
        ? 'Estadísticas - Prueba de Fuerza'
        : 'Estadísticas - Prueba de Dirección';
  }

  double? _getAverageForAthlete(String athlete, String distance) {
    final athleteResults = widget.results[athlete] ?? [];
    if (athleteResults.isEmpty) return null;

    final values = athleteResults
        .where((result) => result[distance]?.isNotEmpty ?? false)
        .map((result) => double.tryParse(result[distance] as String) ?? 0)
        .toList();

    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      appBar: AppBar(
        title: Text(_getEvaluationTitle()),
        backgroundColor: AppColors.primaryFill,
        foregroundColor: AppColors.white,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s24, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Resultados y Análisis',
              style: TextStyle(
                fontSize: AppType.headline,
                fontWeight: FontWeight.bold,
                color: AppColors.textStrong,
              ),
            ),
            const SizedBox(height: AppSpace.s24),
            // Athletes results
            ...widget.athletes.map((athlete) {
              final athleteResults = widget.results[athlete] ?? [];
              return _buildAthleteCard(athlete, athleteResults);
            }),
            const SizedBox(height: AppSpace.s24),
            // Summary
            _buildSummaryCard(),
            const SizedBox(height: AppSpace.s24),
            // Action buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.surfaceVariant,
                      foregroundColor: AppColors.textStrong,
                    ),
                    child: const Text('Volver'),
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // Exportar o guardar resultados
                      ScaffoldMessenger.of(context).showSnackBar(
                        AppNotice.snackBar('Resultados guardados correctamente', type: NoticeType.success),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryFill,
                    ),
                    child: const Text(
                      'Guardar',
                      style: TextStyle(color: AppColors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildAthleteCard(
    String athlete,
    List<Map<String, dynamic>> results,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            athlete,
            style: TextStyle(
              fontSize: AppType.bodyLg,
              fontWeight: FontWeight.bold,
                color: AppColors.textStrong,
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          if (results.isEmpty)
            Text(
              'Sin resultados registrados',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: AppType.bodySm,
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildResultRow('Distancia Corta', _getAverageForAthlete(athlete, 'corta')),
                const SizedBox(height: AppSpace.s8),
                _buildResultRow('Distancia Media', _getAverageForAthlete(athlete, 'media')),
                const SizedBox(height: AppSpace.s8),
                _buildResultRow('Distancia Larga', _getAverageForAthlete(athlete, 'larga')),
                const SizedBox(height: AppSpace.s12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Total de pruebas: ${results.length}',
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildResultRow(String label, double? value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.bodySm,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value != null ? '${value.toStringAsFixed(2)} m' : 'Sin datos',
          style: TextStyle(
            fontSize: AppType.bodySm,
            fontWeight: FontWeight.w600,
            color: value != null ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resumen',
            style: TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          Text(
            'Atletas evaluados: ${widget.athletes.length}',
            style: TextStyle(
              fontSize: AppType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Total de pruebas: ${widget.results.values.fold(0, (sum, list) => sum + list.length)}',
            style: TextStyle(
              fontSize: AppType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Tipo de evaluación: ${widget.evaluationType == 'strength' ? 'Prueba de Fuerza' : 'Prueba de Dirección'}',
            style: TextStyle(
              fontSize: AppType.bodySm,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
