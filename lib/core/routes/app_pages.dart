import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import '../../data/providers/team_provider.dart';
import 'app_routes.dart';

// ── Módulo Auth ────────────────────────────────────────────────────
import '../../modules/auth/views/splash_screen.dart';
import '../../modules/auth/views/login_screen.dart';
import '../../modules/auth/views/register_screen.dart';
import '../../modules/auth/views/forgot_password_screen.dart';
import '../../modules/auth/views/biometric_lock_screen.dart';

// ── Módulo Coach (pantallas exclusivas del entrenador) ─────────────
import '../../modules/coach/views/dashboard_screen.dart';
import '../../modules/coach/views/athletes_screen.dart';
import '../../modules/coach/views/athlete_profile_screen.dart';
import '../../modules/coach/views/athlete_selection_screen.dart';
import '../../modules/coach/views/teams_screen.dart';
import '../../modules/coach/views/team_form_screen.dart';
import '../../data/models/team.dart';
import '../../modules/coach/views/macrocycle_list_screen.dart';
import '../../modules/coach/views/macrocycle_builder_screen.dart';
import '../../modules/coach/views/macrocycle_detail_screen.dart';
import '../../modules/coach/views/training_session_list_screen.dart';
import '../../modules/coach/views/training_session_detail_screen.dart';
import '../../modules/athlete/views/training_player_screen.dart';
import '../../data/providers/session_provider.dart';
import '../../modules/coach/views/micro_planner_screen.dart';
import '../../modules/coach/views/microcycle_overview_screen.dart';
import '../../data/models/macrocycle.dart';
import '../../data/models/microcycle.dart';
import '../../data/models/training_session.dart';

// ── Módulo Athlete (pantallas exclusivas del deportista) ───────────
import '../../modules/athlete/views/athlete_dashboard_screen.dart';
import '../../modules/athlete/views/achievements_screen.dart';
import '../../modules/athlete/views/my_competitions_screen.dart';
import '../../modules/shared/views/competitions_screen.dart';
import '../../modules/shared/views/ranking_screen.dart';
import '../../modules/athlete/views/athlete_session_calendar_screen.dart';
import '../../modules/athlete/views/athlete_evaluations_screen.dart';

// ── Módulo Onboarding (carrusel de bienvenida) ─────────────────────
import '../../modules/onboarding/views/onboarding_intro_screen.dart';

// ── Módulo Shared (pantallas compartidas por ambos roles) ──────────
import '../../modules/shared/views/home_screen.dart';
import '../../modules/shared/views/notifications_screen.dart';
import '../../modules/shared/views/profile_screen.dart';
import '../../modules/shared/views/evaluations_screen.dart';
import '../../modules/shared/views/statistics_screen.dart';
import '../../modules/shared/views/test_force_panel_screen.dart';
import '../../modules/shared/views/test_direction_panel_screen.dart';
import '../../modules/shared/views/saremas_panel_screen.dart';
import '../../modules/shared/views/strength_test_screen.dart';
import '../../modules/shared/views/test_statistics_screen.dart';
import '../../modules/shared/views/body_map_screen.dart';
import '../../modules/shared/views/change_password_screen.dart';
import '../auth/auth_guards.dart';
import '../features/feature_guard.dart';
import '../features/feature_keys.dart';
import 'coach_only_guard.dart';
import '../../modules/wellness/views/team_wellness_summary_screen.dart';
import '../../modules/wellness/views/wellness_gate_screen.dart';
import '../../modules/wellness/views/wellness_history_screen.dart';
import '../../modules/wellness/views/wellness_questionnaire_screen.dart';
import '../../modules/wellness/views/wellness_result_screen.dart';
import '../../modules/wellness/wellness_gate.dart';
import '../../modules/wellness/wellness_navigation.dart';
import '../../modules/athlete/views/training_hub_screen.dart';
import '../../modules/coach/views/live_trainings_screen.dart';
import '../../modules/athlete/views/boccia_calibration_screen.dart';
import '../../modules/athlete/views/availability_screen.dart';
import '../../modules/community/views/community_screen.dart';
import '../../modules/entity/views/entity_shell_screen.dart';
import '../../modules/biomed/views/biomed_shell_screen.dart';
/// Páginas de la aplicación registradas con GetX.
/// Usa las pantallas originales (*_screen.dart) para mantener la funcionalidad.
abstract final class AppPages {
  /// Pantallas protegidas: requieren sesion y, para atletas, haber
  /// respondido el cuestionario de bienestar de hoy (gate diario).
  static List<GetMiddleware> get _gated =>
      [...RouteGuards.authenticated, WellnessGateMiddleware()];

