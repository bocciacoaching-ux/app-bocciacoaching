import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/providers/session_provider.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../../modules/shared/views/my_biomed_consents_screen.dart';
import '../../modules/shared/views/my_organizations_screen.dart';

/// Utilidades de navegación centralizada.
abstract final class NavigationHelper {
  /// Devuelve la ruta del dashboard según el rol del usuario.
  /// - Coach → `/dashboard`
  /// - Atleta → `/athlete-dashboard`
  /// - Otro → `/dashboard` (fallback)
  static String dashboardRoute(BuildContext context) {
    final session = context.read<SessionProvider>().session;
    if (session != null && session.isAthlete) {
      return AppRoutes.athleteDashboard;
    }
    if (session != null && session.isEntity) {
      return AppRoutes.entityHome;
    }
    if (session != null && session.isBiomedical) {
      return AppRoutes.biomedHome;
    }
    return AppRoutes.dashboard;
  }

  /// Navega al dashboard correspondiente al rol usando pushReplacementNamed.
  /// Los atletas pasan antes por el gate de bienestar (cuestionario diario
  /// obligatorio si aun no lo respondieron hoy).
  static void goToDashboard(BuildContext context) {
    // Contraseña temporal: primero hay que cambiarla.
    if (AuthService.instance.mustChangePassword) {
      Navigator.of(context)
          .pushReplacementNamed(AppRoutes.passwordChangeRequired);
      return;
    }
    final route = dashboardRoute(context);
    final session = context.read<SessionProvider>().session;
    Navigator.of(context).pushReplacementNamed(
      route == AppRoutes.athleteDashboard ? AppRoutes.wellnessGate : route,
    );
    // Invitaciones de entidades por responder (entrenador o atleta): se avisan una vez.
    if (session != null && !session.isEntity && !session.isBiomedical) {
      Future.delayed(const Duration(seconds: 2), () => OrgInvitationPrompt.check(session.userId));
    }
    // Profesionales del equipo biomédico que esperan la autorización del atleta.
    if (session != null && session.isAthlete) {
      Future.delayed(const Duration(seconds: 4), () => BiomedConsentPrompt.check(session.userId));
    }
  }

  /// Abre el dashboard del rol activo dejando la pila limpia (p. ej. tras
  /// cambiar de rol desde el perfil). El deportista pasa por el gate de
  /// bienestar.
  static void restartAtDashboard(BuildContext context) {
    if (AuthService.instance.mustChangePassword) {
      Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.passwordChangeRequired, (_) => false);
      return;
    }
    final route = dashboardRoute(context);
    Navigator.of(context).pushNamedAndRemoveUntil(
      route == AppRoutes.athleteDashboard ? AppRoutes.wellnessGate : route,
      (_) => false,
    );
  }
}
