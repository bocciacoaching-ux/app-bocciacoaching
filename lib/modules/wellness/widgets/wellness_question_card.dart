import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import 'readiness_style.dart';
import '../../../core/theme/app_dimens.dart';

/// Un item del cuestionario con el diseño de Figma "Escala": dimensión,
/// barra de calor (rojo → naranja → verde) con un selector de 5 posiciones,
/// caritas y las etiquetas de los extremos.
///
/// Como las etiquetas de cada valor son importantes, debajo de la barra se
/// muestra la opción elegida (p. ej. «Fresco · 4 de 5»).
///
/// Accesibilidad: el área táctil de la barra mide 48 px de alto; se puede
/// tocar cualquier punto o arrastrar, y con lector de pantalla se expone
/// como un control deslizante con su valor y acciones de subir/bajar.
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

  String _labelFor(int v) {
    final i = v - minScore;
    return (i >= 0 && i < question.options.length) ? question.options[i] : '$v';
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final hasError = errors.isNotEmpty;
    final options = question.options;
    final minLabel = options.isNotEmpty ? options.first : '';
    final maxLabel = options.isNotEmpty ? options.last : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: hasError ? AppColors.error : AppColors.border,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              question.dimension,
              style: TextStyle(
                fontSize: AppType.titleSm,
                height: 20 / 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textStrong,
              ),
            ),
          ),
          // 12 px entre título y barra; la barra lleva su propio margen
          // vertical para un área táctil de 44 px.
          _HeatSlider(
            label: question.dimension,
            value: value,
            min: minScore,
            max: maxScore,
            enabled: enabled,
            reduceMotion: reduceMotion,
            valueLabel: value == null
                ? 'ic.sinResponder'.tr
                : 'athleteReadiness.de2'.trParams({'a': '${_labelFor(value!)}', 'b': '$value', 'c': '$maxScore'}),
            onChanged: onChanged,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(Symbols.sentiment_dissatisfied_rounded,
                  size: 20, color: AppColors.readinessRed),
              Icon(Symbols.sentiment_satisfied_rounded,
                  size: 20, color: AppColors.readinessAmber),
              Icon(Symbols.sentiment_very_satisfied_rounded,
                  size: 20, color: AppColors.readinessGreen),
            ],
          ),
          const SizedBox(height: AppSpace.s4),
          ExcludeSemantics(
            child: Row(
              children: [
                Expanded(child: _EdgeLabel(minLabel)),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                    child: _EdgeLabel(maxLabel, align: TextAlign.right)),
              ],
            ),
          ),
          // Respuesta elegida en texto (no solo color ni posición): las
          // etiquetas intermedias no se ven en la barra.
          AnimatedSwitcher(
            duration:
                reduceMotion ? Duration.zero : const Duration(milliseconds: 150),
            child: Padding(
              key: ValueKey(value),
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: ExcludeSemantics(
                child: value == null
                    ? Text(
                        'wellnessQuestion.tocaDeslizaBarraPara'.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: ReadinessStyle.forScore(value!,
                                  min: minScore, max: maxScore),
                            ),
                          ),
                          const SizedBox(width: AppSpace.s6),
                          Flexible(
                            child: Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: _labelFor(value!),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                TextSpan(text: 'wellnessQuestion.de'.trParams({'a': '$value', 'b': '$maxScore'})),
                              ]),
                              style: TextStyle(
                                  fontSize: AppType.bodySm, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (hasError)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.s6),
                child: Text(
                  errors.join('\n'),
                  style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EdgeLabel extends StatelessWidget {
  final String text;
  final TextAlign align;
  const _EdgeLabel(this.text, {this.align = TextAlign.left});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: align,
      style: TextStyle(
        fontSize: AppType.caption,
        height: 16 / 11,
        color: AppColors.textStrong,
      ),
    );
  }
}

/// Barra de calor de 9 px con selector circular de 20 px que se ajusta a
/// valores enteros entre [min] y [max].
class _HeatSlider extends StatelessWidget {
  final String label;
  final int? value;
  final int min;
  final int max;
  final bool enabled;
  final String valueLabel;
  final bool reduceMotion;
  final ValueChanged<int> onChanged;

  const _HeatSlider({
    required this.reduceMotion,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
    required this.valueLabel,
    required this.onChanged,
  });

  static const double _barHeight = 9;
  static const double _thumb = 20;
  static const double _touchHeight = 48;

  int _valueAt(double dx, double width) {
    final steps = max - min;
    final usable = (width - _thumb).clamp(1.0, double.infinity);
    final t = ((dx - _thumb / 2) / usable).clamp(0.0, 1.0);
    return min + (t * steps).round();
  }

  void _set(int v) {
    if (!enabled) return;
    final clamped = v.clamp(min, max);
    if (clamped != value) {
      HapticFeedback.selectionClick();
      onChanged(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = value;
    return Semantics(
      slider: true,
      enabled: enabled,
      label: label,
      value: valueLabel,
      // Las acciones subir/bajar solo existen cuando hay un valor al que ir
      // (Flutter exige increasedValue/decreasedValue junto a cada acción).
      increasedValue: current == null
          ? 'athleteReadiness.de'.trParams({'a': '$min', 'b': '$max'})
          : (current < max ? 'athleteReadiness.de'.trParams({'a': '${current + 1}', 'b': '$max'}) : null),
      decreasedValue:
          current != null && current > min ? 'athleteReadiness.de'.trParams({'a': '${current - 1}', 'b': '$max'}) : null,
      onIncrease: enabled && (current == null || current < max)
          ? () => _set(current == null ? min : current + 1)
          : null,
      onDecrease: enabled && current != null && current > min
          ? () => _set(current - 1)
          : null,
      child: LayoutBuilder(
        builder: (context, c) {
          final width = c.maxWidth;
          final steps = (max - min).clamp(1, 100);
          final t = current == null ? 0.0 : (current - min) / steps;
          final thumbLeft = t * (width - _thumb);
          final thumbBorder = current == null
              ? AppColors.textPrimary
              : ReadinessStyle.forScore(current, min: min, max: max);

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _set(_valueAt(d.localPosition.dx, width)),
            onHorizontalDragStart: (d) =>
                _set(_valueAt(d.localPosition.dx, width)),
            onHorizontalDragUpdate: (d) =>
                _set(_valueAt(d.localPosition.dx, width)),
            child: SizedBox(
              height: _touchHeight,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: SizedBox(
                      width: double.infinity,
                      height: _barHeight,
                      // Rojo · degradado · naranja · degradado · verde
                      // (5 tramos iguales, como el componente de Figma).
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.readinessRed,
                              AppColors.readinessRed,
                              AppColors.readinessAmber,
                              AppColors.readinessAmber,
                              AppColors.readinessGreen,
                              AppColors.readinessGreen,
                            ],
                            stops: [0, 0.2, 0.4, 0.6, 0.8, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 120),
                    curve: Curves.easeOut,
                    left: thumbLeft,
                    child: Container(
                      width: _thumb,
                      height: _thumb,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: thumbBorder, width: 1.5),
                        boxShadow: AppShadow.sm,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

}
