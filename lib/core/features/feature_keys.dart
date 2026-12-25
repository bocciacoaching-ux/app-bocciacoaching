/// Claves de funcionalidades habilitables por plan. Deben coincidir con el
/// catalogo de la API (`Services/Features/FeatureCatalog.cs`,
/// `GET /api/v1/features/catalog`). Ver `BocciaCoaching/docs/FEATURES.md`.
abstract final class FeatureKeys {
  // ── Entrenador ─────────────────────────────────────────────────────
  static const String coachTeams = 'coach.teams';
  static const String coachAthletes = 'coach.athletes';
  static const String coachEvalStrength = 'coach.evaluations.strength';
  static const String coachEvalDirection = 'coach.evaluations.direction';
  static const String coachEvalSaremas = 'coach.evaluations.saremas';
  static const String coachStatistics = 'coach.statistics';
  static const String coachBodyMap = 'coach.body_map';
  static const String coachWellnessTeam = 'coach.wellness.team';
  static const String coachMacrocycles = 'coach.planning.macrocycles';
  static const String coachMacrocyclesExport =
      'coach.planning.macrocycles.export';
  static const String coachTraining = 'coach.planning.training';
  static const String coachAgenda = 'coach.planning.agenda';
  static const String coachTrainingRules = 'coach.planning.training.rules';
  static const String coachTheory = 'coach.planning.theory';
  static const String coachRanking = 'coach.ranking';
  static const String coachSaremasDesign = 'coach.evaluations.saremas.design';
  static const String coachCompetitions = 'coach.competitions';

  // ── Deportista ─────────────────────────────────────────────────────
  static const String athleteCalendar = 'athlete.calendar';
  static const String athleteStatistics = 'athlete.statistics';
  static const String athleteWellnessHistory = 'athlete.wellness.history';
  static const String athleteBodyMap = 'athlete.body_map';
  static const String athleteAchievements = 'athlete.achievements';
  static const String athleteRanking = 'athlete.ranking';
  static const String athleteCompetitions = 'athlete.competitions';

  /// Clave segun el rol activo, para opciones que existen en ambos roles.
  static String statistics({required bool isAthlete}) =>
      isAthlete ? athleteStatistics : coachStatistics;

  static String ranking({required bool isAthlete}) =>
      isAthlete ? athleteRanking : coachRanking;

  static String bodyMap({required bool isAthlete}) =>
      isAthlete ? athleteBodyMap : coachBodyMap;

  static String competitions({required bool isAthlete}) =>
      isAthlete ? athleteCompetitions : coachCompetitions;
  static String wellness({required bool isAthlete}) =>
      isAthlete ? athleteWellnessHistory : coachWellnessTeam;
}
