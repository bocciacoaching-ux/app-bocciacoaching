import 'package:flutter/material.dart';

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
    return name.isEmpty ? '¡Hola!' : '¡Hola, $name!';
  }

  /// Último paso: el menú (fijo en iPad horizontal y escritorio, o detrás de
  /// ☰ en móvil) y el botón «?».
  static TourStep _menu(HomeTourKeys k, bool persistentMenu) => persistentMenu
      ? TourStep(
          target: k.menu,
          title: 'El menú',
          body: 'Desde aquí vas a todas las secciones. En cada pantalla, el botón ? te muestra su recorrido; '
              'este lo vuelves a ver con el ? de Inicio.',
        )
      : const TourStep(
          icon: Icons.menu_rounded,
          title: 'El menú y la ayuda',
          body: 'Toca ☰ arriba a la izquierda para ir a todas las secciones. En cada pantalla, el botón ? te '
              'muestra su recorrido; este lo vuelves a ver con el ? de Inicio.',
        );

  static List<TourStep> coach(HomeTourKeys k, {required String firstName, required bool persistentMenu}) => [
        TourStep(
          icon: Icons.waving_hand_rounded,
          title: _hello(firstName),
          body: 'Este es tu inicio: el resumen del día de tu equipo. Te mostramos en un minuto qué hay en cada parte.',
        ),
        TourStep(
          target: k.hero,
          title: 'Tu equipo hoy',
          body: 'El equipo activo, cuántos deportistas tiene por categoría, las sesiones de hoy y cuántos días '
              'faltan para la próxima competencia.',
        ),
        TourStep(
          target: k.live,
          title: 'Entrenando ahora',
          body: 'Aparece cuando algún atleta está entrenando. Tócalo para seguir la sesión en vivo.',
        ),
        TourStep(
          target: k.kpis,
          title: 'Indicadores del equipo',
          body: 'Bienestar de hoy, cumplimiento, carga, rendimiento, sesiones y evaluaciones, con su tendencia '
              'de las últimas semanas.',
        ),
        TourStep(
          target: k.quick,
          title: 'Accesos rápidos',
          body: 'Lo que más usas, a un toque: nueva evaluación, entrenamiento en vivo, planificación y más.',
        ),
        TourStep(
          target: k.today,
          title: 'Hoy en el equipo',
          body: 'Cómo respondió el equipo el cuestionario de bienestar y qué sesiones hay programadas hoy.',
        ),
        TourStep(
          target: k.attention,
          title: 'Requieren atención',
          body: 'Los atletas que conviene revisar: bienestar bajo, carga alta, sesiones perdidas o evaluaciones '
              'pendientes. Toca uno para ver su detalle.',
        ),
        TourStep(
          target: k.charts,
          title: 'Cómo viene el equipo',
          body: 'Las sesiones terminadas y perdidas de cada semana, y la evolución del rendimiento en cada prueba.',
        ),
        TourStep(
          target: k.roster,
          title: 'Estado de los deportistas',
          body: 'Cada atleta con su bienestar, cumplimiento, carga y última evaluación. Toca uno para ver su ficha.',
        ),
        TourStep(
          target: k.upcoming,
          title: 'Lo que viene',
          body: 'La planificación en curso, los próximos eventos y las evaluaciones del equipo.',
        ),
        TourStep(
          target: k.bar,
          title: 'Equipo, avisos y perfil',
          body: 'Arriba cambias de equipo, ves tus notificaciones y entras a tu perfil.',
        ),
        _menu(k, persistentMenu),
      ];

  static List<TourStep> athlete(HomeTourKeys k, {required String firstName, required bool persistentMenu}) => [
        TourStep(
          icon: Icons.waving_hand_rounded,
          title: _hello(firstName),
          body: 'Este es tu inicio: tu entrenamiento de hoy y cómo vienes. Te mostramos en un minuto qué hay en '
              'cada parte.',
        ),
        TourStep(
          target: k.session,
          title: 'Tu día',
          body: 'La sesión que tienes hoy, con el botón para empezarla, cómo te fue en el bienestar y la próxima '
              'competencia.',
        ),
        TourStep(
          target: k.streak,
          title: 'Tu racha',
          body: 'Cuántas sesiones seguidas llevas. Completa la de hoy para no perderla.',
        ),
        TourStep(
          target: k.kpis,
          title: 'Tus indicadores',
          body: 'Las sesiones del mes y tu último resultado en fuerza, dirección y SAREMAS+, comparado con el anterior.',
        ),
        TourStep(
          target: k.week,
          title: 'Mi semana',
          body: 'Qué días entrenaste esta semana y la carga que llevas.',
        ),
        TourStep(
          target: k.sessions,
          title: 'Próximas sesiones',
          body: 'Lo que viene en tu calendario. Toca una para ver el detalle.',
        ),
        TourStep(
          target: k.progress,
          title: 'Mi progreso',
          body: 'Tus resultados de cada prueba en el tiempo.',
        ),
        TourStep(
          target: k.achievements,
          title: 'Mis logros',
          body: 'Tus medallas y torneos.',
        ),
        TourStep(
          target: k.bar,
          title: 'Equipo, avisos y perfil',
          body: 'Arriba ves tu equipo, tus notificaciones y entras a tu perfil.',
        ),
        _menu(k, persistentMenu),
      ];

  static List<TourStep> newUser(HomeTourKeys k,
          {required bool coach, required String firstName, required bool persistentMenu}) =>
      [
        TourStep(
          icon: Icons.waving_hand_rounded,
          title: _hello(firstName),
          body: 'Te damos la bienvenida a Boccia Coaching. Este es tu inicio: se va a ir llenando a medida que '
              'uses la app. Te mostramos qué hay en cada parte.',
        ),
        TourStep(
          target: k.setup,
          title: 'Tu perfil',
          body: coach
              ? 'Los pasos para dejar todo listo: crea tu equipo, agrega a tus atletas y haz tu primera evaluación. '
                  'El resaltado es el que sigue.'
              : 'Los pasos para empezar: completa tu perfil y únete al equipo de tu entrenador. '
                  'El resaltado es el que sigue.',
        ),
        TourStep(
          target: k.preview,
          title: 'Tu resumen',
          body: coach
              ? 'Aquí verás tus atletas, evaluaciones, rendimiento y sesiones cuando empieces a registrar datos.'
              : 'Aquí verás tus sesiones y tus resultados de fuerza, dirección y SAREMAS+ cuando tengas tus '
                  'primeras evaluaciones.',
        ),
        TourStep(
          target: k.team,
          title: 'Tu equipo',
          body: coach
              ? 'Todavía no tienes equipo: créalo desde aquí. Después, desde el mismo lugar cambias de equipo.'
              : 'Cuando tu entrenador te invite, la invitación te llega a las notificaciones. Después verás tu '
                  'equipo aquí.',
        ),
        _menu(k, persistentMenu),
      ];
}
