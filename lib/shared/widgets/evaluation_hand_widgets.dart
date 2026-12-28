import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/evaluation_hands.dart';
import '../../data/models/statistics.dart';
import '../../core/theme/app_dimens.dart';

Color get _rightColor => AppColors.primary;
Color get _leftColor => AppColors.chart4;

Color handColor(String? hand) => hand == EvaluationHandSetup.left ? _leftColor : _rightColor;

/// Selector de la mano de la evaluación: derecha, izquierda o ambas (simultánea).
class EvaluationHandSelector extends StatelessWidget {
  final EvaluationHandSetup value;
  final ValueChanged<EvaluationHandSetup> onChanged;

  /// Zonas (lanzamientos) de la prueba con una mano: 36 en fuerza/dirección, 28 en SAREMAS+.
  final int zones;
  final bool enabled;

  /// SAREMAS+: «Ambas» no duplica la prueba; la mano se elige en cada lanzamiento.
  final bool choosePerThrow;

  const EvaluationHandSelector({
    super.key,
    required this.value,
    required this.onChanged,
    required this.zones,
    this.enabled = true,
    this.choosePerThrow = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget option(EvaluationHandSetup setup, IconData icon, String title, [String? subtitle]) {
      final selected = value == setup;
      final color = setup.usesBothHands ? AppColors.chart2 : handColor(setup.hand);
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: enabled ? () => onChanged(setup) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s12, horizontal: AppSpace.s8),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.12) : AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: selected ? color : AppColors.border, width: selected ? 2 : 1),
            ),
            child: Column(children: [
              Icon(icon, color: selected ? color : AppColors.iconMuted),
              const SizedBox(height: AppSpace.s6),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : AppColors.textPrimary)),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpace.s2),
                Text(subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ],
            ]),
          ),
        ),
      );
    }

    final single = choosePerThrow ? null : 'eh.lanz'.trParams({'n': '$zones'});
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(choosePerThrow ? 'eh.manoDefecto'.tr : 'eh.mano'.tr,
          style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
      const SizedBox(height: AppSpace.s8),
      Row(children: [
        option(EvaluationHandSetup.rightOnly, Symbols.back_hand_rounded, 'eh.derecha'.tr, single),
        const SizedBox(width: AppSpace.s8),
        option(EvaluationHandSetup.leftOnly, Symbols.front_hand_rounded, 'eh.izquierda'.tr, single),
        const SizedBox(width: AppSpace.s8),
        if (choosePerThrow)
          option(EvaluationHandSetup.bothPerThrow, Symbols.sign_language_rounded, 'eh.ambas'.tr)
        else
          option(EvaluationHandSetup.bothHands, Symbols.sign_language_rounded, 'eh.ambas'.tr, 'eh.lanz'.trParams({'n': '${zones * 2}'})),
      ]),
      if (choosePerThrow) ...[
        const SizedBox(height: AppSpace.s8),
        Text(
          (value.choosesHand
                  ? 'eh.ayudaElegir'
                  : value.hand == EvaluationHandSetup.left
                      ? 'eh.ayudaIzquierda'
                      : 'eh.ayudaDerecha')
              .trParams({'n': '$zones'}),
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
        ),
      ],
      if (value.isBoth) ...[
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Symbols.info_rounded, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                'eh.simultanea'.trParams({'total': '${zones * 2}', 'n': '$zones'}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.primary, height: 1.35),
              ),
            ),
          ]),
        ),
      ],
    ]);
  }
}

/// Pregunta con qué mano se hace el lanzamiento actual (SAREMAS+ con ambas manos).
class ThrowHandPicker extends StatelessWidget {
  final String? value;
  final ValueChanged<String> onChanged;

  /// Lanzamientos ya calificados con cada mano.
  final int rightThrows;
  final int leftThrows;

