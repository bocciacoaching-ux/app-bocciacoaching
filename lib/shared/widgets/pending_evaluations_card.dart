import 'package:flutter/material.dart';
import '../../data/models/assess_strength.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';

class PendingEvaluationsCard extends StatelessWidget {
  final AssessStrength evaluation;
  final VoidCallback onContinue;
  final VoidCallback onNew;

  const PendingEvaluationsCard({
    super.key,
    required this.evaluation,
    required this.onContinue,
    required this.onNew,
  });

  @override
  Widget build(BuildContext context) {
    double progress = evaluation.completedThrows / evaluation.totalShots;

    return Card(
      elevation: AppElevation.md,
      margin: const EdgeInsets.all(AppSpace.s16),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Evaluación Activa Encontrada',
              style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpace.s8),
            Text('Atletas: ${evaluation.athletes.map((a) => a.name).join(", ")}'),
            const SizedBox(height: AppSpace.s12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Progreso: ${evaluation.completedThrows} / ${evaluation.totalShots}'),
                Text('${(progress * 100).toStringAsFixed(0)}%'),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
            ),
            const SizedBox(height: AppSpace.s16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onNew,
                  child: Text('NUEVA EVALUACIÓN', style: TextStyle(color: AppColors.error)),
                ),
                const SizedBox(width: AppSpace.s8),
                AppButton.primary(onPressed: onContinue, expand: true, child: const Text('CONTINUAR')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
