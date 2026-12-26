import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import '../../shared/widgets/stats_layout.dart';
import 'package:provider/provider.dart';
import 'athlete_session_calendar_screen.dart';
import '../../../shared/widgets/setup_progress_card.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../core/utils/menu_navigation.dart';
import '../../../core/features/feature_guard.dart';
import '../../../core/features/feature_keys.dart';
import '../../../data/models/training_session.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/statistics_provider.dart';
import '../../../data/providers/athlete_session_provider.dart';
import '../../../data/providers/onboarding_provider.dart';
import '../../onboarding/views/onboarding_intro_screen.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/feature_tour.dart';
import '../../../shared/widgets/home_tour.dart';
import '../widgets/athlete_home_summary.dart';
import '../widgets/my_ranking_card.dart';

import '../../../shared/widgets/notification_ui.dart';
import '../../../core/theme/app_dimens.dart';
import '../../shared/widgets/new_user_home.dart';
import '../../coach/widgets/coach_dashboard_widgets.dart';
import '../../../shared/widgets/pending_sync_banner.dart';
import '../../../shared/widgets/upcoming_competitions_card.dart';
/// Dashboard específico para el rol de **atleta**.
///
/// Tiene la misma estructura visual que [DashboardScreen] (coach) pero con:
/// - Título «Panel Deportista».
/// - Estadísticas orientadas al rendimiento personal.
/// - Acciones rápidas relevantes para un atleta.
/// - El [TeamEndDrawer] sin la sección de administración.
/// - El [AppDrawer] con opciones limitadas para el atleta.
class AthleteDashboardScreen extends StatefulWidget {
  final String parentLabel;
  const AthleteDashboardScreen({
    super.key,
    this.parentLabel = 'Panel Deportista',
  });

  @override
  State<AthleteDashboardScreen> createState() => _AthleteDashboardScreenState();
}

class _AthleteDashboardScreenState extends State<AthleteDashboardScreen> {

  // 0 = Inicio (Dashboard), 1 = Mi Calendario
  int _selectedIndex = 0;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // ── Datos del dashboard del atleta desde la API ─────────────────────
  // ── Recorrido de bienvenida del inicio ──────────────────────────────
  final _tourKeys = HomeTourKeys();
  final _homeScroll = ScrollController();

  /// Ya se cargaron equipos y datos: recién ahí se sabe si es usuario nuevo.
  bool _homeReady = false;

  HomeTour get _homeTour {
    final newUser = _isNewUser;
    String name() => context.read<SessionProvider>().session?.firstName ?? '';
    bool persistent() => AppScaffold.usesPersistentDrawer(context);
    return HomeTour(
      id: newUser ? 'atleta_inicio_nuevo' : 'atleta_inicio',
      keys: _tourKeys,
      scroll: _homeScroll,
      steps: () => newUser
          ? HomeTourSteps.newUser(_tourKeys, coach: false, firstName: name(), persistentMenu: persistent())
          : HomeTourSteps.athlete(_tourKeys, firstName: name(), persistentMenu: persistent()),
      ready: _homeReady,
    );
  }

  @override
  void dispose() {
    _homeScroll.dispose();
    super.dispose();
  }

  bool get _isNewUser {
    final session = context.read<SessionProvider>().session;
    if (session == null) return true;
    final steps = context.read<OnboardingProvider>().stepsFor(
          session: session,
          teamProvider: context.read<TeamProvider>(),
          statsProvider: context.read<StatisticsProvider>(),
        );
    return context.read<OnboardingProvider>().showSetup(steps);
  }

