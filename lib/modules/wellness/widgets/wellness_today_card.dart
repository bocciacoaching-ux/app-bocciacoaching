import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../../../data/providers/wellness_provider.dart';
import '../wellness_gate.dart';
import '../wellness_navigation.dart';
import 'athlete_readiness_view.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
          Symbols.assignment_rounded,
          'wellnessToday.aunNoRespondesTu'.tr,
          'wt.responder'.tr,
        ),
      WellnessGateStatus.error => (
          Symbols.cloud_off_rounded,
          provider.errorMessage ?? 'wellnessToday.noPudimosCargarTu'.tr,
          'ic.reintentar'.tr,
        ),
      _ => (Symbols.favorite_rounded, 'wellnessToday.cargandoTuDisponibilidad'.tr, null),
    };

    return _CardFrame(
      color: AppColors.primary,
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 28),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: AppType.body))),
          if (action != null)
            AppButton.primary(onPressed: () async {
                if (provider.gateStatus == WellnessGateStatus.mustComplete) {
                  WellnessNavigation.openMandatoryQuestionnaire();
                  return;
                }
                await provider.checkToday(force: true);
                if (!context.mounted) return;
                WellnessGate.enforce(context);
              }, child: Text(action)),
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
    // Mismo estado que la pantalla de resultado (sin puntaje para el atleta;
    // «Hoy no entrenes» si el semáforo está en rojo o hay bandera roja).
    final st = AthleteDayStatus.of(assessment);
    final athleteId = assessment.athleteId;

    return _CardFrame(
      color: st.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: 'wellnessToday.tuDisponibilidadHoyToca'.trParams({'a': '${st.headline}'}),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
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
                          color: st.color, shape: BoxShape.circle),
                      child: Icon(st.icon,
                          color: st.blocked ? Colors.white : st.onColor,
                          size: 30),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('wellnessToday.tuDisponibilidadHoy'.tr,
                              style: TextStyle(
                                  fontSize: AppType.label,
                                  color: AppColors.textSecondary)),
                          Text(st.headline,
                              style: TextStyle(
                                  fontSize: AppType.bodyLg,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textStrong)),
                          if (st.blocked)
                            Text(st.message,
                                style: TextStyle(
                                    fontSize: AppType.body,
                                    color: AppColors.textPrimary)),
                        ],
                      ),
                    ),
                    Icon(Symbols.chevron_right_rounded,
                        color: AppColors.iconMuted),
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
              icon: const Icon(Symbols.show_chart_rounded, size: 18),
              label: Text('mi.verHistorial'.tr),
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
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s6),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
