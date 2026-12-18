import 'package:flutter/material.dart';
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

import '../../../shared/widgets/notification_ui.dart';
import '../../../core/theme/app_dimens.dart';
import '../../shared/widgets/new_user_home.dart';
import '../../coach/widgets/coach_dashboard_widgets.dart';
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
    final selectedName = selected?.nameTeam ?? 'Sin equipo';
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
          emptyAction: 'Unirte a un equipo',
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
              context.watch<SessionProvider>().session?.firstName ?? 'Usuario';
          return Text(
            '¡Hola, $firstName! 👋',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textStrong,
                ),
          );
        }),
        const SizedBox(height: AppSpace.s4),
        Text(
          'Tu resumen personal de rendimiento',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s20),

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

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppType.title,
              fontWeight: FontWeight.bold,
              color: AppColors.textStrong,
            ),
          ),
          const SizedBox(height: AppSpace.s2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppType.caption,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s16, horizontal: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadow.sm,
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: AppSpace.s8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Próximas Sesiones ────────────────────────────────────────────────

  Widget _buildUpcomingSessionsSection() {
    final sessionProvider = context.watch<AthleteSessionProvider>();
    final upcoming = sessionProvider.upcomingSessions.take(3).toList();

    // Tarjeta con el título adentro, como el resto del inicio.
    return StatsCard(
      title: 'Próximas sesiones',
      subtitle: 'Lo que viene en tu calendario',
      action: TextButton(
        onPressed: () => setState(() => _selectedIndex = 1),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 36),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
          visualDensity: VisualDensity.compact,
        ),
        child: Text('Ver calendario',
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
                    Icons.event_available_outlined,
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
                        'Sin sesiones próximas',
                        style: TextStyle(
                          fontSize: AppType.body,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      SizedBox(height: AppSpace.s2),
                      Text(
                        'Tu entrenador te asignará sesiones pronto',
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
      dateLabel = 'Hoy';
    } else if (diff == 1) {
      dateLabel = 'Mañana';
    } else if (diff < 7) {
      dateLabel = 'En $diff días';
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
                Icons.fitness_center_rounded,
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
                    '${session.dayOfWeek ?? "Sesión"} · ${session.duration} min',
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    '${session.macrocycleName ?? 'Macrociclo'} · Micro ${session.microcycleNumber}',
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

  Widget _performanceRow({
    required String label,
    required String value,
    required double progress,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.bold,
                color: AppColors.textStrong,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  // ── Actividad reciente ─────────────────────────────────────────────────

  Widget _activityItem(Map<String, dynamic> item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (item['color'] as Color).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              item['icon'] as IconData,
              color: item['color'] as Color,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title'] as String,
                  style: TextStyle(
                    fontSize: AppType.bodySm,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpace.s2),
                Text(
                  item['subtitle'] as String,
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            item['time'] as String,
            style: TextStyle(
              fontSize: AppType.caption,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // EMPTY STATE (atleta nuevo)
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildEmptyStateContent() {
    final session = context.watch<SessionProvider>().session;
    const later = 'Tras tu primera evaluación';
    return NewUserHome(
      tourKeys: _tourKeys,
      firstName: session?.firstName ?? '',
      setupCard: _buildSetupCard(),
      tip: 'Desde el menú lateral puedes consultar tus estadísticas. '
          'Allí verás tu progreso en cada tipo de evaluación.',
      previewKpis: [
        CoachKpi(Icons.event_available_outlined, AppColors.primary, 'Sesiones del mes', '0', 'Sin sesiones todavía'),
        CoachKpi(Icons.fitness_center_rounded, AppColors.chart3, 'Fuerza', '—', later),
        CoachKpi(Icons.explore_outlined, AppColors.chart2, 'Dirección', '—', later),
        CoachKpi(Icons.insights_rounded, AppColors.chart6, 'SAREMAS+', '—', later),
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
        'account': const SetupStepAction(Icons.check_circle_rounded),
        'profile': SetupStepAction(
          Icons.person_outline,
          () => Navigator.of(context).pushNamed('/profile'),
        ),
        'team': SetupStepAction(
          Icons.group_add_outlined,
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