  const ThrowHandPicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.rightThrows,
    required this.leftThrows,
  });

  @override
  Widget build(BuildContext context) {
    Widget option(String hand, IconData icon) {
      final selected = value == hand;
      final color = handColor(hand);
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => onChanged(hand),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.all(AppSpace.s8),
              decoration: BoxDecoration(
                color: selected ? color.withValues(alpha: 0.12) : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: selected ? color : AppColors.border, width: 2),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 22, color: selected ? color : AppColors.iconMuted),
                const SizedBox(width: AppSpace.s6),
                Flexible(
                  child: Text(EvaluationHandSetup.shortHand(hand),
                      style: TextStyle(
                          fontSize: AppType.bodyLg,
                          fontWeight: FontWeight.w700,
                          color: selected ? color : AppColors.textPrimary)),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: value == null ? AppColors.chart2 : AppColors.border, width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('eh.conQueMano'.tr,
            style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          option(EvaluationHandSetup.left, Symbols.front_hand_rounded),
          const SizedBox(width: AppSpace.s8),
          option(EvaluationHandSetup.right, Symbols.back_hand_rounded),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text('eh.vanPorMano'.trParams({'der': '$rightThrows', 'izq': '$leftThrows'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      ]),
    );
  }
}

/// Indicador grande de la mano con la que se debe lanzar ahora.
class CurrentHandBanner extends StatelessWidget {
  final EvaluationHandSetup setup;
  final String? hand;

  /// Zona actual (1..zones) y total de zonas.
  final int zone;
  final int zones;

  const CurrentHandBanner({
    super.key,
    required this.setup,
    required this.hand,
    required this.zone,
    required this.zones,
  });

  @override
  Widget build(BuildContext context) {
    if (!setup.isBoth && hand == null) return const SizedBox.shrink();
    final color = handColor(hand);
    final isLeft = hand == EvaluationHandSetup.left;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(children: [
        Icon(isLeft ? Symbols.front_hand_rounded : Symbols.back_hand_rounded, color: color, size: 26),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(EvaluationHandSetup.handLabel(hand).toUpperCase(),
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w900, color: color, letterSpacing: 0.5)),
            Text(
              setup.isBoth
                  ? 'eh.zonaDe'.trParams({
                      'n': '$zone',
                      'm': '$zones',
                      'lanz': isLeft ? 'eh.segundo'.tr : 'eh.primero'.tr,
                    })
                  : 'eh.todaConEsta'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        if (setup.isBoth)
          Row(mainAxisSize: MainAxisSize.min, children: [
            _Dot(active: !isLeft, color: _rightColor, label: 'D'),
            const SizedBox(width: AppSpace.s4),
            _Dot(active: isLeft, color: _leftColor, label: 'I'),
          ]),
      ]),
    );
  }
}

class _Dot extends StatelessWidget {
  final bool active;
  final Color color;
  final String label;
  const _Dot({required this.active, required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? color : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: color),
        ),
        child: Text(label,
            style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold, color: active ? Colors.white : color)),
      );
}

/// Fila de la comparación entre manos (valores en %).
class HandComparisonRow {
  final String label;
  final double? right;
  final double? left;
  const HandComparisonRow(this.label, this.right, this.left);
}

/// Filas de comparación a partir de las estadísticas de cada mano (fuerza / dirección).
List<HandComparisonRow> handRowsFromStats(Statistics? right, Statistics? left) => [
      HandComparisonRow('ep.efectividad'.tr, right?.generalEffectiveness, left?.generalEffectiveness),
      HandComparisonRow('ep.precision'.tr, right?.precision, left?.precision),
      HandComparisonRow('eh.corta'.tr, _dist(right?.shortStats), _dist(left?.shortStats)),
      HandComparisonRow('eh.media'.tr, _dist(right?.mediumStats), _dist(left?.mediumStats)),
      HandComparisonRow('eh.larga'.tr, _dist(right?.longStats), _dist(left?.longStats)),
    ];

/// Nombre de la franja de distancia ('Corta' / 'Media' / 'Larga', como la
/// calculan los proveedores) en el idioma de la app.
String distanceLabel(String label) => switch (label) {
      'Corta' => 'eh.corta'.tr,
      'Media' => 'eh.media'.tr,
      'Larga' => 'eh.larga'.tr,
      _ => label,
    };

double? _dist(DistanceStats? d) => d == null || d.total == 0 ? null : d.effectiveness;

/// Comparación derecha vs. izquierda (evaluación simultánea).
class HandComparisonCard extends StatelessWidget {
  final List<HandComparisonRow> rows;
  final int rightThrows;
  final int leftThrows;
  final String? title;

  const HandComparisonCard({
    super.key,
    required this.rows,
    this.rightThrows = 0,
    this.leftThrows = 0,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    final main = rows.isEmpty ? null : rows.first;
    String? verdict;
    if (main != null && main.right != null && main.left != null) {
      final diff = (main.right! - main.left!);
      if (diff.abs() < 3) {
        verdict = 'eh.parejo'.tr;
      } else {
        verdict = (diff > 0 ? 'eh.mejorDerecha' : 'eh.mejorIzquierda').trParams({
          'n': diff.abs().toStringAsFixed(1),
          'medida': main.label.toLowerCase(),
        });
      }
    }
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Symbols.sign_language_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(title ?? 'eh.comparacion'.tr, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          const Expanded(child: SizedBox()),
          _legend('eh.derecha'.tr, _rightColor, rightThrows),
          const SizedBox(width: AppSpace.s12),
          _legend('eh.izquierda'.tr, _leftColor, leftThrows),
        ]),
        const SizedBox(height: AppSpace.s6),
        for (final r in rows) _row(r),
        if (verdict != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text(verdict, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }

  Widget _legend(String text, Color color, int throws) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.s4),
        Text(throws > 0 ? '$text ($throws)' : text, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      ]);

  Widget _row(HandComparisonRow r) {
    Widget bar(double? v, Color color) => Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: v == null ? 0 : (v / 100).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: AppColors.surfaceVariant,
                color: color,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(v == null ? '—' : '${v.toStringAsFixed(1)}%',
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: color)),
          ),
        ]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(
          width: 82,
          child: Text(r.label, style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Column(children: [
            bar(r.right, _rightColor),
            const SizedBox(height: AppSpace.s4),
            bar(r.left, _leftColor),
          ]),
        ),
      ]),
    );
  }
}
