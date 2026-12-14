import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/providers/onboarding_provider.dart';
import 'app_button.dart';

/// Acción e ícono de un paso de la configuración de la cuenta.
class SetupStepAction {
  final IconData icon;
  final VoidCallback? onTap;
  const SetupStepAction(this.icon, [this.onTap]);
}

/// Tarjeta «Tu perfil» con el progreso de configuración de la cuenta de un
/// usuario nuevo (diseño de Figma «Tu perfil»).
///
/// - El color del avance cambia con el porcentaje: amarillo, celeste,
///   turquesa y verde al completar.
/// - Al tocar el encabezado se pliega o despliega la lista de pasos.
///   (Sin flecha, como en el diseño; el lector de pantalla lo anuncia.)
/// - Al completar todos los pasos muestra la felicitación con «Cerrar» e
///   «Ir a evaluaciones».
class SetupProgressCard extends StatefulWidget {
  final List<OnboardingStep> steps;

  /// Ícono y acción por id de paso.
  final Map<String, SetupStepAction> actions;
  final VoidCallback onClose;
  final VoidCallback onGoToEvaluations;

  const SetupProgressCard({
    super.key,
    required this.steps,
    required this.actions,
    required this.onClose,
    required this.onGoToEvaluations,
  });

  @override
  State<SetupProgressCard> createState() => _SetupProgressCardState();
}

class _SetupProgressCardState extends State<SetupProgressCard> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final total = widget.steps.length;
    final done = widget.steps.where((s) => s.completed).length;
    final ratio = total == 0 ? 0.0 : done / total;
    final pct = (ratio * 100).round();
    final complete = total > 0 && done == total;

    // Amarillo → celeste → turquesa → verde según el avance.
    final (Color bar, Color chipBg, Color chipText) = complete
        ? (AppColors.success, AppColors.successBg, AppColors.success)
        : ratio < 0.5
            ? (AppColors.chart5, AppColors.chart5Bg, AppColors.chart5Text)
            : ratio < 0.75
                ? (AppColors.chart6, AppColors.chart6Bg, AppColors.chart6Text)
                : (AppColors.chart2, AppColors.chart2Bg, AppColors.chart2Text);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Text('Tu perfil',
              style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600, height: 20 / 18, color: AppColors.textStrong)),
          const SizedBox(width: AppSpace.s8),
          const Spacer(),
          Flexible(
            flex: 100,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
              decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(24)),
              child: Text('$pct% | $done/$total pasos completados',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, height: 20 / 14, color: chipText)),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.s12),
        // El porcentaje ya lo dice el chip; sin esto el encabezado se
        // anunciaba como barra de progreso en vez de botón.
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(bar),
            ),
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: AppColors.primary10, blurRadius: 2)],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (complete)
              Padding(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 0), child: header)
            else
              Semantics(
                button: true,
                expanded: _open,
                hint: _open ? 'Ocultar los pasos' : 'Ver los pasos',
                child: InkWell(
                  onTap: () => setState(() => _open = !_open),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, _open ? AppSpace.s8 : AppSpace.s16),
                    child: header,
                  ),
                ),
              ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: complete
                  ? _congrats()
                  : !_open
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
                          child: Column(children: [
                            for (var i = 0; i < widget.steps.length; i++) _step(widget.steps[i], last: i == widget.steps.length - 1),
                          ]),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(IconData icon, {required bool done}) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: done ? AppColors.successBg : AppColors.primary10,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(done ? Icons.check_circle_rounded : icon, size: 24, color: done ? AppColors.success : AppColors.primary),
      );

  Widget _step(OnboardingStep step, {required bool last}) {
    final action = widget.actions[step.id];
    final onTap = step.id == 'account' ? null : action?.onTap;
    return Semantics(
      label: step.completed ? 'Paso completado' : 'Paso pendiente',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          decoration: BoxDecoration(
            border: last ? null : Border(bottom: BorderSide(color: AppColors.primary20)),
          ),
          child: Row(children: [
            _tile(action?.icon ?? Icons.circle_outlined, done: step.completed),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(step.title,
                    style: TextStyle(
                      fontSize: AppType.bodyLg,
                      fontWeight: FontWeight.w600,
                      height: 24 / 16,
                      color: AppColors.textStrong,
                      decoration: step.completed ? TextDecoration.lineThrough : null,
                      decorationColor: AppColors.textStrong,
                    )),
                Text(step.subtitle, style: TextStyle(fontSize: AppType.body, height: 20 / 14, color: AppColors.textPrimary)),
              ]),
            ),
            if (onTap != null) ...[
              const SizedBox(width: AppSpace.s8),
              Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.primary),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _congrats() => Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: AppSpace.s8),
          _tile(Icons.check_circle_rounded, done: true),
          const SizedBox(height: AppSpace.s16),
          Text('¡Felicitaciones! Tu perfil está completo.',
              style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600, height: 20 / 18, color: AppColors.textStrong)),
          const SizedBox(height: AppSpace.s4),
          Text('Completa tus evaluaciones semanales para mejorar tu rendimiento.',
              style: TextStyle(fontSize: AppType.bodyLg, height: 24 / 16, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s24),
          Row(children: [
            Expanded(
              child: AppButton.secondary(
                size: AppButtonSize.sm,
                onPressed: widget.onClose,
                child: const Text('Cerrar'),
              ),
            ),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: AppButton.primary(
                size: AppButtonSize.sm,
                onPressed: widget.onGoToEvaluations,
                child: const Text('Ir a evaluaciones'),
              ),
            ),
          ]),
        ]),
      );
}
