import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../coach/widgets/coach_dashboard_widgets.dart';
import '../../coach/widgets/macrocycle_style.dart';
import '../../../shared/widgets/home_tour.dart';

/// Inicio de un usuario nuevo (coach o atleta) con el estilo del inicio con
/// datos: encabezado de marca, tarjeta «Tu perfil» (el progreso guía los
/// pasos), la vista previa de los indicadores que se van a llenar y un
/// consejo.
class NewUserHome extends StatelessWidget {
  final String firstName;
  final Widget setupCard;
  final String tip;
  final List<CoachKpi> previewKpis;

  /// Va justo debajo del saludo (p. ej. las próximas competencias).
  final Widget? belowGreeting;

  /// Marcas para el recorrido de bienvenida.
  final HomeTourKeys? tourKeys;

  const NewUserHome({
    this.tourKeys,
    super.key,
    required this.firstName,
    required this.setupCard,
    required this.tip,
    required this.previewKpis,
    this.belowGreeting,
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
      // Sin etiquetas: «Tu perfil» ya muestra el progreso de la cuenta.
      chips: const [],
    );
    final tipCard = _TipCard(tip);
    final setupCard = KeyedSubtree(key: tourKeys?.setup, child: this.setupCard);
    Widget preview(int Function(double) columns) =>
        Column(key: tourKeys?.preview, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Tu resumen',
              style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
          const SizedBox(height: AppSpace.s2),
          Text('Se completa a medida que registras tus primeros datos.',
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s12),
          CoachKpiGrid(previewKpis, columns: columns),
        ]);

    return LayoutBuilder(builder: (context, c) {
      // iPad horizontal y escritorio: «Tu perfil» a la izquierda y, a la
      // derecha, el resumen que se va a llenar y el consejo.
      final wide = c.maxWidth >= 900;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: AppSpace.s8),
        hero,
        const SizedBox(height: AppSpace.s16),
        if (belowGreeting != null) belowGreeting!,
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: setupCard),
            const SizedBox(width: AppSpace.s24),
            Expanded(
              flex: 7,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                preview((w) => w >= 560 ? 2 : 1),
                const SizedBox(height: AppSpace.s16),
                tipCard,
              ]),
            ),
          ])
        else ...[
          setupCard,
          const SizedBox(height: AppSpace.s24),
          preview((w) => w >= 760 ? 4 : 2),
          const SizedBox(height: AppSpace.s24),
          tipCard,
        ],
        const SizedBox(height: AppSpace.s24),
      ]);
    });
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
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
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