  /// Ruta para URLs que no existen: el splash decide a donde ir.
  static final GetPage unknown = GetPage(
    name: '/not-found',
    page: () => const SplashScreen(),
  );

  static final List<GetPage> pages = [
    // ── Auth ─────────────────────────────────────────────────────
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
    ),
    GetPage(
      name: AppRoutes.login,
      // Con sesion abierta no se muestra el login (ver GuestGuard).
      middlewares: [GuestGuard()],
      page: () => const LoginScreen(),
    ),
    GetPage(
      name: AppRoutes.register,
      page: () => const RegisterScreen(),
    ),
    GetPage(
      name: AppRoutes.forgotPassword,
      page: () => const ForgotPasswordScreen(),
    ),
    GetPage(
      name: AppRoutes.passwordChangeRequired,
      middlewares: RouteGuards.authenticated,
      page: () => const ChangePasswordScreen(forced: true),
    ),
    GetPage(
      name: AppRoutes.biometricLock,
      // Sin guard: la pantalla valida/renueva la sesion por su cuenta.
      page: () => const BiometricLockScreen(),
    ),

    // ── Home / Dashboard ─────────────────────────────────────────
    GetPage(
      name: AppRoutes.home,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const HomeScreen(),
    ),
    GetPage(
      name: AppRoutes.entityHome,
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const EntityShellScreen(),
    ),
    GetPage(
      name: AppRoutes.biomedHome,
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const BiomedShellScreen(),
    ),
    GetPage(
      name: AppRoutes.dashboard,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const DashboardScreen(),
    ),
    GetPage(
      name: AppRoutes.athleteDashboard,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const AthleteDashboardScreen(),
    ),
    GetPage(
      name: AppRoutes.notifications,
      middlewares: _gated,
      page: () => const NotificationsScreen(),
    ),
    GetPage(
      name: AppRoutes.teams,
      middlewares: _gated,
      page: () => const TeamsScreen(),
    ),
    GetPage(
      name: AppRoutes.teamForm,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachTeams)],
      page: () {
        final team = Get.arguments is Team ? Get.arguments as Team : null;
        return TeamFormScreen(team: team);
      },
    ),
    GetPage(
      name: AppRoutes.profile,
      middlewares: _gated,
      page: () => const ProfileScreen(),
    ),
    GetPage(
      name: AppRoutes.evaluations,
      middlewares: _gated,
      // El atleta no crea evaluaciones: EvaluationsScreen le muestra las suyas.
      page: () => const EvaluationsScreen(),
    ),
    GetPage(
      name: AppRoutes.athleteTraining,
      // Opción del menú del atleta: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.athleteCalendar)],
      page: () => const TrainingHubScreen(),
    ),
    GetPage(
      name: AppRoutes.myEvaluations,
      // Opción del menú del atleta: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const AthleteEvaluationsScreen(),
    ),
    GetPage(
      name: AppRoutes.statistics,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard((a) => FeatureKeys.statistics(isAthlete: a))],
      page: () => const StatisticsScreen(),
    ),
    GetPage(
      name: AppRoutes.forceTestModule,
      middlewares: [..._gated, CoachOnlyGuard(), FeatureGuard.fixed(FeatureKeys.coachEvalStrength)],
      page: () => const TestForcePanelScreen(),
    ),
    GetPage(
      name: AppRoutes.directionTestModule,
      middlewares: [..._gated, CoachOnlyGuard(), FeatureGuard.fixed(FeatureKeys.coachEvalDirection)],
      page: () => const TestDirectionPanelScreen(),
    ),
    GetPage(
      name: AppRoutes.saremasTestModule,
      middlewares: [..._gated, CoachOnlyGuard(), FeatureGuard.fixed(FeatureKeys.coachEvalSaremas)],
      page: () => const SaremasPanelScreen(),
    ),

    // ── Pantallas que reciben argumentos ──────────────────────────
    GetPage(
      name: AppRoutes.athletes,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachAthletes)],
      // Los argumentos se leen de la propia ruta: al llegar desde el menu
      // (que reemplaza la pila) Get.arguments puede no estar actualizado.
      // Sin argumentos se usa el equipo seleccionado.
      page: () => Builder(builder: (context) {
        final raw = ModalRoute.of(context)?.settings.arguments ?? Get.arguments;
        final args = raw is Map ? raw : null;
        final team =
            Provider.of<TeamProvider>(context, listen: false).selectedTeam;
        return AthletesScreen(
          teamName: (args?['teamName'] as String?) ?? team?.nameTeam ?? 'tablero.sinEquipo'.tr,
          teamFlag: (args?['teamFlag'] as String?) ?? '',
          teamSubtitle: (args?['teamSubtitle'] as String?) ?? team?.country ?? '',
          openInvite: args?['openInvite'] == true,
        );
      }),
    ),
    GetPage(
      name: AppRoutes.athleteProfile,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachAthletes)],
      page: () {
        final athlete = Get.arguments as Athlete;
        return AthleteProfileScreen(athlete: athlete);
      },
    ),
    GetPage(
      name: AppRoutes.athleteSelection,
      middlewares: [..._gated, CoachOnlyGuard()],
      page: () {
        final evaluationType = Get.arguments as String? ?? 'strength';
        return AthleteSelectionScreen(evaluationType: evaluationType);
      },
    ),
    GetPage(
      name: AppRoutes.strengthTest,
      middlewares: [..._gated, CoachOnlyGuard()],
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return StrengthTestScreen(
          evaluationType: args?['evaluationType'] ?? 'strength',
          athletes: args?['athletes'] ?? [],
        );
      },
    ),
    GetPage(
      name: AppRoutes.testStatistics,
      middlewares: _gated,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return TestStatisticsScreen(
          evaluationType: args?['evaluationType'] ?? 'strength',
          athletes: args?['athletes'] ?? [],
          results: args?['results'] ?? {},
        );
      },
    ),

    // ── Macrociclos ──────────────────────────────────────────────
    GetPage(
      name: AppRoutes.macrocycles,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachMacrocycles)],
      page: () => const MacrocycleListScreen(),
    ),
    GetPage(
      name: AppRoutes.macrocycleBuilder,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachMacrocycles)],
      page: () => const MacrocycleBuilderScreen(),
    ),
    GetPage(
      name: AppRoutes.macrocycleDetail,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachMacrocycles)],
      page: () {
        final macrocycle = Get.arguments as Macrocycle;
        return MacrocycleDetailScreen(macrocycle: macrocycle);
      },
    ),

    // ── Sesiones de Entrenamiento ────────────────────────────────
    GetPage(
      name: AppRoutes.trainingSessions,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachTraining)],
      page: () {
        final microcycle = Get.arguments as Microcycle;
        return TrainingSessionListScreen(microcycle: microcycle);
      },
    ),
    GetPage(
      name: AppRoutes.trainingSessionDetail,
      middlewares: [..._gated, FeatureGuard((a) => a ? FeatureKeys.athleteCalendar : FeatureKeys.coachTraining)],
      page: () {
        final sessionId = Get.arguments as String;
        return _SessionByRole(sessionId: sessionId);
      },
    ),
    GetPage(
      name: AppRoutes.trainingSessionForm,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachTraining)],
      page: () {
        final args = Get.arguments as Map<String, dynamic>;
        final session = args['session'] as TrainingSession?;
        final microcycleId = args['microcycleId'] as String;
        // Nueva sesión: el mismo planificador de la semana, solo para ese día.
        if (session == null) {
          return MicroPlannerScreen(
            microcycleId: microcycleId,
            initialDay: MicroPlannerScreen.dayKey(args['dayOfWeek'] as String?) ??
                MicroPlannerScreen.defaultDay(args['weekStart'] as DateTime?),
            title: 'microPlanner.nuevaSesion'.tr,
          );
        }
        // Editar: el planificador con lo que la sesión tiene hoy (solo si no ha empezado).
        return MicroPlannerScreen(
          microcycleId: microcycleId,
          initialDay: MicroPlannerScreen.dayKey(session.dayOfWeek) ??
              MicroPlannerScreen.dayKey(args['dayOfWeek'] as String?) ??
              MicroPlannerScreen.defaultDay(null),
          sessionId: session.trainingSessionId,
          title: 'microPlanner.editarSesion'.tr,
        );
      },
    ),

    // ── Microciclo Overview (acceso directo) ─────────────────────
    GetPage(
      name: AppRoutes.microcycleOverview,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachTraining)],
      page: () => const MicrocycleOverviewScreen(),
    ),

    // ── Comunidad (feed) ─────────────────────────────────────────
    GetPage(
      name: AppRoutes.community,
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const CommunityScreen(),
    ),

    // ── Calibración de boccias (atleta BC3) ──────────────────────
    GetPage(
      name: AppRoutes.bocciaBalls,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const BocciaCalibrationScreen(),
    ),

    // ── Días de entrenamiento del atleta (guía para el entrenador) ──
    GetPage(
      name: AppRoutes.availability,
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () => const AvailabilityScreen(),
    ),

    // ── Entrenamientos en vivo (entrenador) ──────────────────────
    GetPage(
      name: AppRoutes.liveTrainings,
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.coachTraining)],
      page: () => LiveTrainingsScreen(focusSessionId: Get.arguments is String ? Get.arguments as String : null),
    ),

    // ── Calendario del atleta ────────────────────────────────────
    GetPage(
      name: AppRoutes.athleteCalendar,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.athleteCalendar)],
      page: () => const AthleteSessionCalendarScreen(),
    ),

    // ── Onboarding (intro) ───────────────────────────────────────
    GetPage(
      name: AppRoutes.onboardingIntro,
      middlewares: _gated,
      page: () => const OnboardingIntroScreen(),
    ),

    // ── Mapa corporal interactivo ────────────────────────────────
    GetPage(
      name: AppRoutes.bodyMap,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard((a) => FeatureKeys.bodyMap(isAthlete: a))],
      page: () => const BodyMapScreen(),
    ),

    // ── Bienestar (cuestionario diario McLean 2010) ──────────────
    GetPage(
      name: AppRoutes.wellnessGate,
      middlewares: RouteGuards.authenticated,
      page: () => const WellnessGateScreen(),
    ),
    GetPage(
      name: AppRoutes.wellnessQuestionnaire,
      middlewares: RouteGuards.authenticated,
      page: () {
        final args = Get.arguments;
        return WellnessQuestionnaireScreen(
          args: args is WellnessQuestionnaireArgs
              ? args
              : const WellnessQuestionnaireArgs.self(),
        );
      },
    ),
    GetPage(
      name: AppRoutes.wellnessResult,
      middlewares: RouteGuards.authenticated,
      page: () {
        final args = Get.arguments;
        // Sin argumentos (p. ej. recarga en web) se muestra el historial.
        return args is WellnessResultArgs
            ? WellnessResultScreen(args: args)
            : const WellnessHistoryScreen();
      },
    ),
    GetPage(
      name: AppRoutes.competitions,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: _gated,
      page: () {
        final args = Get.arguments;
        // Las de una entidad no dependen del plan del entrenador.
        if (args is CompetitionsArgs) return CompetitionsScreen(args: args);
        return FeatureLockedView(
          keyFor: (_) => FeatureKeys.coachCompetitions,
          fullPage: true,
          child: const CompetitionsScreen(),
        );
      },
    ),
    GetPage(
      name: AppRoutes.myCompetitions,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.athleteCompetitions)],
      page: () => const MyCompetitionsScreen(),
    ),
    GetPage(
      name: AppRoutes.ranking,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard((a) => FeatureKeys.ranking(isAthlete: a))],
      page: () => const RankingScreen(),
    ),
    GetPage(
      name: AppRoutes.achievements,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard.fixed(FeatureKeys.athleteAchievements)],
      page: () {
        final args = Get.arguments;
        return AchievementsScreen(
            args: args is AchievementsArgs ? args : null);
      },
    ),
    GetPage(
      name: AppRoutes.wellnessHistory,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [..._gated, FeatureGuard((a) => FeatureKeys.wellness(isAthlete: a))],
      page: () {
        final args = Get.arguments;
        return WellnessHistoryScreen(
            args: args is WellnessHistoryArgs ? args : null);
      },
    ),
    GetPage(
      name: AppRoutes.teamWellness,
      // Opción del menú: cambia sin animación (ver MenuNavigation).
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
      middlewares: [
        ...RouteGuards.withRoles(const [AppRoles.coach, AppRoles.admin]),
        FeatureGuard.fixed(FeatureKeys.coachWellnessTeam),
      ],
      page: () => const TeamWellnessSummaryScreen(),
    ),
  ];
}

/// El atleta abre su sesión en el reproductor (solo la ve o la ejecuta); el
/// entrenador, en el detalle con sus opciones de edición. Las notificaciones de
/// sesión y de feedback llegan a esta misma ruta para los dos roles.
class _SessionByRole extends StatelessWidget {
  final String sessionId;
  const _SessionByRole({required this.sessionId});

  @override
  Widget build(BuildContext context) {
    final athlete = context.watch<SessionProvider>().session?.isAthlete ?? false;
    return athlete
        ? TrainingPlayerScreen(sessionId: sessionId)
        : TrainingSessionDetailScreen(sessionId: sessionId);
  }
}
