import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../core/features/feature_keys.dart';
import 'feature_tour.dart';

/// Marcas de las partes del inicio que señala el recorrido de bienvenida.
///
/// Las crea la pantalla de inicio (coach o atleta) y se las pasa a los
/// componentes que dibujan cada parte. Un mismo objeto sirve para el inicio
/// con datos y para el de usuario nuevo: solo existen las que se dibujan, y el
/// recorrido salta las que no están en pantalla.
class HomeTourKeys {
  // Barra y menú.
  final bar = GlobalKey();
  final team = GlobalKey();
  final menu = GlobalKey();

  // Inicio del coach.
  final hero = GlobalKey();
  final live = GlobalKey();
  final kpis = GlobalKey();
  final quick = GlobalKey();
  final today = GlobalKey();
  final attention = GlobalKey();
  final charts = GlobalKey();
  final roster = GlobalKey();
  final upcoming = GlobalKey();

  // Inicio del atleta.
  final session = GlobalKey();
  final streak = GlobalKey();
  final week = GlobalKey();
  final sessions = GlobalKey();
  final progress = GlobalKey();
  final achievements = GlobalKey();

  // Usuario nuevo.
  final setup = GlobalKey();
  final preview = GlobalKey();
}

/// Recorrido de bienvenida del inicio: lo que la pantalla necesita para
/// lanzarlo sola la primera vez y para el botón «?».
class HomeTour {
  final String id;
  final HomeTourKeys keys;
  final ScrollController scroll;
  final List<TourStep> Function() steps;

  /// La pantalla ya cargó lo necesario para saber qué inicio mostrar.
  final bool ready;
  const HomeTour({required this.id, required this.keys, required this.scroll, required this.steps, this.ready = true});

  void start(BuildContext context) => FeatureTour.start(context, id: id, steps: steps(), scroll: scroll);
}

/// Textos de los recorridos de bienvenida.
abstract final class HomeTourSteps {
  static String _hello(String firstName) {
    final name = firstName.trim().split(' ').first;
    return name.isEmpty ? 'tour.hola'.tr : 'tour.holaNombre'.trParams({'nombre': name});
  }

  /// Cierre: la barra de arriba y el menú. Con el menú fijo (iPad horizontal y
  /// escritorio) son dos pasos; en móvil el ☰ está en la barra y va en uno.
  static List<TourStep> _end(HomeTourKeys k, bool persistentMenu, {required bool coach}) {
    if (!persistentMenu) {
      return [
        TourStep(
          target: k.bar,
          title: 'tour.barraMovil.titulo'.tr,
          body: coach ? 'tour.barraMovil.coach'.tr : 'tour.barraMovil.atleta'.tr,
        ),
      ];
    }
    return [
      TourStep(
        target: k.bar,
        title: 'tour.barra.titulo'.tr,
        body: coach ? 'tour.barra.coach'.tr : 'tour.barra.atleta'.tr,
      ),
      TourStep(
        target: k.menu,
        title: 'tour.menu.titulo'.tr,
        body: 'tour.menu.fijo'.tr,
      ),
    ];
  }

  static List<TourStep> coach(HomeTourKeys k, {required String firstName, required bool persistentMenu}) => [
        TourStep(
          icon: Symbols.waving_hand_rounded,
          title: _hello(firstName),
          body: 'tour.coach.intro'.tr,
        ),
        TourStep(
          target: k.hero,
          title: 'tour.coach.equipo.titulo'.tr,
          body: 'tour.coach.equipo'.tr,
        ),
        TourStep(
          target: k.live,
          title: 'tour.coach.vivo.titulo'.tr,
          body: 'tour.coach.vivo'.tr,
        ),
        TourStep(
          target: k.kpis,
          title: 'tour.coach.kpis.titulo'.tr,
          body: 'tour.coach.kpis'.tr,
        ),
        TourStep(
          target: k.quick,
          title: 'tour.coach.accesos.titulo'.tr,
          body: 'tour.coach.accesos'.tr,
        ),
        TourStep(
          target: k.today,
          also: [k.attention],
          title: 'tour.coach.hoy.titulo'.tr,
          body: 'tour.coach.hoy'.tr,
        ),
        TourStep(
          target: k.charts,
          also: [k.roster],
          title: 'tour.coach.viene.titulo'.tr,
          body: 'tour.coach.viene'.tr,
        ),
        TourStep(
          target: k.upcoming,
          title: 'tour.coach.proximo.titulo'.tr,
          body: 'tour.coach.proximo'.tr,
        ),
        ..._end(k, persistentMenu, coach: true),
      ];

  static List<TourStep> athlete(HomeTourKeys k, {required String firstName, required bool persistentMenu}) => [
        TourStep(
          icon: Symbols.waving_hand_rounded,
          title: _hello(firstName),
          body: 'tour.atleta.intro'.tr,
        ),
        TourStep(
          target: k.session,
          title: 'tour.atleta.dia.titulo'.tr,
          body: 'tour.atleta.dia'.tr,
        ),
        TourStep(
          target: k.streak,
          title: 'tour.atleta.racha.titulo'.tr,
          body: 'tour.atleta.racha'.tr,
        ),
        TourStep(
          target: k.kpis,
          title: 'tour.atleta.kpis.titulo'.tr,
          body: 'tour.atleta.kpis'.tr,
        ),
        TourStep(
          target: k.week,
          title: 'tour.atleta.semana.titulo'.tr,
          body: 'tour.atleta.semana'.tr,
        ),
        TourStep(
          target: k.sessions,
          feature: FeatureKeys.athleteCalendar,
          title: 'tour.atleta.sesiones.titulo'.tr,
          body: 'tour.atleta.sesiones'.tr,
        ),
        TourStep(
          target: k.progress,
          title: 'tour.atleta.progreso.titulo'.tr,
          body: 'tour.atleta.progreso'.tr,
        ),
        TourStep(
          target: k.achievements,
          feature: FeatureKeys.athleteAchievements,
          title: 'tour.atleta.logros.titulo'.tr,
          body: 'tour.atleta.logros'.tr,
        ),
        ..._end(k, persistentMenu, coach: false),
      ];

  static List<TourStep> newUser(HomeTourKeys k,
          {required bool coach, required String firstName, required bool persistentMenu}) =>
      [
        TourStep(
          icon: Symbols.waving_hand_rounded,
          title: _hello(firstName),
          body: 'tour.nuevo.intro'.tr,
        ),
        TourStep(
          target: k.setup,
          title: 'tour.nuevo.perfil.titulo'.tr,
          body: coach
              ? 'tour.nuevo.perfil.coach'.tr
              : 'tour.nuevo.perfil.atleta'.tr,
        ),
        TourStep(
          target: k.preview,
          title: 'tour.nuevo.resumen.titulo'.tr,
          body: coach
              ? 'tour.nuevo.resumen.coach'.tr
              : 'tour.nuevo.resumen.atleta'.tr,
        ),
        TourStep(
          target: k.team,
          title: 'tour.nuevo.equipo.titulo'.tr,
          body: coach
              ? 'tour.nuevo.equipo.coach'.tr
              : 'tour.nuevo.equipo.atleta'.tr,
        ),
        if (persistentMenu)
          TourStep(
            target: k.menu,
            title: 'tour.menu.titulo'.tr,
            body: 'tour.menu.fijo'.tr,
          )
        else
          TourStep(
            icon: Symbols.menu_rounded,
            title: 'tour.menu.titulo'.tr,
            body: 'tour.menu.movil'.tr,
          ),
      ];
}