  /// Pestaña inicial pedida por el menú (p. ej. Evaluaciones / Mi
  /// Calendario desde otra sección). Solo se aplica una vez.
  bool _initialTabApplied = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialTabApplied) return;
    _initialTabApplied = true;
    _selectedIndex = DashboardTab.initialIndexOf(context);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _loadAthleteSessions();
      final intro = maybeShowOnboardingIntro(context);
      await Future.wait([_loadTeams(), _loadAthleteDashboard(), intro]);
      // Con los datos ya cargados se sabe si de verdad faltan pasos.
      if (!mounted) return;
      setState(() => _homeReady = true);
      final session = context.read<SessionProvider>().session;
      if (session == null) return;
      await context.read<OnboardingProvider>().markSetupStartedIfPending(
            session: session,
            teamProvider: context.read<TeamProvider>(),
            statsProvider: context.read<StatisticsProvider>(),
          );
    });
  }

  Future<void> _loadTeams() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    final teamProvider = context.read<TeamProvider>();
    await teamProvider.fetchTeams(session.userId);
  }

  Future<void> _loadAthleteDashboard() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    final stats = context.read<StatisticsProvider>();
    await stats.fetchAthleteFullDashboard(session.userId);
  }

  Future<void> _loadAthleteSessions() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    await context
        .read<AthleteSessionProvider>()
        .loadAthletesSessions(session.userId);
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.watch<TeamProvider>();
    // Watch statistics for reactive updates
    context.watch<StatisticsProvider>();
    final selected = teamProvider.selectedTeam;
    final selectedName = selected?.nameTeam ?? 'tablero.sinEquipo'.tr;
    final selectedCountry = selected?.country ?? '';

    return AppScaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        key: _tourKeys.bar,
        // Inicio: en escritorio el menú lateral es fijo; sin esto la barra
        // muestra «volver» hacia la pantalla anterior al login.
        automaticallyImplyLeading: !AppScaffold.usesPersistentDrawer(context),
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: TeamSelectorChip(
          chipKey: _tourKeys.team,
          teamName: selectedName,
          teamFlag: selected?.flag ?? '',
          teamSubtitle: selectedCountry,
          teamImageUrl: selected?.image,
          // Sin equipo: la invitación del entrenador llega a notificaciones.
          emptyAction: 'tablero.unirteEquipo'.tr,
          onTap: selected != null
              ? () => _scaffoldKey.currentState?.openEndDrawer()
              : () => Navigator.of(context).pushNamed('/notifications'),
        ),
        actions: [
          if (_selectedIndex == 0 && _homeReady)
            FeatureTourButton(onPressed: () => _homeTour.start(context)),
          _buildNotificationButton(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      drawer: AppDrawer(
        key: _tourKeys.menu,
        activeRoute: _selectedIndex == 1
            ? AppDrawerRoute.miCalendario
            : AppDrawerRoute.inicio,
        teamName: selectedName,
        teamFlag: '',
        onHomeSelected: () => setState(() => _selectedIndex = 0),
        onCalendarSelected: () => setState(() => _selectedIndex = 1),
      ),
      endDrawer: TeamEndDrawer(
        showAdminSection: false,
        onTeamSelected: (team) {
          teamProvider.selectTeam(team);
        },
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: _selectedIndex == 1
            // Mi Calendario depende del plan: si no lo incluye, candado.
            ? FeatureLockedView(
                keyFor: (_) => FeatureKeys.athleteCalendar,
                child: const AthleteSessionCalendarScreen(embedded: true),
              )
            : _buildMobileLayout(),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // WIDGETS
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildNotificationButton() =>
      NotificationBell();

  Widget _buildMobileLayout() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final content = SingleChildScrollView(
      controller: _homeScroll,
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + bottomPadding),
      child: ResponsiveUtils.constrainedContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpace.s8),
            // Evaluaciones guardadas sin conexión, pendientes de enviarse.
            const PendingSyncBanner(),
            _isNewUser ? _buildEmptyStateContent() : _buildContent(),
          ],
        ),
      ),
    );
    // Con datos, el recorrido lo lanza el resumen cuando termina de cargar.
    if (!_isNewUser) return content;
    final tour = _homeTour;
    return FeatureTourAutoStart(id: tour.id, ready: tour.ready, steps: tour.steps, scroll: tour.scroll, child: content);
  }

  // ════════════════════════════════════════════════════════════════════════════
  // CONTENIDO CON DATOS
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpace.s8),
        // ── Saludo ─────────────────────────────────────────────────
        Builder(builder: (context) {
          final firstName =
              context.watch<SessionProvider>().session?.firstName ?? 'tablero.usuario'.tr;
          return Text(
            'tablero.hola'.trParams({'nombre': firstName}),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textStrong,
                ),
          );
        }),
        const SizedBox(height: AppSpace.s4),
        Text(
          'tablero.resumenAtleta'.tr,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s20),
        // Competencias a las que me convocaron (toca para verlas).
        const UpcomingCompetitionsCard(athlete: true),
        // Mi puesto mundial y nacional.
        const MyRankingCard(),

        // ── Hoy, racha, indicadores, semana, bienestar, progreso, perfil de fuerza,
        //    próximas sesiones, logros y consejo ──
        AthleteHomeSummarySection(
          upcoming: KeyedSubtree(key: _tourKeys.sessions, child: _buildUpcomingSessionsSection()),
          tour: _homeTour,
        ),
        const SizedBox(height: AppSpace.s24),
      ],
    );
  }

  // ── Próximas Sesiones ────────────────────────────────────────────────

  Widget _buildUpcomingSessionsSection() {
    final sessionProvider = context.watch<AthleteSessionProvider>();
    final upcoming = sessionProvider.upcomingSessions.take(3).toList();

    // Tarjeta con el título adentro, como el resto del inicio.
    return StatsCard(
      title: 'tablero.proximasSesiones'.tr,
      subtitle: 'tablero.proximasSesionesSub'.tr,
      action: TextButton(
        onPressed: () => setState(() => _selectedIndex = 1),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 36),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
          visualDensity: VisualDensity.compact,
        ),
        child: Text('tablero.verCalendario'.tr,
            style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.primary)),
      ),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sessionProvider.isLoading)
          Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpace.s20),
              child: CircularProgressIndicator(
                color: AppColors.primary,
                strokeWidth: 2,
              ),
            ),
          )
        else if (upcoming.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary10,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Symbols.event_available_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'tablero.sinSesiones'.tr,
                        style: TextStyle(
                          fontSize: AppType.body,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      SizedBox(height: AppSpace.s2),
                      Text(
                        'tablero.sinSesionesSub'.tr,
                        style: TextStyle(
                          fontSize: AppType.label,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: [
              for (int i = 0; i < upcoming.length; i++) ...[
                _upcomingSessionItem(upcoming[i]),
                if (i < upcoming.length - 1)
                  Divider(color: AppColors.border, height: 1, indent: 52),
              ],
            ],
          ),
      ],
      ),
    );
  }

  Widget _upcomingSessionItem(AthleteSessionSummary session) {
    final scheduledDate = AthleteSessionProvider.scheduledDateOf(session);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sessionDay =
        DateTime(scheduledDate.year, scheduledDate.month, scheduledDate.day);
    final diff = sessionDay.difference(today).inDays;

    String dateLabel;
    if (diff == 0) {
      dateLabel = 'tablero.hoy'.tr;
    } else if (diff == 1) {
      dateLabel = 'tablero.manana'.tr;
    } else if (diff < 7) {
      dateLabel = 'tablero.enDias'.trParams({'n': '$diff'});
    } else {
      dateLabel = '${scheduledDate.day}/${scheduledDate.month}';
    }

    return InkWell(
      onTap: () {
        Navigator.of(context).pushNamed(
          '/training-session-detail',
          arguments: session.trainingSessionId,
        );
      },
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary10,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Symbols.fitness_center_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${session.dayOfWeek ?? 'qa.sesion'.tr} · ${session.duration} min',
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    '${session.macrocycleName ?? 'tablero.macrociclo'.tr} · Micro ${session.microcycleNumber}',
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
              decoration: BoxDecoration(
                color: diff == 0 ? AppColors.primary10 : AppColors.background,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                dateLabel,
                style: TextStyle(
                  fontSize: AppType.caption,
                  fontWeight: FontWeight.bold,
                  color: diff == 0 ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Mi Rendimiento (resumen visual) ────────────────────────────────────

  // ── Actividad reciente ─────────────────────────────────────────────────

  // ════════════════════════════════════════════════════════════════════════════
  // EMPTY STATE (atleta nuevo)
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildEmptyStateContent() {
    final session = context.watch<SessionProvider>().session;
    final later = 'tablero.trasPrimeraEval'.tr;
    return NewUserHome(
      tourKeys: _tourKeys,
      firstName: session?.firstName ?? '',
      setupCard: _buildSetupCard(),
      // Competencias a las que me convocaron (toca para verlas).
      belowGreeting: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [UpcomingCompetitionsCard(athlete: true), MyRankingCard()],
      ),
      tip: 'tablero.tipAtleta'.tr,
      previewKpis: [
        CoachKpi(Symbols.event_available_rounded, AppColors.primary, 'tablero.sesionesDelMes'.tr, '0', 'tablero.sinSesionesTodavia'.tr),
        CoachKpi(Symbols.fitness_center_rounded, AppColors.chart3, 'tablero.fuerza'.tr, '—', later),
        CoachKpi(Symbols.explore_rounded, AppColors.chart2, 'tablero.direccion'.tr, '—', later),
        CoachKpi(Symbols.insights_rounded, AppColors.chart6, 'SAREMAS+', '—', later),
      ],
    );
  }

  // ── Onboarding (atleta) ────────────────────────────────────────────────

  Widget _buildSetupCard() {
    final session = context.watch<SessionProvider>().session;
    if (session == null) return const SizedBox.shrink();
    final onboarding = context.watch<OnboardingProvider>();
    final steps = onboarding.stepsFor(
      session: session,
      teamProvider: context.watch<TeamProvider>(),
      statsProvider: context.watch<StatisticsProvider>(),
    );
    return SetupProgressCard(
      steps: steps,
      actions: {
        'account': const SetupStepAction(Symbols.check_circle_rounded),
        'profile': SetupStepAction(
          Symbols.person_outline_rounded,
          () => Navigator.of(context).pushNamed('/profile'),
        ),
        'team': SetupStepAction(
          Symbols.group_add_rounded,
          () => Navigator.of(context).pushNamed('/notifications'),
        ),
      },
      onClose: onboarding.closeSetup,
      onGoToEvaluations: () {
        onboarding.closeSetup();
        Navigator.of(context).pushNamed('/my-evaluations');
      },
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // HELPERS
  // ════════════════════════════════════════════════════════════════════════════

}
