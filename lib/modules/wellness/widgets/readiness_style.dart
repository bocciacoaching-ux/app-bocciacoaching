import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';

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

  static const Color green = Color(0xFF1B9337);
  static const Color amber = Color(0xFFD89A00);
  static const Color red = Color(0xFFD32F2F);

  static ReadinessStyle of(ReadinessLevel level) => switch (level) {
        ReadinessLevel.green => const ReadinessStyle._(green,
            Color(0x1A1B9337), Colors.white, Icons.check_circle_rounded,
            'Verde'),
        ReadinessLevel.yellow => const ReadinessStyle._(amber,
            Color(0x1FD89A00), Colors.black87, Icons.warning_amber_rounded,
            'Amarillo'),
        ReadinessLevel.red => const ReadinessStyle._(red, Color(0x1AD32F2F),
            Colors.white, Icons.error_rounded, 'Rojo'),
        ReadinessLevel.unknown => const ReadinessStyle._(AppColors.neutral5,
            AppColors.neutral9, Colors.white, Icons.history_rounded,
            'Sin semáforo'),
      };

  /// Color de una opcion del cuestionario: de rojo (1) a verde (max).
  static Color forScore(int value, {int min = 1, int max = 5}) {
    const scale = [
      Color(0xFFD32F2F), // rojo
      Color(0xFFEF6C00), // naranja
      Color(0xFFD89A00), // ambar
      Color(0xFF7CB342), // verde claro
      Color(0xFF1B9337), // verde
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
        : 'Escala anterior';
    final text = showScore && hasLevel
        ? '$label · ${assessment.totalScore}'
        : label;

    return Semantics(
      label: hasLevel
          ? 'Semáforo ${style.semanticLabel}, $label, '
              'puntaje ${assessment.totalScore}'
          : 'Registro anterior, escala distinta',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: hasLevel ? style.color : AppColors.neutral8,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(style.icon,
                size: 15,
                color: hasLevel ? style.onColor : AppColors.neutral4),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hasLevel ? style.onColor : AppColors.neutral4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
