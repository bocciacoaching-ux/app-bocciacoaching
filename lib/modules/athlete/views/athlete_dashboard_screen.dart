import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'athlete_session_calendar_screen.dart';
import '../../../shared/widgets/notifications_bottom_sheet.dart';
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
import '../../../shared/widgets/adaptive_layout.dart';
import '../../wellness/widgets/wellness_today_card.dart';
import '../widgets/training_streak_card.dart';

import '../../../shared/widgets/notification_ui.dart';
import '../../../core/theme/app_dimens.dart';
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
  bool get _isNewUser {
    final session = context.read<SessionProvider>().session;
    if (session == null) return true;
    final steps = context.read<OnboardingProvider>().stepsFor(
          session: session,
          teamProvider: context.read<TeamProvider>(),
          statsProvider: context.read<StatisticsProvider>(),
        );
    return !context.read<OnboardingProvider>().isComplete(steps);
  }

  // Stats personales desde la API
  int get _totalEvaluations =>
      (context.read<StatisticsProvider>().athleteDashboard?['totalEvaluations']
              as num?)
          ?.toInt() ??
      0;
  double get _avgEffectiveness =>
      (context.read<StatisticsProvider>().athleteDashboard?['avgEffectiveness']
              as num?)
          ?.toDouble() ??
      0.0;
  int get _completedSessions =>
      (context.read<StatisticsProvider>().athleteDashboard?['completedSessions']
              as num?)
          ?.toInt() ??
      0;

  // Evaluaciones recientes desde la API
  List<Map<String, dynamic>> get _recentActivity {
    final dashboard = context.read<StatisticsProvider>().athleteDashboard;
    final recent = dashboard?['recentEvaluations'];
    if (recent is! List || recent.isEmpty) return [];
    return recent.map<Map<String, dynamic>>((e) {
      final item = e as Map<String, dynamic>;
      return {
        'type': 'evaluation',
        'title': item['testType'] ?? 'Evaluación',
        'subtitle': '${item['score'] ?? ''}% efectividad',
        'time': item['date'] ?? '',
        'icon': Icons.check_circle_outline,
        'color': AppColors.primary,
      };
    }).toList();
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTeams();
      _loadAthleteDashboard();
      _loadAthleteSessions();
      maybeShowOnboardingIntro(context);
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
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: TeamSelectorChip(
          teamName: selectedName,
          teamFlag: '',
          teamSubtitle: selectedCountry,
          teamImageUrl: selected?.image,
          onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
        ),
        actions: [
          _buildNotificationButton(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      drawer: AppDrawer(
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
      NotificationBell(onPressed: () => showNotificationsBottomSheet(context));

  Widget _buildMobileLayout() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + bottomPadding),
      child: ResponsiveUtils.constrainedContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpace.s8),
            // Semaforo del cuestionario de bienestar de hoy.
            const WellnessTodayCard(),
            _isNewUser ? _buildEmptyStateContent() : _buildContent(),
          ],
        ),
      ),
    );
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

        // ── Estadísticas personales ─────────────────────────────────
        _buildStatsGrid(),
        const SizedBox(height: AppSpace.s20),

        // ── Acciones rápidas ────────────────────────────────────────
        // ── Racha de entrenamiento ─────────────────────────────────
        const TrainingStreakCard(),
        const SizedBox(height: AppSpace.s16),

        _buildQuickActions(),
        const SizedBox(height: AppSpace.s20),

        // ── Mi rendimiento + próximas sesiones ──────────────────────
        // En pantallas anchas se muestran en dos columnas.
        TwoColumnSection(
          left: _buildMyPerformanceSection(),
          right: _buildUpcomingSessionsSection(),
        ),
        const SizedBox(height: AppSpace.s20),

        // ── Actividad reciente ──────────────────────────────────────
        _buildRecentActivitySection(),
        const SizedBox(height: AppSpace.s24),
      ],
    );
  }

  Widget _buildStatsGrid() {
    final sessionProv = context.watch<AthleteSessionProvider>();
    final upcomingCount = sessionProv.upcomingSessions.length;

    return AdaptiveStatGrid(
      itemHeight: 116,
      crossAxisCount: ResponsiveUtils.valueByDevice<int>(
        context,
        mobile: 2,
        tablet: 3,
        desktop: 4,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpace.s12,
      crossAxisSpacing: AppSpace.s12,
      childAspectRatio: ResponsiveUtils.valueByDevice<double>(
        context,
        mobile: 1.4,
        tablet: 1.6,
        desktop: 1.8,
      ),
      children: [
        _statCard(
          icon: Icons.calendar_today_outlined,
          label: 'Próximas Sesiones',
          value: '$upcomingCount',
          color: AppColors.primary,
          bgColor: AppColors.primary10,
        ),
        _statCard(
          icon: Icons.trending_up_rounded,
          label: 'Efectividad Prom.',
          value: '${_avgEffectiveness.toStringAsFixed(1)}%',
          color: AppColors.chart2Text,
          bgColor: AppColors.chart2Bg,
        ),
        _statCard(
          icon: Icons.fitness_center_rounded,
          label: 'Sesiones Completadas',
          value: '$_completedSessions',
          color: AppColors.primary,
          bgColor: AppColors.primary10,
        ),
        _statCard(
          icon: Icons.assignment_outlined,
          label: 'Evaluaciones',
          value: '$_totalEvaluations',
          color: AppColors.info,
          bgColor: AppColors.infoBg,
        ),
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
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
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

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Acciones Rápidas'),
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            Expanded(
              child: _quickActionButton(
                icon: Icons.bar_chart_outlined,
                label: 'Mis\nEstadísticas',
                color: AppColors.primary,
                bgColor: AppColors.primary10,
                onTap: () => Navigator.of(context).pushNamed('/statistics'),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _quickActionButton(
                icon: Icons.calendar_month_outlined,
                label: 'Mi\nCalendario',
                color: AppColors.primary70,
                bgColor: AppColors.primary20,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _quickActionButton(
                icon: Icons.insights_outlined,
                label: 'Mis\nEvaluaciones',
                color: AppColors.info,
                bgColor: AppColors.infoBg,
                onTap: () => Navigator.of(context).pushNamed('/my-evaluations'),
              ),
            ),
          ],
        ),
      ],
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
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(12),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Próximas Sesiones', actionLabel: 'Ver calendario',
            onAction: () {
          setState(() => _selectedIndex = 1);
        }),
        const SizedBox(height: AppSpace.s12),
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
          Container(
            padding: const EdgeInsets.all(AppSpace.s20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary10,
                    borderRadius: BorderRadius.circular(12),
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
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                for (int i = 0; i < upcoming.length; i++) ...[
                  _upcomingSessionItem(upcoming[i]),
                  if (i < upcoming.length - 1)
                    Divider(color: AppColors.border, height: 1, indent: 68),
                ],
              ],
            ),
          ),
      ],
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
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary10,
                borderRadius: BorderRadius.circular(10),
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
                borderRadius: BorderRadius.circular(8),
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

  Widget _buildMyPerformanceSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Mi Rendimiento', actionLabel: 'Ver detalle',
            onAction: () {
          Navigator.of(context).pushNamed('/statistics');
        }),
        const SizedBox(height: AppSpace.s12),
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              _performanceRow(
                label: 'Efectividad general',
                value: '72.3%',
                progress: 0.723,
                color: AppColors.primary,
              ),
              Divider(color: AppColors.border, height: 20),
              _performanceRow(
                label: 'Precisión de dirección',
                value: '68.1%',
                progress: 0.681,
                color: AppColors.primary,
              ),
              Divider(color: AppColors.border, height: 20),
              _performanceRow(
                label: 'Control de fuerza',
                value: '76.5%',
                progress: 0.765,
                color: AppColors.chart2,
              ),
            ],
          ),
        ),
      ],
    );
  }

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
          borderRadius: BorderRadius.circular(4),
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

  Widget _buildRecentActivitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Actividad Reciente'),
        const SizedBox(height: AppSpace.s12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              for (int i = 0; i < _recentActivity.length; i++) ...[
                _activityItem(_recentActivity[i]),
                if (i < _recentActivity.length - 1)
                  Divider(color: AppColors.border, height: 1, indent: 68),
              ],
            ],
          ),
        ),
      ],
    );
  }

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
              borderRadius: BorderRadius.circular(10),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpace.s8),
        Text(
          '¡Bienvenido a Boccia Coaching! 🎉',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.textStrong,
              ),
        ),
        const SizedBox(height: AppSpace.s4),
        Text(
          'Comienza a configurar tu perfil y tus evaluaciones',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s24),

        // ── Onboarding progress ─────────────────────────────────────
        _buildOnboardingProgress(),
        const SizedBox(height: AppSpace.s24),

        // ── Pasos para empezar ──────────────────────────────────────
        _buildGettingStartedSteps(),
        const SizedBox(height: AppSpace.s24),

        // ── Info card ───────────────────────────────────────────────
        _buildWaitingCard(),
        const SizedBox(height: AppSpace.s24),

        // ── Empty stats ─────────────────────────────────────────────
        _buildEmptyStatsGrid(),
        const SizedBox(height: AppSpace.s24),

        // ── Tip ─────────────────────────────────────────────────────
        _buildTipCard(),
        const SizedBox(height: AppSpace.s24),
      ],
    );
  }

  // ── Onboarding (atleta) ────────────────────────────────────────────────

  Widget _buildOnboardingProgress() {
    final session = context.watch<SessionProvider>().session;
    if (session == null) return const SizedBox.shrink();
    final onboarding = context.watch<OnboardingProvider>();
    final steps = onboarding.stepsFor(
      session: session,
      teamProvider: context.watch<TeamProvider>(),
      statsProvider: context.watch<StatisticsProvider>(),
    );
    final completed = onboarding.completedCount(steps);
    final total = steps.length;
    final pct = total == 0 ? 0 : (completed / total * 100).round();

    return Container(
      padding: const EdgeInsets.all(AppSpace.s20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary10,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.rocket_launch_rounded,
                    color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu progreso de configuración',
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textStrong,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(
                      '$completed de $total pasos completados',
                      style: TextStyle(
                        fontSize: AppType.label,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                decoration: BoxDecoration(
                  color: AppColors.chart5Bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: FontWeight.bold,
                    color: AppColors.chart5Text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : completed / total,
              minHeight: 8,
              backgroundColor: AppColors.surfaceVariant,
              valueColor:
                  AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGettingStartedSteps() {
    final session = context.watch<SessionProvider>().session;
    if (session == null) return const SizedBox.shrink();
    final onboarding = context.watch<OnboardingProvider>();
    final steps = onboarding.stepsFor(
      session: session,
      teamProvider: context.watch<TeamProvider>(),
      statsProvider: context.watch<StatisticsProvider>(),
    );

    final visualByStepId = <String, Map<String, dynamic>>{
      'account': {
        'icon': Icons.check_circle_rounded,
        'color': AppColors.success,
        'onTap': null,
      },
      'team': {
        'icon': Icons.groups_2_outlined,
        'color': AppColors.primary,
        'onTap': () => Navigator.of(context).pushNamed('/notifications'),
      },
      'profile': {
        'icon': Icons.person_outline,
        'color': AppColors.primary70,
        'onTap': () => Navigator.of(context).pushNamed('/profile'),
      },
      'evaluation': {
        'icon': Icons.assignment_outlined,
        'color': AppColors.info,
        'onTap': () => Navigator.of(context).pushNamed('/my-evaluations'),
      },
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Primeros Pasos'),
        const SizedBox(height: AppSpace.s12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                _onboardingStepTile(
                  steps[i],
                  visual: visualByStepId[steps[i].id] ?? const {},
                ),
                if (i < steps.length - 1)
                  Divider(color: AppColors.border, height: 1, indent: 68),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _onboardingStepTile(
    OnboardingStep step, {
    required Map<String, dynamic> visual,
  }) {
    final completed = step.completed;
    final color = (visual['color'] as Color?) ?? AppColors.primary;
    final icon = (visual['icon'] as IconData?) ?? Icons.circle_outlined;
    final onTap = visual['onTap'] as VoidCallback?;

    return InkWell(
      onTap: completed ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: completed
                    ? AppColors.successBg
                    : color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: completed ? AppColors.success : color,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight: FontWeight.w600,
                      color: completed
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                      decoration:
                          completed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    step.subtitle,
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (completed)
              Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 22)
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Iniciar',
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitingCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary10,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.sports_rounded,
              color: AppColors.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: AppSpace.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Listo para entrenar',
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textStrong,
                  ),
                ),
                const SizedBox(height: AppSpace.s6),
                Text(
                  'Tu entrenador te asignará evaluaciones pronto. '
                  'Mientras tanto, revisa tu perfil.',
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStatsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Tu Resumen'),
        const SizedBox(height: AppSpace.s12),
        AdaptiveStatGrid(
          itemHeight: 122,
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpace.s12,
          crossAxisSpacing: AppSpace.s12,
          childAspectRatio: 1.3,
          children: [
            _emptyStatCard(
              icon: Icons.assignment_outlined,
              label: 'Evaluaciones',
              value: '0',
              color: AppColors.primary,
              bgColor: AppColors.primary10,
            ),
            _emptyStatCard(
              icon: Icons.trending_up_rounded,
              label: 'Efectividad',
              value: '—',
              color: AppColors.iconMuted,
              bgColor: AppColors.background,
            ),
            _emptyStatCard(
              icon: Icons.fitness_center_rounded,
              label: 'Sesiones',
              value: '0',
              color: AppColors.iconMuted,
              bgColor: AppColors.background,
            ),
            _emptyStatCard(
              icon: Icons.pending_actions_outlined,
              label: 'Pendientes',
              value: '0',
              color: AppColors.iconMuted,
              bgColor: AppColors.background,
            ),
          ],
        ),
      ],
    );
  }

  Widget _emptyStatCard({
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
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
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpace.s2),
          Text(
            label,
            maxLines: 1,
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

  Widget _buildTipCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.lightbulb_outline_rounded,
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
                  '💡 ¿Sabías que…?',
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textStrong,
                  ),
                ),
                const SizedBox(height: AppSpace.s6),
                Text(
                  'Puedes consultar tus estadísticas detalladas desde '
                  'el menú lateral o las acciones rápidas. Allí verás tu '
                  'progreso en cada tipo de evaluación.',
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // HELPERS
  // ════════════════════════════════════════════════════════════════════════════

  Widget _sectionHeader(String title,
      {String? actionLabel, VoidCallback? onAction}) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: AppType.bodyLg,
            fontWeight: FontWeight.bold,
            color: AppColors.textStrong,
          ),
        ),
        const Spacer(),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
      ],
    );
  }
}
