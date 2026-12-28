import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';
import 'saremas_level_animation.dart';

/// Un puntaje interno (0-5) visto como porcentaje, y al revés: 75 % = 3,75.
int saremasPercent(double score) => (score / 5 * 100).round();
double saremasScore(num percent) => percent.round() / 20;

/// Calificación de un componente con un control de 0 a 100 %.
class SaremasScoreSlider extends StatelessWidget {
  final String component;

  /// Significado de los 6 niveles (0 a 5) del componente, para el tutorial.
  final List<String> rubric;

  /// Puntaje de 0 a 5; null = sin calificar.
  final double? value;
  final ValueChanged<double> onChanged;

  const SaremasScoreSlider({
    super.key,
    required this.component,
    required this.rubric,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final v = value;
    final color = v == null ? AppColors.iconMuted : saremasLevelColor(v.round());
    void set(double percent) => onChanged(saremasScore(percent));

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('sx.calificacion'.tr,
                style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ),
          TextButton.icon(
            onPressed: () => showSaremasTutorial(context, component: component, rubric: rubric),
            icon: const Icon(Symbols.play_circle_rounded, size: 20),
            label: Text('sx.tutorial'.tr),
          ),
        ]),
        Text(
          v == null ? '—' : '${saremasPercent(v)}%',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 44, height: 1.2, fontWeight: FontWeight.w800, color: color),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 8,
            activeTrackColor: color,
            thumbColor: color,
            overlayColor: color.withValues(alpha: 0.15),
            inactiveTrackColor: AppColors.surfaceVariant,
            tickMarkShape: SliderTickMarkShape.noTickMark,
            // El riel llega hasta los bordes de los rótulos.
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
          ),
          child: Slider(
            max: 100,
            divisions: 100,
            value: v == null ? 0 : saremasPercent(v).toDouble(),
            onChanged: set,
            // Al tocar el 0 sin haber calificado el valor no cambia, y onChanged no avisa.
            onChangeEnd: set,
            semanticFormatterCallback: (p) => '${p.round()}%',
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var p = 0; p <= 100; p += 20)
            SizedBox(
              width: 44,
              height: 44,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => set(p.toDouble()),
                child: Center(
                  child: Text('$p%',
                      style: TextStyle(
                          fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// Cómo se califica un componente. Por ahora explica los niveles con texto; aquí
/// irá el tutorial propio (video, imágenes o pasos) de cada componente.
Future<void> showSaremasTutorial(
  BuildContext context, {
  required String component,
  required List<String> rubric,
}) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: Text('sx.tutorialTitulo'.trParams({'c': component}),
            style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var level = 0; level < rubric.length; level++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 48,
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: saremasLevelColor(level),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text('${level * 20}%',
                          style: const TextStyle(
                              fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.white)),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Text(rubric[level],
                          style: TextStyle(fontSize: AppType.body, height: 1.4, color: AppColors.textPrimary)),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
        actions: [
          AppButton.primary(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('comun.cerrar'.tr),
          ),
        ],
      ),
    );
