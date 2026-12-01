import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../core/auth/auth_tokens.dart';
import '../../core/routes/app_routes.dart';
import '../../core/services/auth_service.dart';
import '../../data/models/wellness.dart';
import '../../data/providers/session_provider.dart';

/// Modo del cuestionario.
enum WellnessQuestionnaireMode {
  /// El atleta responde el de hoy (`POST /wellness/me`).
  self,

  /// El atleta corrige un registro de hoy (`PUT /wellness/{id}`).
  edit,

  /// El entrenador registra por un atleta (`POST /wellness`).
  assisted,
}

/// Argumentos de la ruta del cuestionario.
class WellnessQuestionnaireArgs {
  final WellnessQuestionnaireMode mode;

  /// Gate diario: no se puede cerrar ni volver atras (si cerrar sesion).
  final bool mandatory;

  /// Registro a corregir (modo [WellnessQuestionnaireMode.edit]).
  final WellnessAssessment? existing;

  /// Modo asistido.
  final String? athleteId;
  final String? athleteName;
  final String? teamId;
  final DateTime? initialDate;

  const WellnessQuestionnaireArgs._({
    required this.mode,
    this.mandatory = false,
    this.existing,
    this.athleteId,
    this.athleteName,
    this.teamId,
    this.initialDate,
  });

  const WellnessQuestionnaireArgs.self({bool mandatory = false})
      : this._(mode: WellnessQuestionnaireMode.self, mandatory: mandatory);

  const WellnessQuestionnaireArgs.edit(WellnessAssessment existing)
      : this._(mode: WellnessQuestionnaireMode.edit, existing: existing);

  const WellnessQuestionnaireArgs.assisted({
    required String athleteId,
    required String athleteName,
    String? teamId,
    DateTime? date,
  }) : this._(
          mode: WellnessQuestionnaireMode.assisted,
          athleteId: athleteId,
          athleteName: athleteName,
          teamId: teamId,
          initialDate: date,
        );
}

/// Argumentos de la pantalla de resultado.
class WellnessResultArgs {
  final WellnessAssessment assessment;

  /// Mensaje a mostrar al abrir (p. ej. el del 409).
  final String? notice;

  /// Al terminar, volver al inicio (tras responder) en lugar de atras.
  final bool fromSubmission;

  const WellnessResultArgs(this.assessment,
      {this.notice, this.fromSubmission = false});
}

/// Argumentos del historial.
class WellnessHistoryArgs {
  final String athleteId;
  final String? athleteName;
  const WellnessHistoryArgs({required this.athleteId, this.athleteName});
}

/// Navegacion y roles del modulo de bienestar.
abstract final class WellnessNavigation {
  /// Rol atleta: del claim `role` del JWT; si el token aun no esta
  /// disponible, del perfil guardado.
  static bool isAthlete(BuildContext context) {
    final auth = AuthService.instance;
    if (auth.getRoles().isNotEmpty) return auth.hasRole('Athlete');
    return context.read<SessionProvider>().session?.isAthlete ?? false;
  }

  /// Usuario actual (claim `sub` o perfil).
  static String? currentUserId(BuildContext context) =>
      JwtPayload.decode(AuthService.instance.accessToken)?.subject ??
      context.read<SessionProvider>().session?.userId;

  /// Cuestionario obligatorio: reemplaza toda la pila (no se puede volver).
  static void openMandatoryQuestionnaire() {
    if (Get.currentRoute == AppRoutes.wellnessQuestionnaire) return;
    Get.offAllNamed(
      AppRoutes.wellnessQuestionnaire,
      arguments: const WellnessQuestionnaireArgs.self(mandatory: true),
    );
  }

  static Future<void> openResult(BuildContext context, WellnessAssessment a) =>
      Navigator.of(context)
          .pushNamed(AppRoutes.wellnessResult, arguments: WellnessResultArgs(a));

  static Future<void> openHistory(
    BuildContext context, {
    required String athleteId,
    String? athleteName,
  }) =>
      Navigator.of(context).pushNamed(
        AppRoutes.wellnessHistory,
        arguments:
            WellnessHistoryArgs(athleteId: athleteId, athleteName: athleteName),
      );
}
