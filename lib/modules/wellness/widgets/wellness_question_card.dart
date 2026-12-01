import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import 'readiness_style.dart';

/// Un item del cuestionario: dimension, pregunta y sus opciones como
/// botones grandes con etiqueta (no un slider: las etiquetas son clave).
///
/// Accesibilidad: cada opcion mide al menos 56 px de alto (objetivo tactil
/// >= 48x48), expone su etiqueta y su estado "seleccionada" a TalkBack /
/// VoiceOver y el texto se ajusta en varias lineas con letra grande.
class WellnessQuestionCard extends StatelessWidget {
  final WellnessQuestion question;
  final int index;
  final int total;
  final int? value;
  final int minScore;
  final int maxScore;
  final List<String> errors;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const WellnessQuestionCard({
    super.key,
    required this.question,
    required this.index,
    required this.total,
    required this.value,
    required this.onChanged,
    this.minScore = 1,
    this.maxScore = 5,
    this.errors = const [],
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errors.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasError ? AppColors.error : AppColors.neutral8,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              '${index + 1}/$total · ${question.dimension}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            question.question,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < question.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionButton(
                dimension: question.dimension,
                label: question.options[i],
                value: minScore + i,
                maxValue: maxScore,
                selected: value == minScore + i,
                color: ReadinessStyle.forScore(minScore + i,
                    min: minScore, max: maxScore),
                enabled: enabled,
                onTap: () => onChanged(minScore + i),
              ),
            ),
          if (hasError)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  errors.join('\n'),
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  final String dimension;
  final String label;
  final int value;
  final int maxValue;
  final bool selected;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  const _OptionButton({
    required this.dimension,
    required this.label,
    required this.value,
    required this.maxValue,
    required this.selected,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? (color.computeLuminance() > 0.45 ? Colors.black87 : Colors.white)
        : AppColors.textPrimary;

    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      enabled: enabled,
      label: '$dimension: $label, $value de $maxValue',
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: Material(
        color: selected ? color : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? color : AppColors.neutral7,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$value',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: foreground, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
