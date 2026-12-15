import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../coach/widgets/coach_dashboard_widgets.dart';
import '../../coach/widgets/macrocycle_style.dart';

/// Siguiente paso sugerido a un usuario nuevo.
class NewUserNextStep {
  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onPressed;
  const NewUserNextStep(this.icon, this.title, this.text, {this.action, this.onPressed});
}

/// Inicio de un usuario nuevo (coach o atleta) con el estilo del inicio con
/// datos: encabezado de marca, tarjeta «Tu perfil», siguiente paso, un
/// consejo y la vista previa de los indicadores que se van a llenar.
class NewUserHome extends StatelessWidget {
  final String firstName;
  final Widget setupCard;
  final NewUserNextStep? nextStep;
  final String tip;
  final List<CoachKpi> previewKpis;

  const NewUserHome({
    super.key,
    required this.firstName,
    required this.setupCard,
    required this.nextStep,
    required this.tip,
    required this.previewKpis,
  });

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  static const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

  static String _today() {
    final d = DateTime.now();
    final w = _weekdays[d.weekday - 1];
    return '${w[0].toUpperCase()}${w.substring(1)} ${d.day} de ${_months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final name = firstName.trim().split(' ').first;
    final hero = CoachHero(
      greeting: name.isEmpty ? '¡Bienvenido a Boccia Coaching!' : '¡Hola, $name!',
      subtitle: 'Bienvenido a Boccia Coaching · ${_today()}',
      chips: const ['Cuenta nueva', 'Configúrala en pocos pasos'],
    );
    final next = nextStep == null ? null : _NextStepCard(nextStep!);
    final tipCard = _TipCard(tip);
    final preview = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Tu resumen', style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
      const SizedBox(height: AppSpace.s2),
      Text('Se completa a medida que registras tus primeros datos.',
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s12),
      CoachKpiGrid(previewKpis, columns: (w) => w >= 760 ? 4 : 2),
    ]);

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: AppSpace.s8),
        hero,
        const SizedBox(height: AppSpace.s16),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: setupCard),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              flex: 7,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (next != null) ...[next, const SizedBox(height: AppSpace.s16)],
                tipCard,
              ]),
            ),
          ])
        else ...[
          setupCard,
          if (next != null) ...[const SizedBox(height: AppSpace.s16), next],
        ],
        const SizedBox(height: AppSpace.s24),
        preview,
        if (!wide) ...[const SizedBox(height: AppSpace.s24), tipCard],
        const SizedBox(height: AppSpace.s24),
      ]);
    });
  }
}

class _NextStepCard extends StatelessWidget {
  final NewUserNextStep step;
  const _NextStepCard(this.step);

  @override
  Widget build(BuildContext context) {
    final button = step.action == null
        ? null
        : AppButton.primary(size: AppButtonSize.sm, onPressed: step.onPressed, child: Text(step.action!));
    return MacroCard(
      child: LayoutBuilder(builder: (context, c) {
        final inline = c.maxWidth >= 520;
        final body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(12)),
            child: Icon(step.icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SIGUIENTE PASO',
                  style: TextStyle(fontSize: AppType.caption, letterSpacing: 0.4, fontWeight: FontWeight.w600, color: AppColors.primary)),
              const SizedBox(height: AppSpace.s2),
              Text(step.title, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              const SizedBox(height: AppSpace.s4),
              Text(step.text, style: TextStyle(fontSize: AppType.body, height: 1.4, color: AppColors.textSecondary)),
            ]),
          ),
          if (inline && button != null) ...[const SizedBox(width: AppSpace.s16), button],
        ]);
        if (inline || button == null) return body;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          body,
          const SizedBox(height: AppSpace.s16),
          button,
        ]);
      }),
    );
  }
}

class _TipCard extends StatelessWidget {
  final String text;
  const _TipCard(this.text);

  @override
  Widget build(BuildContext context) {
    return MacroCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(10)),
          child: Icon(Icons.lightbulb_outline_rounded, color: AppColors.warning, size: 20),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('¿Sabías que…?', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
            const SizedBox(height: AppSpace.s4),
            Text(text, style: TextStyle(fontSize: AppType.bodySm, height: 1.45, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}
