import 'package:flutter/widgets.dart';

import '../routes/app_routes.dart';

/// Pestaña con la que se abre un dashboard (argumento de la ruta).
///
/// - Entrenador: 0 = Inicio, 1 = Evaluaciones.
/// - Deportista: 0 = Inicio, 1 = Mi Calendario.
class DashboardTab {
  final int index;
  const DashboardTab(this.index);

  static const DashboardTab home = DashboardTab(0);
  static const DashboardTab secondary = DashboardTab(1);

  /// Pestaña pedida en los argumentos de la ruta actual (0 si no hay).
  static int initialIndexOf(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    return args is DashboardTab ? args.index : 0;
  }
}

/// Navegacion entre las opciones del menu lateral.
///
/// Las opciones del menu son secciones de primer nivel: al elegir una se
/// REEMPLAZA la pantalla actual, sin animacion de deslizamiento (igual que
/// pasar de Inicio a Evaluaciones dentro del dashboard). Asi el menu, la
/// barra superior y el fondo no "saltan" y la pila no crece con cada
/// opcion visitada.
abstract final class MenuNavigation {
  /// Rutas que son opciones del menu. En `AppPages` se registran sin
  /// transicion.
  static const Set<String> topLevelRoutes = {
    AppRoutes.home,
    AppRoutes.dashboard,
    AppRoutes.athleteDashboard,
    AppRoutes.athletes,
    AppRoutes.myEvaluations,
    AppRoutes.athleteTraining,
    AppRoutes.statistics,
    AppRoutes.bodyMap,
    AppRoutes.wellnessHistory,
    AppRoutes.teamWellness,
    AppRoutes.achievements,
    AppRoutes.competitions,
    AppRoutes.myCompetitions,
    AppRoutes.ranking,
    AppRoutes.macrocycles,
    AppRoutes.microcycleOverview,
    AppRoutes.liveTrainings,
    AppRoutes.bocciaBalls,
    AppRoutes.availability,
    AppRoutes.community,
    AppRoutes.entityHome,
  };

  /// Dashboards (Inicio): desde ellos "atrás" sale de la app.
  static const Set<String> homeRoutes = {
    AppRoutes.home,
    AppRoutes.dashboard,
    AppRoutes.athleteDashboard,
    AppRoutes.entityHome,
  };

  static bool isHomeRoute(String? name) {
    if (name == null) return false;
    final path = Uri.tryParse(name)?.path ?? name;
    return homeRoutes.contains(path);
  }

  /// Abre [route] como seccion del menu: reemplaza toda la pila.
  static void go(BuildContext context, String route, {Object? arguments}) {
    // Siempre en el navegador principal (también desde un panel de detalle).
    Navigator.of(context, rootNavigator: true)
        .pushNamedAndRemoveUntil(route, (_) => false, arguments: arguments);
  }
}
