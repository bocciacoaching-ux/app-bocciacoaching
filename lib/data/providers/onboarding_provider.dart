import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_session.dart';
import 'team_provider.dart';
import 'statistics_provider.dart';

/// Representa un paso del onboarding mostrado en el dashboard.
class OnboardingStep {
  final String id;
  final String title;
  final String subtitle;
  final bool completed;

  const OnboardingStep({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.completed,
  });
}

/// Estado de onboarding del usuario actual.
///
/// Persiste banderas básicas (intro vista, "recordar más tarde") y deriva
/// el estado de los pasos a partir de los providers existentes
/// ([TeamProvider], [StatisticsProvider]) sin duplicar fuentes de verdad.
class OnboardingProvider extends ChangeNotifier {
  static const _kIntroSeenPrefix = 'onboarding.introSeen.';
  static const _kRemindLaterPrefix = 'onboarding.remindLater.';
  static const _kSetupStartedPrefix = 'onboarding.setupPending.';
  static const _kSetupClosedPrefix = 'onboarding.setupClosed.';
  /// Aviso que dejan las pantallas de evaluación al terminar una (no saben
  /// el usuario); [loadFor] lo pasa a la bandera de ese usuario.
  static const _kEvalJustDone = 'onboarding.evaluationDone';
  static const _kEvalDonePrefix = 'onboarding.evaluationDone.';

  bool _introSeen = false;
  bool _remindLater = false;
  bool _hasCompletedEvaluation = false;
  bool _setupStarted = false;
  bool _setupClosed = false;
  String? _userId;

  bool get introSeen => _introSeen;
  bool get remindLater => _remindLater;
  bool get hasCompletedEvaluation => _hasCompletedEvaluation;

  /// El usuario vio la configuración de su cuenta sin terminar.
  bool get setupStarted => _setupStarted;

  /// El usuario cerró la tarjeta de felicitación al terminar la configuración.
  bool get setupClosed => _setupClosed;
  String? get userId => _userId;

  /// Carga las banderas para el usuario indicado.
  Future<void> loadFor(String userId) async {
    _userId = userId;
    final prefs = await SharedPreferences.getInstance();
    _introSeen = prefs.getBool('$_kIntroSeenPrefix$userId') ?? false;
    _remindLater = prefs.getBool('$_kRemindLaterPrefix$userId') ?? false;
    _setupStarted = prefs.getBool('$_kSetupStartedPrefix$userId') ?? false;
    _setupClosed = prefs.getBool('$_kSetupClosedPrefix$userId') ?? false;
    // Antes la bandera era una sola para todo el dispositivo: otra cuenta
    // (o datos ya borrados) dejaban tachado el paso. Ahora va por usuario y
    // el servidor tiene la última palabra en [syncEvaluationFlagFrom].
    if (prefs.getBool(_kEvalJustDone) ?? false) {
      await prefs.remove(_kEvalJustDone);
      await prefs.setBool('$_kEvalDonePrefix$userId', true);
    }
    _hasCompletedEvaluation = prefs.getBool('$_kEvalDonePrefix$userId') ?? false;
    notifyListeners();
  }

  /// Sincroniza el flag local de evaluación completada con el resultado
  /// de las APIs [CoachHasEvaluations]. Llamar después de
  /// [StatisticsProvider.fetchCoachHasEvaluations].
  Future<void> syncEvaluationFlagFrom(StatisticsProvider sp) async {
    // Solo si el servidor respondió: sin conexión se conserva lo guardado.
    if (sp.coachHasEvaluationsStatus != StatsLoadingStatus.success) return;
    final server = sp.coachHasAnyEvaluations;
    if (server == _hasCompletedEvaluation) return;
    _hasCompletedEvaluation = server;
    final id = _userId;
    if (id != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_kEvalDonePrefix$id', server);
    }
    notifyListeners();
  }

  /// Marca que el coach ya realizó al menos una evaluación (persiste localmente).
  Future<void> markEvaluationCompleted() async {
    if (_hasCompletedEvaluation) return;
    _hasCompletedEvaluation = true;
    final prefs = await SharedPreferences.getInstance();
    final id = _userId;
    if (id != null) await prefs.setBool('$_kEvalDonePrefix$id', true);
    notifyListeners();
  }

  /// Marca la introducción (carrusel de bienvenida) como vista.
  Future<void> markIntroSeen() async {
    _introSeen = true;
    final id = _userId;
    if (id != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_kIntroSeenPrefix$id', true);
    }
    notifyListeners();
  }

  /// Marca la opción «Recordar más tarde» (oculta la intro temporalmente).
  Future<void> setRemindLater(bool value) async {
    _remindLater = value;
    final id = _userId;
    if (id != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_kRemindLaterPrefix$id', value);
    }
    notifyListeners();
  }

  /// Recuerda que el usuario vio su configuración sin terminar, para
  /// felicitarlo cuando la complete (a quien ya la tenía completa no se le
  /// muestra la felicitación).
  Future<void> markSetupStarted() async {
    if (_setupStarted) return;
    _setupStarted = true;
    final id = _userId;
    if (id != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_kSetupStartedPrefix$id', true);
    }
  }

