import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../network/app_messenger.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../../data/providers/session_provider.dart';

/// Roles que emite el backend en el claim `role` del access token.
abstract final class AppRoles {
  static const String admin = 'Admin';
  static const String coach = 'Coach';
  static const String athlete = 'Athlete';
  static const String entity = 'Entity';
}

/// `authGuard`: una pantalla protegida solo se abre si hay sesion completa:
///
/// 1. Refresh token vigente ([AuthService.isAuthenticated]); el access token
///    se renueva solo si hace falta.
/// 2. Datos del usuario cargados ([SessionProvider]): sin ellos las
///    pantallas no saben quien es el usuario y quedan vacias.
///
/// Si falta cualquiera de las dos cosas se borra lo que quede de la sesion,
/// se avisa "Tu sesion expiro" (si habia una) y se redirige a
/// `/?returnUrl=<ruta>` (el login es la ruta `/`).
class AuthGuard extends GetMiddleware {
  AuthGuard() : super(priority: 0);

  /// `true` si los datos del usuario estan cargados. Se puede sustituir en
  /// pruebas.
  static bool Function() hasUserData =
      () => SessionProvider.current?.isLoggedIn ?? false;

  @override
  RouteSettings? redirect(String? route) {
    final auth = AuthService.instance;
    final hasTokens = auth.isAuthenticated();
    final hasUser = hasUserData();
    if (hasTokens && hasUser) {
      // Con contraseña temporal solo se permite la pantalla para cambiarla.
      final path = Uri.tryParse(route ?? '')?.path ?? route;
      if (auth.mustChangePassword &&
          path != AppRoutes.passwordChangeRequired) {
        return const RouteSettings(name: AppRoutes.passwordChangeRequired);
      }
      return null;
    }

    // Habia algo de sesion (tokens o usuario) pero incompleta o vencida.
    final hadSession = hasTokens || hasUser || auth.tokens != null;
    if (hadSession) {
      if (hasTokens) {
        // Tokens sin usuario: se revoca el refresh token en el backend.
        unawaited(auth.logout(navigate: false));
      } else {
        // Al cerrar, SessionProvider borra los datos del usuario.
        unawaited(auth.logoutLocal());
      }
      AppMessenger.showAfterFrame(AppMessenger.sessionExpiredMessage);
    }

    if (route == null || route.isEmpty) {
      return const RouteSettings(name: AppRoutes.login);
    }
    return RouteSettings(
      name: '${AppRoutes.login}?returnUrl=${Uri.encodeComponent(route)}',
    );
  }
}

/// `roleGuard(roles)`: si el usuario no tiene NINGUNO de [roles], muestra
/// "No tienes permisos" y lo devuelve a su inicio. Va despues de
/// [AuthGuard] (que ya resolvio el caso sin sesion).
class RoleGuard extends GetMiddleware {
  final List<String> roles;

  RoleGuard(this.roles) : super(priority: 1);

  @override
  RouteSettings? redirect(String? route) {
    final auth = AuthService.instance;
    if (!auth.isAuthenticated()) return null;
    // Tras recargar, el access token puede estar renovandose todavia y no
    // hay roles que leer: se deja pasar (el backend igual valida el rol).
    if (auth.getRoles().isEmpty) return null;
    if (auth.hasAnyRole(roles)) return null;
    AppMessenger.showForbidden();
    final home = auth.hasRole(AppRoles.athlete)
        ? AppRoutes.athleteDashboard
        : AppRoutes.dashboard;
    return RouteSettings(name: home);
  }
}

/// Login (`/`) con la sesion ya abierta: lleva al inicio del usuario.
///
/// GetX resuelve una ruta que no esta registrada con su prefijo mas largo
/// que si lo esta; como el login es `/`, cualquier ruta desconocida (p. ej.
/// una pantalla nueva tras un hot reload, o una URL mal escrita) terminaba
/// en el login aunque la sesion fuera valida. Con este guard eso ya no
/// "saca" al usuario: vuelve a su inicio.
class GuestGuard extends GetMiddleware {
  GuestGuard() : super(priority: 0);

  @override
  RouteSettings? redirect(String? route) {
    final auth = AuthService.instance;
    if (!auth.isAuthenticated() || !AuthGuard.hasUserData()) return null;
    if (auth.mustChangePassword) {
      return const RouteSettings(name: AppRoutes.passwordChangeRequired);
    }
    final home = auth.hasRole(AppRoles.athlete)
        ? AppRoutes.athleteDashboard
        : AppRoutes.dashboard;
    return RouteSettings(name: home);
  }
}

/// Combinaciones listas para usar en `GetPage(middlewares: ...)`.
abstract final class RouteGuards {
  /// Pantallas que requieren sesion.
  static List<GetMiddleware> get authenticated => [AuthGuard()];

  /// Pantallas que requieren sesion y alguno de [roles].
  static List<GetMiddleware> withRoles(List<String> roles) =>
      [AuthGuard(), RoleGuard(roles)];

  /// Administracion: roles, tipos de suscripcion, tipos de notificacion y
  /// estadisticas de admin.
  static List<GetMiddleware> get admin => withRoles(const [AppRoles.admin]);
}
