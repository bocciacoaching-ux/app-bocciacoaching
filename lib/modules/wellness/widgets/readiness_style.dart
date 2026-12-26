import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../../../core/theme/app_dimens.dart';

/// Colores e iconos del semaforo de disponibilidad.
class ReadinessStyle {
  final Color color;
  final Color background;
  final Color onColor;
  final IconData icon;

  /// Nombre accesible del nivel (para lectores de pantalla y cuando el
  /// backend no envio `feedback.status`).
  final String semanticLabel;

  const ReadinessStyle._(
    this.color,
    this.background,
    this.onColor,
    this.icon,
    this.semanticLabel,
  );

  /// Fondo sólido para poner [onColor] encima: con texto blanco usa la
  /// versión de relleno (oscura en los dos temas) para que se lea en oscuro.
  Color get fill => onColor == Colors.white ? AppColors.fillOf(color) : color;

  static Color get green => AppColors.readinessGreen;
  static Color get amber => AppColors.readinessAmber;
  static Color get red => AppColors.readinessRed;

  static ReadinessStyle of(ReadinessLevel level) => switch (level) {
        ReadinessLevel.green => ReadinessStyle._(green,
            AppColors.readinessGreen.withAlpha(0x1A), Colors.white, Symbols.check_circle_rounded,
            'rs.verde'.tr),
        ReadinessLevel.yellow => ReadinessStyle._(amber,
            AppColors.readinessAmber.withAlpha(0x1F), Colors.black87, Symbols.warning_amber_rounded,
            'rs.amarillo'.tr),
        ReadinessLevel.red => ReadinessStyle._(red, AppColors.readinessRed.withAlpha(0x1A),
            Colors.white, Symbols.error_rounded, 'rs.rojo'.tr),
        ReadinessLevel.unknown => ReadinessStyle._(AppColors.iconMuted,
            AppColors.background, Colors.white, Symbols.history_rounded,
            'ic.sinSemaforo'.tr),
      };

  /// Color de una opcion del cuestionario: de rojo (1) a verde (max).
  static Color forScore(int value, {int min = 1, int max = 5}) {
    final scale = [
      AppColors.readinessRed, // rojo
      AppColors.readinessAmber, // naranja
      AppColors.readinessAmber, // ambar
      AppColors.readinessGreen, // verde claro
      AppColors.readinessGreen, // verde
    ];
    if (max <= min) return scale.last;
    final t = ((value - min) / (max - min)).clamp(0.0, 1.0);
    return scale[(t * (scale.length - 1)).round()];
  }
}

/// Chip con el color del semaforo (o "Escala anterior" para registros
/// antiguos).
class ReadinessChip extends StatelessWidget {
  final WellnessAssessment assessment;
  final bool showScore;

  const ReadinessChip({
    super.key,
    required this.assessment,
    this.showScore = true,
  });

  @override
  Widget build(BuildContext context) {
    final hasLevel = assessment.hasReadiness;
    final style = ReadinessStyle.of(
        hasLevel ? assessment.readinessLevel : ReadinessLevel.unknown);
    final label = hasLevel
        ? (assessment.feedback?.status.isNotEmpty == true
            ? assessment.feedback!.status
            : style.semanticLabel)
        : 'rs.escalaAnterior'.tr;
    final text = showScore && hasLevel
        ? '$label · ${assessment.totalScore}'
        : label;

    return Semantics(
      label: hasLevel
          ? 'readinessStyle.semaforoPuntaje'.trParams({'a': '${style.semanticLabel}', 'b': '$label', 'c': '${assessment.totalScore}'})
          : 'readinessStyle.registroAnteriorEscalaDistinta'.tr,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
        decoration: BoxDecoration(
          color: hasLevel ? style.fill : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(style.icon,
                size: 15,
                color: hasLevel ? style.onColor : AppColors.iconMuted),
            const SizedBox(width: AppSpace.s4),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppType.label,
                  fontWeight: FontWeight.w700,
                  color: hasLevel ? style.onColor : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
