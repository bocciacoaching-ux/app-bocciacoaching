/// Nombres de rutas de la aplicación.
/// Coinciden con los que ya usan las pantallas existentes (Navigator.pushNamed).
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String biometricLock = '/biometric-lock';

  /// Cambio obligatorio de contraseña (el usuario entró con una
  /// contraseña temporal asignada por un administrador).
  static const String passwordChangeRequired = '/cambiar-contrasena';
  static const String home = '/home';
  static const String dashboard = '/dashboard';
  static const String athleteDashboard = '/athlete-dashboard';
  static const String notifications = '/notifications';
  static const String teams = '/teams';
  static const String teamForm = '/team-form';
  static const String athletes = '/athletes';
  static const String athleteProfile = '/athlete-profile';
  static const String profile = '/profile';
  static const String evaluations = '/evaluations';
  static const String myEvaluations = '/my-evaluations';
  static const String athleteTraining = '/entrenar';
  static const String statistics = '/statistics';
  static const String forceTestModule = '/force-test-module';
  static const String directionTestModule = '/direction-test-module';
  static const String saremasTestModule = '/saremas-test-module';
  static const String athleteSelection = '/athlete-selection';
  static const String strengthTest = '/strength-test';
  static const String testStatistics = '/test-statistics';
  static const String macrocycles = '/macrocycles';
  static const String macrocycleBuilder = '/macrocycle-builder';
  static const String macrocycleDetail = '/macrocycle-detail';
  static const String trainingSessions = '/training-sessions';
  static const String trainingSessionDetail = '/training-session-detail';
  static const String trainingSessionForm = '/training-session-form';
  static const String microcycleOverview = '/microcycle-overview';
  static const String liveTrainings = '/live-trainings';
  static const String bocciaBalls = '/boccia-balls';
  /// Comunidad: feed de publicaciones.
  static const String community = '/comunidad';
  /// Días y franjas en que el atleta puede entrenar.
  static const String availability = '/disponibilidad';
  static const String athleteCalendar = '/athlete-calendar';
  static const String onboardingIntro = '/onboarding-intro';
  static const String bodyMap = '/body-map';

  // ── Bienestar (McLean 2010) ──────────────────────────────────────
  static const String wellnessGate = '/wellness-gate';
  static const String wellnessQuestionnaire = '/wellness';
  static const String wellnessResult = '/wellness/result';
  static const String wellnessHistory = '/wellness/history';
  static const String teamWellness = '/wellness/team';

  // ── Logros del atleta ─────────────────────────────────────────────
  static const String achievements = '/achievements';

  // ── Competencias (torneos) ────────────────────────────────────────
  /// Entrenador o entidad: crear, convocar y registrar resultados.
  static const String competitions = '/competitions';

  /// Atleta: a cuáles me convocaron y mi resultado.
  static const String myCompetitions = '/my-competitions';

  /// Ranking mundial y del país del usuario (atleta y entrenador).
  static const String ranking = '/ranking';

  /// Inicio del administrador de una entidad (federación, liga, club).
  static const String entityHome = '/entity';
  static const String biomedHome = '/biomed';
}