  /// Marca la configuración como «en curso» si faltan pasos. Llamar solo
  /// cuando los datos de equipos y evaluaciones ya cargaron: mientras cargan
  /// la cuenta parece incompleta y se felicitaría a quien ya la tenía lista.
  Future<void> markSetupStartedIfPending({
    required UserSession session,
    required TeamProvider teamProvider,
    required StatisticsProvider statsProvider,
  }) async {
    final steps = stepsFor(session: session, teamProvider: teamProvider, statsProvider: statsProvider);
    if (!isComplete(steps)) await markSetupStarted();
  }

  /// Cierra la tarjeta de felicitación de la configuración completa.
  Future<void> closeSetup() async {
    _setupClosed = true;
    final id = _userId;
    if (id != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_kSetupClosedPrefix$id', true);
    }
    notifyListeners();
  }

  /// `true` mientras haya que mostrar la tarjeta «Tu perfil»: pasos sin
  /// terminar, o recién terminados y sin cerrar la felicitación.
  bool showSetup(List<OnboardingStep> steps) =>
      !isComplete(steps) || (_setupStarted && !_setupClosed);

  /// Limpia el estado al cerrar sesión.
  void clear() {
    _userId = null;
    _introSeen = false;
    _remindLater = false;
    _hasCompletedEvaluation = false;
    _setupStarted = false;
    _setupClosed = false;
    notifyListeners();
  }

  // ── Derivación de pasos ──────────────────────────────────────────────

  /// Devuelve los pasos del onboarding según el rol del [session].
  List<OnboardingStep> stepsFor({
    required UserSession session,
    required TeamProvider teamProvider,
    required StatisticsProvider statsProvider,
  }) {
    if (session.isAthlete) {
      return _athleteSteps(session, teamProvider, statsProvider);
    }
    return _coachSteps(session, teamProvider, statsProvider);
  }

  List<OnboardingStep> _coachSteps(
    UserSession session,
    TeamProvider tp,
    StatisticsProvider sp,
  ) {
    final hasTeam = tp.teams.isNotEmpty;
    // Al crear un equipo la API registra al entrenador como integrante, así que
    // memberCount empieza en 1: solo hay atletas si supera al entrenador. La lista
    // de miembros del equipo activo ya viene filtrada por el rol de atleta.
    final hasAthletes = tp.members.isNotEmpty ||
        tp.teams.any((t) => t.memberCount > 1);
    final totalEvals =
        (sp.dashboardIndicators?['totalEvaluations'] as num?)?.toInt() ?? 0;
    // Usa las APIs CoachHasEvaluations como fuente principal de verdad.
    // Como fallback usa totalEvaluations del dashboard o el flag local.
    final hasEvaluation = sp.coachHasAnyEvaluations ||
        totalEvals > 0 ||
        _hasCompletedEvaluation;

    return [
      OnboardingStep(
        id: 'account',
        title: 'Crea tu cuenta',
        subtitle: 'Ya tienes tu perfil de coach activo',
        completed: true,
      ),
      OnboardingStep(
        id: 'team',
        title: 'Crea tu equipo',
        subtitle: hasTeam
            ? 'Gestiona tu equipo desde el menú'
            : 'Ponle nombre, bandera y categorías',
        completed: hasTeam,
      ),
      OnboardingStep(
        id: 'athletes',
        title: 'Agrega atletas',
        subtitle: hasAthletes
            ? 'Gestiona tus atletas desde el menú'
            : 'Registra a tus atletas para evaluarlos',
        completed: hasAthletes,
      ),
      OnboardingStep(
        id: 'evaluation',
        title: 'Realiza tu primera evaluación',
        subtitle: hasEvaluation
            ? 'Ya registraste tu primera evaluación'
            : 'Mide el rendimiento de tus atletas',
        completed: hasEvaluation,
      ),
    ];
  }

  List<OnboardingStep> _athleteSteps(
    UserSession session,
    TeamProvider tp,
    StatisticsProvider sp,
  ) {
    final hasTeam = tp.teams.isNotEmpty;
    final profileReady =
        (session.image != null && session.image!.isNotEmpty) ||
            (session.country != null && session.country!.isNotEmpty);
    // Sin paso de evaluación: al atleta lo evalúa su entrenador.
    return [
      const OnboardingStep(
        id: 'account',
        title: 'Crea tu cuenta',
        subtitle: 'Ya tienes tu perfil de deportista activo',
        completed: true,
      ),
      OnboardingStep(
        id: 'profile',
        title: 'Completa tu perfil',
        subtitle: profileReady
            ? 'Tu información personal está lista'
            : 'Añade tu foto y tu información personal',
        completed: profileReady,
      ),
      OnboardingStep(
        id: 'team',
        title: 'Únete a tu primer equipo',
        subtitle: hasTeam
            ? 'Ya formas parte de un equipo'
            : 'Responde a la invitación de tu entrenador',
        completed: hasTeam,
      ),
    ];
  }

  /// Cantidad de pasos completados.
  int completedCount(List<OnboardingStep> steps) =>
      steps.where((s) => s.completed).length;

  /// Progreso 0..1
  double progress(List<OnboardingStep> steps) {
    if (steps.isEmpty) return 0;
    return completedCount(steps) / steps.length;
  }

  /// `true` cuando todos los pasos están completados.
  bool isComplete(List<OnboardingStep> steps) =>
      steps.isNotEmpty && completedCount(steps) == steps.length;
}
