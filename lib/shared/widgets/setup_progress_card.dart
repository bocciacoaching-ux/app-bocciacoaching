import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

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
/// - El avance usa el color de la marca (verde al completar) y dice
///   «1 de 4 pasos».
/// - El primer paso pendiente se resalta con fondo suave y «Empezar».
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
    final complete = total > 0 && done == total;
    // Primer paso pendiente: se resalta como el siguiente a hacer.
    final nextId = widget.steps.where((s) => !s.completed).firstOrNull?.id;

    // Color de la marca mientras se avanza; verde al completar. (Antes el
    // amarillo de los primeros pasos se leía como una advertencia.)
    final (Color bar, Color chipBg, Color chipText) = complete
        ? (AppColors.success, AppColors.successBg, AppColors.success)
        : (AppColors.primary, AppColors.primary10, AppColors.primary);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Text('nu.tuPerfil'.tr,
              style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600, height: 20 / 18, color: AppColors.textStrong)),
          const SizedBox(width: AppSpace.s8),
          const Spacer(),
          Flexible(
            flex: 100,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
              decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(AppRadius.xl)),
              child: Text('nu.pasos'.trParams({'n': '$done', 'm': '$total'}),
                  semanticsLabel: 'nu.pasosCompletados'.trParams({'n': '$done', 'm': '$total'}),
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
            borderRadius: BorderRadius.circular(AppRadius.sm),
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
        borderRadius: BorderRadius.circular(AppRadius.sm),
        boxShadow: AppShadow.sm,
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
                hint: _open ? 'nu.ocultarPasos'.tr : 'nu.verPasos'.tr,
                child: InkWell(
                  onTap: () => setState(() => _open = !_open),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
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
                            for (var i = 0; i < widget.steps.length; i++)
                              _step(widget.steps[i],
                                  last: i == widget.steps.length - 1,
                                  next: widget.steps[i].id == nextId),
                          ]),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(IconData icon, {required bool done, bool onHighlight = false}) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          // Sobre el fondo resaltado, el ícono va en blanco/superficie.
          color: done ? AppColors.successBg : (onHighlight ? AppColors.surface : AppColors.primary10),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(done ? Symbols.check_circle_rounded : icon, size: 24, color: done ? AppColors.success : AppColors.primary),
      );

  Widget _step(OnboardingStep step, {required bool last, required bool next}) {
    final action = widget.actions[step.id];
    final onTap = step.id == 'account' ? null : action?.onTap;
    final highlight = next && onTap != null;
    final texts = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
    ]);
    final start = AppButton.primary(size: AppButtonSize.sm, onPressed: onTap, child: Text('nu.empezar'.tr));

    return Semantics(
      label: step.completed ? 'nu.pasoCompletado'.tr : (highlight ? 'nu.pasoSiguiente'.tr : 'nu.pasoPendiente'.tr),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: highlight ? AppSpace.s4 : 0),
        child: Material(
          color: highlight ? AppColors.primary10 : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: highlight
                  ? const EdgeInsets.all(AppSpace.s12)
                  : const EdgeInsets.symmetric(vertical: AppSpace.s8),
              decoration: BoxDecoration(
                border: last || highlight || next ? null : Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: LayoutBuilder(builder: (context, c) {
                // Con poco ancho, «Empezar» va debajo del texto.
                final narrow = c.maxWidth < 360;
                final row = Row(children: [
                  _tile(action?.icon ?? Symbols.circle_rounded, done: step.completed, onHighlight: highlight),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(child: texts),
                  if (highlight && !narrow) ...[const SizedBox(width: AppSpace.s12), start],
                  if (!highlight && onTap != null) ...[
                    const SizedBox(width: AppSpace.s8),
                    Icon(Symbols.chevron_right_rounded, size: 22, color: AppColors.primary),
                  ],
                ]);
                if (!(highlight && narrow)) return row;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  row,
                  const SizedBox(height: AppSpace.s12),
                  Padding(padding: const EdgeInsets.only(left: 38 + AppSpace.s12), child: Align(alignment: Alignment.centerLeft, child: start)),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _congrats() => Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: AppSpace.s8),
          _tile(Symbols.check_circle_rounded, done: true),
          const SizedBox(height: AppSpace.s16),
          Text('nu.felicitaciones'.tr,
              style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600, height: 20 / 18, color: AppColors.textStrong)),
          const SizedBox(height: AppSpace.s4),
          Text('nu.felicitacionesSub'.tr,
              style: TextStyle(fontSize: AppType.bodyLg, height: 24 / 16, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s24),
          Row(children: [
            Expanded(
              child: AppButton.secondary(
                size: AppButtonSize.sm,
                onPressed: widget.onClose,
                child: Text('comun.cerrar'.tr),
              ),
            ),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: AppButton.primary(
                size: AppButtonSize.sm,
                onPressed: widget.onGoToEvaluations,
                child: Text('ic.irEvaluaciones'.tr),
              ),
            ),
          ]),
        ]),
      );
}
