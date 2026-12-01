import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../../../data/providers/wellness_provider.dart';
import '../wellness_gate.dart';
import '../wellness_navigation.dart';
import 'readiness_style.dart';

/// Tarjeta "Tu disponibilidad hoy" del inicio del atleta.
class WellnessTodayCard extends StatefulWidget {
  const WellnessTodayCard({super.key});

  @override
  State<WellnessTodayCard> createState() => _WellnessTodayCardState();
}

class _WellnessTodayCardState extends State<WellnessTodayCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Si no hay datos de hoy, consulta (y aplica el gate si corresponde).
      if (mounted) WellnessGate.enforce(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WellnessProvider>();
    final assessment = provider.todayAssessment;

    if (assessment != null) return _Completed(assessment: assessment);

    final (icon, text, action) = switch (provider.gateStatus) {
      WellnessGateStatus.mustComplete => (
          Icons.assignment_outlined,
          'Aún no respondes tu cuestionario de hoy.',
          'Responder',
        ),
      WellnessGateStatus.error => (
          Icons.cloud_off_rounded,
          provider.errorMessage ?? 'No pudimos cargar tu estado de hoy.',
          'Reintentar',
        ),
      _ => (Icons.favorite_outline_rounded, 'Cargando tu disponibilidad…', null),
    };

    return _CardFrame(
      color: AppColors.primary,
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
          if (action != null)
            FilledButton(
              onPressed: () async {
                if (provider.gateStatus == WellnessGateStatus.mustComplete) {
                  WellnessNavigation.openMandatoryQuestionnaire();
                  return;
                }
                await provider.checkToday(force: true);
                if (!context.mounted) return;
                WellnessGate.enforce(context);
              },
              style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: AppColors.primary),
              child: Text(action),
            ),
        ],
      ),
    );
  }
}

class _Completed extends StatelessWidget {
  final WellnessAssessment assessment;
  const _Completed({required this.assessment});

  @override
  Widget build(BuildContext context) {
    final style = ReadinessStyle.of(assessment.readinessLevel);
    final feedback = assessment.feedback;
    final athleteId = assessment.athleteId;

    return _CardFrame(
      color: style.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: 'Tu disponibilidad hoy: ${feedback?.status ?? style.semanticLabel}. '
                '${feedback?.title ?? ''}. Puntaje ${assessment.totalScore}. '
                'Toca para ver el detalle.',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => WellnessNavigation.openResult(context, assessment),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: style.color, shape: BoxShape.circle),
                      child: Text('${assessment.totalScore}',
                          style: TextStyle(
                              color: style.onColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 20)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Tu disponibilidad hoy',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                          Text(feedback?.status ?? style.semanticLabel,
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: style.color)),
                          if (feedback?.title.isNotEmpty == true)
                            Text(feedback!.title,
                                style: const TextStyle(fontSize: 14)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: AppColors.neutral5),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () =>
                  WellnessNavigation.openHistory(context, athleteId: athleteId),
              icon: const Icon(Icons.show_chart_rounded, size: 18),
              label: const Text('Ver historial'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardFrame extends StatelessWidget {
  final Color color;
  final Widget child;
  const _CardFrame({required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    // Un Border con lados de distinto color no admite borderRadius: la
    // franja de color es una barra lateral dentro de un borde uniforme.
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
