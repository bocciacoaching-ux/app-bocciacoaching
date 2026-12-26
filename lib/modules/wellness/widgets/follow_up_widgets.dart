import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../wellness_followup.dart';
import 'readiness_style.dart';
import '../../../core/theme/app_dimens.dart';

/// Icono, color y nombre de cada bandera del seguimiento. El color nunca va
/// solo: siempre se acompaña del icono y de un texto.
class FollowUpFlagStyle {
  final IconData icon;
  final Color color;
  final Color background;
  final String name;

  const FollowUpFlagStyle._(this.icon, this.color, this.background, this.name);

  static FollowUpFlagStyle of(FollowUpFlag flag) => switch (flag) {
        FollowUpFlag.red => FollowUpFlagStyle._(Symbols.report_rounded,
            ReadinessStyle.red, AppColors.errorContainer.withAlpha(0x1A), 'fw.banderaRoja'.tr),
        FollowUpFlag.caution => FollowUpFlagStyle._(
            Symbols.warning_amber_rounded,
            AppColors.warning,
            AppColors.warningBg,
            'ih.precaucion'.tr),
        FollowUpFlag.green => FollowUpFlagStyle._(
            Symbols.self_improvement_rounded,
            ReadinessStyle.green,
            AppColors.successBg,
            'fw.rutaVerde'.tr),
        FollowUpFlag.none => FollowUpFlagStyle._(
            Symbols.info_rounded,
            AppColors.primary,
            AppColors.primary10,
            'athleteProfile.informacion'.tr),
      };
}

/// Una línea de alerta del seguimiento (icono + texto oscuro). Las banderas
/// rojas van en negrita y con el nombre de la bandera al inicio.
class FollowUpAlertLine extends StatelessWidget {
  final FollowUpAlert alert;
  const FollowUpAlertLine({super.key, required this.alert});

  @override
  Widget build(BuildContext context) {
    final style = FollowUpFlagStyle.of(alert.flag);
    final prefix = switch (alert.flag) {
      FollowUpFlag.red => 'fw.banderaRojaPref'.tr,
      FollowUpFlag.caution => 'followUp.precaucion'.tr,
      _ => '',
    };
    return Semantics(
      container: true,
      label: alert.note == null
          ? '$prefix${alert.text}'
          : 'followUp.notaAtleta'.trParams({'a': '$prefix', 'b': '${alert.text}', 'c': '${alert.note}'}),
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: AppSpace.s6),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
        decoration: BoxDecoration(
          color: style.background,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: alert.flag == FollowUpFlag.red
              ? Border.all(color: style.color)
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(style.icon, size: 18, color: style.color),
            const SizedBox(width: AppSpace.s6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      if (prefix.isNotEmpty)
                        TextSpan(
                            text: prefix,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: alert.text),
                    ]),
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      height: 18 / 13,
                      color: AppColors.textPrimary,
                      fontWeight: alert.flag == FollowUpFlag.red
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                  if (alert.note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s2),
                      child: Text(
                        '«${alert.note}»',
                        style: TextStyle(
                          fontSize: AppType.bodySm,
                          height: 18 / 13,
                          fontStyle: FontStyle.italic,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Resumen del seguimiento para la pantalla de resultado: bandera calculada
/// y respuestas (zonas con su lado, intensidad, nota, sensación, cuándo, fatiga y
/// fuentes de tensión).
class FollowUpSummaryCard extends StatelessWidget {
  final WellnessFollowUp followUp;

  const FollowUpSummaryCard({
    super.key,
    required this.followUp,
    String? title,
  }) : _title = title;

  final String? _title;
  String get title => _title ?? 'bn.detalleTu'.tr;

  @override
  Widget build(BuildContext context) {
    final f = followUp;
    final flag = evaluatePainFlag(f);
    final rows = <(String, String)>[
      if (f.painAreas.isNotEmpty)
        ('bodyMap.zonasConDolor'.tr, painAreasText(f.painAreas)),
      if (f.painIntensity != null)
        (
          'teamOverview.intensidad'.tr,
          '${f.painIntensity}/10 · ${painIntensityLabel(f.painIntensity!)}'
        ),
      if (f.trimmedPainNote != null)
        ('followUp.dondeSienteMas'.tr, '«${f.trimmedPainNote}»'),
      if (f.painNature.isNotEmpty)
        ('followUp.sensacion'.tr, f.painNature.map((n) => n.label).join(' · ')),
      if (f.painBehavior != null) ('followUp.cuandoMolesta'.tr, f.painBehavior!.label),
      if (f.fatigueType != null) ('followUp.tipoFatiga'.tr, f.fatigueType!.label),
      if (f.stressSources.isNotEmpty)
        ('followUp.fuenteTension'.tr, f.stressSources.map((s) => s.label).join(' · ')),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                Icon(Symbols.healing_rounded,
                    size: 20, color: AppColors.primary),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: AppType.bodyLg, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          if (flag != FollowUpFlag.none) ...[
            const SizedBox(height: AppSpace.s8),
            _FlagBanner(flag: flag),
          ],
          const SizedBox(height: AppSpace.s4),
          for (final (label, value) in rows)
            Semantics(
              label: '$label: $value',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.s8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                    Text(value,
                        style: const TextStyle(
                            fontSize: AppType.body, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FlagBanner extends StatelessWidget {
  final FollowUpFlag flag;
  const _FlagBanner({required this.flag});

  @override
  Widget build(BuildContext context) {
    final style = FollowUpFlagStyle.of(flag);
    final message = painFlagMessage(flag);
    return Semantics(
      container: true,
      liveRegion: flag == FollowUpFlag.red,
      label: message,
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: style.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: style.color, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(style.icon, color: style.color, size: 24),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: AppType.body,
                  height: 20 / 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
