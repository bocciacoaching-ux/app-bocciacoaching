import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/services/planning_names_service.dart';
import '../../shared/views/evaluations_screen.dart';
import '../../../shared/widgets/notifications_bottom_sheet.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/statistics_provider.dart';
import '../../../data/providers/onboarding_provider.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../core/utils/menu_navigation.dart';
import '../../onboarding/views/onboarding_intro_screen.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/adaptive_layout.dart';
import '../../../data/providers/notification_provider.dart';
import '../widgets/coach_team_home.dart';

import '../../../shared/widgets/notification_ui.dart';
import 'quizzes_screen.dart';
import '../../../core/features/feature_keys.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../../../core/theme/app_dimens.dart';
// Widget para el logo BOCCIA COACHING
class BocciaLogo extends StatelessWidget {
  final double size;
  final bool showText;

  const BocciaLogo({
    super.key,
    this.size = 56,
    this.showText = false,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/isologo-horizontal.png',
      semanticLabel: 'Boccia Coaching',
      height: size,
      // En modo oscuro el logo va en claro para que se lea sobre el fondo.
      color: AppColors.isDark ? AppColors.textStrong : null,
      colorBlendMode: BlendMode.srcIn,
      fit: BoxFit.contain,
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final String parentLabel;
  const DashboardScreen({super.key, this.parentLabel = 'Panel Coach'});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {

  // 0 = Inicio (Dashboard), 1 = Entrenamiento (Evaluaciones)
  int _selectedIndex = 0;

  // Helpers para obtener datos del equipo seleccionado desde el provider.
  String get _selectedTeam =>
      context.read<TeamProvider>().selectedTeam?.nameTeam ?? 'Sin equipo';
  String get _selectedFlag => '';
  String get _selectedSubtitle =>
      context.read<TeamProvider>().selectedTeam?.country ?? '';

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // ── Datos simulados del dashboard ──────────────────────────────────
  // Considera al usuario «nuevo» mientras no haya completado todos los
  // pasos de onboarding (configurar equipo, agregar atletas, primera
  // evaluación). Esto activa el empty-state guiado.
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

  // Stats desde la API (con fallback a 0)
  int get _totalAthletes =>
      (context.read<StatisticsProvider>().dashboardIndicators?['totalAthletes']
              as num?)
          ?.toInt() ??
      0;
  int get _totalEvaluations =>
      (context.read<StatisticsProvider>().dashboardIndicators?['totalEvaluations']
              as num?)
          ?.toInt() ??
      0;
  double get _avgEffectiveness =>
      (context.read<StatisticsProvider>().dashboardIndicators?['avgEffectiveness']
              as num?)
          ?.toDouble() ??
      0.0;
  int get _pendingEvaluations =>
      (context.read<StatisticsProvider>().dashboardIndicators?['pendingEvaluations']
              as num?)
          ?.toInt() ??
      0;

  // Actividad reciente desde la API
  List<Map<String, dynamic>> get _recentActivity {
    final tests = context.read<StatisticsProvider>().recentTests;
    if (tests.isEmpty) return [];
    return tests.map((t) {
      return <String, dynamic>{
        'type': 'evaluation',
        'title': t['testType'] ?? 'Evaluación',
        'subtitle': '${t['athleteName'] ?? ''} · ${t['effectiveness'] ?? ''}%',
        'time': t['date'] ?? '',
        'icon': Icons.check_circle_outline,
        'color': AppColors.primary,
      };
    }).toList();
  }

  // Atletas destacados desde la API
  List<Map<String, dynamic>> get _topAthletes {
    final top = context.read<StatisticsProvider>().topAthletes;
    if (top.isEmpty) return [];
    return top.map((a) {
      final name = a['athleteName'] as String? ?? 'Atleta';
      final initials = name.length >= 2
          ? name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').join()
          : name;
      return <String, dynamic>{
        'name': name,
        'initials': initials.toUpperCase(),
        'effectiveness': (a['effectiveness'] as num?)?.toDouble() ?? 0.0,
        'trend': ((a['trend'] as num?)?.toInt() ?? 0) >= 0 ? 'up' : 'down',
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
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      maybeShowOnboardingIntro(context);
      _loadNotifications();
      // Nombres de microciclos y mesociclos definidos en el back office.
      PlanningNamesService.instance.load();
      // Primero el equipo: así los indicadores se piden ya filtrados por él.
      await _loadTeams();
      if (mounted) _loadDashboardData();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadDashboardData();
    }
  }

  void _loadNotifications() {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    context.read<NotificationProvider>().fetchForUser(userId: session.userId, isCoach: session.isCoach);
  }

  Future<void> _loadTeams() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    final teamProvider = context.read<TeamProvider>();
    await teamProvider.fetchTeams(session.userId);
  }

  Future<void> _loadDashboardData() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    final coachId = session.userId;
    final teamId = context.read<TeamProvider>().selectedTeam?.teamId;
    final stats = context.read<StatisticsProvider>();
    await stats.fetchAllDashboardData(coachId: coachId, teamId: teamId);
    // Sincroniza el flag local con las APIs CoachHasEvaluations y recarga
    // las banderas de onboarding para reflejar el estado real del servidor.
    if (mounted) {
      final onboarding = context.read<OnboardingProvider>();
      await onboarding.loadFor(coachId);
      await onboarding.syncEvaluationFlagFrom(stats);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.watch<TeamProvider>();
    // Watch statistics for reactive updates
    context.watch<StatisticsProvider>();
    // Watch onboarding for reactive updates of progress card
    context.watch<OnboardingProvider>();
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
            ? AppDrawerRoute.evaluaciones
            : AppDrawerRoute.inicio,
        teamName: selectedName,
        teamFlag: '',
        onHomeSelected: () {
          setState(() => _selectedIndex = 0);
          _loadDashboardData();
        },
        onEvaluationsSelected: () => setState(() => _selectedIndex = 1),
      ),
      endDrawer: TeamEndDrawer(
        onTeamSelected: (team) {
          teamProvider.selectTeam(team);
        },
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: _selectedIndex == 1
            ? const EvaluationsBody()
            : _buildMobileLayout(),
      ),
    );
  }

  Widget _buildNotificationButton() =>
      NotificationBell(onPressed: () => showNotificationsBottomSheet(context));

  Widget _buildMobileLayout() {
    // Inicio con datos reales del equipo (GET /v1/teams/{id}/home). Si la
    // API aún no tiene ese endpoint, CoachTeamHome muestra el resumen anterior.
    if (!_isNewUser) {
      return ResponsiveUtils.constrainedContainer(
        maxWidth: 1440,
        child: CoachTeamHome(
          quickActions: _buildQuickActionsBar(),
          onOpenEvaluations: () => setState(() => _selectedIndex = 1),
          onRefresh: _loadDashboardData,
          fallback: _buildContent,
        ),
      );
    }
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + bottomPadding),
      child: ResponsiveUtils.constrainedContainer(
        child: _isNewUser ? _buildEmptyStateContent() : _buildContent(),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // CONTENIDO CON DATOS (usuario con evaluaciones)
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
          return Text('¡Hola, $firstName! 👋',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold, color: AppColors.textStrong));
        }),
        const SizedBox(height: AppSpace.s4),
        Text('Resumen general de tus atletas y actividades',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s20),

        // ── Tarjetas de estadísticas rápidas ────────────────────────
        _buildStatsGrid(),
        const SizedBox(height: AppSpace.s20),

        // ── Acciones rápidas ────────────────────────────────────────
        _buildQuickActions(),
        const SizedBox(height: AppSpace.s20),

        // ── Atletas destacados + actividad reciente ─────────────────
        // En pantallas anchas se muestran en dos columnas.
        TwoColumnSection(
          left: _buildTopAthletesSection(),
          right: _buildRecentActivitySection(),
        ),
        const SizedBox(height: AppSpace.s20),

        // ── Próximas evaluaciones ───────────────────────────────────
        _buildUpcomingSection(),
        const SizedBox(height: AppSpace.s24),
      ],
    );
  }

  Widget _buildStatsGrid() {
    final stats = context.watch<StatisticsProvider>();
    final hasEvals = stats.coachHasAnyEvaluations;
    final isLoading = stats.isLoadingCoachHasEvaluations;

    return AdaptiveStatGrid(
      itemHeight: 124,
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
        mobile: 1.3,
        tablet: 1.5,
        desktop: 1.8,
      ),
      children: [
        _statCard(
          icon: Icons.group_outlined,
          label: 'Atletas',
          value: '$_totalAthletes',
          color: AppColors.primary,
          bgColor: AppColors.primary10,
        ),
        _statCard(
          icon: Icons.assignment_outlined,
          label: 'Evaluaciones',
          value: '$_totalEvaluations',
          color: AppColors.primary70,
          bgColor: AppColors.primary20,
        ),
        // Efectividad promedio solo si tiene evaluaciones
        if (isLoading)
          _statCardPlaceholder(label: 'Efectividad Prom.')
        else if (hasEvals)
          _statCard(
            icon: Icons.trending_up_rounded,
            label: 'Efectividad Prom.',
            value: '${_avgEffectiveness.toStringAsFixed(1)}%',
            color: AppColors.secondary,
            bgColor: AppColors.secondary20,
          )
        else
          _statCardLocked(
            icon: Icons.trending_up_rounded,
            label: 'Efectividad Prom.',
            color: AppColors.secondary,
            bgColor: AppColors.secondary20,
          ),
        _statCard(
          icon: Icons.pending_actions_outlined,
          label: 'Pendientes',
          value: '$_pendingEvaluations',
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
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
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
          const SizedBox(height: AppSpace.s6),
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

  /// Tarjeta de estadística con un indicador de carga.
  Widget _statCardPlaceholder({required String label}) {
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
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.secondary20,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Padding(
              padding: EdgeInsets.all(AppSpace.s8),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          const SizedBox(height: AppSpace.s6),
          Container(
            width: 48,
            height: 16,
            decoration: BoxDecoration(
              color: AppColors.textSecondary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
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

  /// Tarjeta de estadística bloqueada (sin evaluaciones aún).
  Widget _statCardLocked({
    required IconData icon,
    required String label,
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
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: bgColor.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color.withValues(alpha: 0.4), size: 20),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_rounded,
                      size: 10, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s6),
          Text(
            '—',
            style: TextStyle(
              fontSize: AppType.title,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary.withValues(alpha: 0.5),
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
          Text(
            'Sin evaluaciones',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppType.caption,
              color: AppColors.textSecondary.withValues(alpha: 0.7),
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
                icon: Icons.bolt_rounded,
                label: 'Nueva\nEvaluación',
                color: AppColors.primary,
                bgColor: AppColors.primary10,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _quickActionButton(
                icon: Icons.person_add_outlined,
                label: 'Agregar\nAtleta',
                color: AppColors.primary70,
                bgColor: AppColors.primary20,
                onTap: () => Navigator.of(context).pushNamed(
                  '/athletes',
                  arguments: {
                    'teamName': _selectedTeam,
                    'teamFlag': _selectedFlag,
                    'teamSubtitle': _selectedSubtitle,
                  },
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _quickActionButton(
                icon: Icons.group_outlined,
                label: 'Ver\nEquipo',
                color: AppColors.info,
                bgColor: AppColors.infoBg,
                onTap: () => Navigator.of(context).pushNamed(
                  '/athletes',
                  arguments: {
                    'teamName': _selectedTeam,
                    'teamFlag': _selectedFlag,
                    'teamSubtitle': _selectedSubtitle,
                  },
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _quickActionButton(
                icon: Icons.fitness_center_outlined,
                label: 'Entrenamiento',
                color: AppColors.chart2,
                bgColor: AppColors.chart2.withValues(alpha: 0.1),
                onTap: () => Navigator.of(context)
                    .pushNamed('/microcycle-overview'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        // Entrenamiento teórico: cuestionarios del reglamento World Boccia.
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => FeatureGate.run(context, FeatureKeys.coachTheory,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuizzesScreen()))),
          child: Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.chart4.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.menu_book_rounded, color: AppColors.chart4),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Entrenamiento teórico', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  Text('Cuestionarios del reglamento para tus sesiones',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
            ]),
          ),
        ),
      ],
    );
  }

  /// Acciones rápidas del inicio con datos: una fila compacta (se desliza en el celular).
  Widget _buildQuickActionsBar() {
    final nav = Navigator.of(context);
    final actions = <(IconData, String, VoidCallback)>[
      (Icons.add_rounded, 'Nueva evaluación', () => setState(() => _selectedIndex = 1)),
      (Icons.play_arrow_rounded, 'Entrenamiento en vivo', () => nav.pushNamed(AppRoutes.liveTrainings)),
      (Icons.fitness_center_outlined, 'Entrenamiento', () => nav.pushNamed(AppRoutes.microcycleOverview)),
      (Icons.calendar_month_outlined, 'Planificación', () => nav.pushNamed(AppRoutes.macrocycles)),
      (Icons.group_outlined, 'Atletas', () => nav.pushNamed(AppRoutes.athletes, arguments: {
            'teamName': _selectedTeam,
            'teamFlag': _selectedFlag,
            'teamSubtitle': _selectedSubtitle,
          })),
      (Icons.bar_chart_rounded, 'Estadísticas', () => nav.pushNamed(AppRoutes.statistics)),
      (Icons.favorite_outline_rounded, 'Bienestar', () => nav.pushNamed(AppRoutes.teamWellness)),
      (
        Icons.menu_book_rounded,
        'Entrenamiento teórico',
        () => FeatureGate.run(context, FeatureKeys.coachTheory,
            () => nav.push(MaterialPageRoute(builder: (_) => const QuizzesScreen()))),
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (i, a) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: a.$3,
            icon: Icon(a.$1, size: 18),
            label: Text(a.$2),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 44),
              foregroundColor: const Color(0xFF2F5D78),
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.neutral8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ]),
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

  Widget _buildTopAthletesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Rendimiento del Equipo', actionLabel: 'Ver todos',
            onAction: () {
          Navigator.of(context).pushNamed(
            '/athletes',
            arguments: {
              'teamName': _selectedTeam,
              'teamFlag': _selectedFlag,
              'teamSubtitle': _selectedSubtitle,
            },
          );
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
              for (int i = 0; i < _topAthletes.length; i++) ...[
                _athleteRow(_topAthletes[i], rank: i + 1),
                if (i < _topAthletes.length - 1)
                  Divider(color: AppColors.border, height: 20),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _athleteRow(Map<String, dynamic> athlete, {required int rank}) {
    final bool isUp = athlete['trend'] == 'up';
    final double effectiveness = athlete['effectiveness'];
    final Color progressColor = effectiveness >= 75
        ? AppColors.success
        : effectiveness >= 50
            ? AppColors.warning
            : AppColors.error;

    return Row(
      children: [
        // Rank badge
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: rank == 1 ? AppColors.chart5Bg : AppColors.background,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.bold,
                color: rank == 1 ? AppColors.chart5Text : AppColors.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s12),
        // Avatar
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.secondary,
          child: Text(
            athlete['initials'],
            style: TextStyle(
              color: AppColors.onSecondary,
              fontWeight: FontWeight.bold,
              fontSize: AppType.caption,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s12),
        // Name + trend
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                athlete['name'],
                style: TextStyle(
                  fontSize: AppType.bodySm,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpace.s2),
              Row(
                children: [
                  Icon(
                    isUp
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                    size: 14,
                    color: isUp ? AppColors.trendUp : AppColors.trendDown,
                  ),
                  const SizedBox(width: AppSpace.s4),
                  Text(
                    isUp ? 'En progreso' : 'Necesita atención',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: isUp ? AppColors.trendUp : AppColors.trendDown,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Effectiveness with mini progress
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${effectiveness.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.bold,
                color: progressColor,
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            SizedBox(
              width: 50,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: effectiveness / 100,
                  minHeight: 4,
                  backgroundColor: AppColors.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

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
                _activityTile(_recentActivity[i]),
                if (i < _recentActivity.length - 1)
                  Divider(
                    color: AppColors.border,
                    height: 1,
                    indent: 68,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _activityTile(Map<String, dynamic> activity) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (activity['color'] as Color).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              activity['icon'] as IconData,
              color: activity['color'] as Color,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity['title'],
                  style: TextStyle(
                    fontSize: AppType.bodySm,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpace.s2),
                Text(
                  activity['subtitle'],
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            activity['time'],
            style: TextStyle(
              fontSize: AppType.caption,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingSection() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryFill, AppColors.primary80],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.onColorOverlay,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.calendar_today_rounded,
                color: AppColors.white, size: 22),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Evaluaciones pendientes',
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.bold,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: AppSpace.s4),
                Text(
                  'Tienes $_pendingEvaluations evaluaciones por completar esta semana',
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Ver',
              style: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // EMPTY STATE (usuario nuevo sin evaluaciones)
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildEmptyStateContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpace.s8),
        // ── Saludo ─────────────────────────────────────────────────
        Text('¡Bienvenido a Boccia Coaching! 🎉',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold, color: AppColors.textStrong)),
        const SizedBox(height: AppSpace.s4),
        Text('Comienza a configurar tu equipo y tus evaluaciones',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s24),

        // ── Onboarding progress ─────────────────────────────────────
        _buildOnboardingProgress(),
        const SizedBox(height: AppSpace.s24),

        // ── Pasos para empezar ──────────────────────────────────────
        _buildGettingStartedSteps(),
        const SizedBox(height: AppSpace.s24),

        // ── Empty stats placeholders ────────────────────────────────
        _buildEmptyStatsGrid(),
        const SizedBox(height: AppSpace.s24),

        // ── CTA principal ───────────────────────────────────────────
        _buildEmptyStateCTA(),
        const SizedBox(height: AppSpace.s24),

        // ── Tip informativo ─────────────────────────────────────────
        _buildTipCard(),
        const SizedBox(height: AppSpace.s24),
      ],
    );
  }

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

    // Mapeo de iconos / colores / acciones por id de paso (rol coach).
    final visualByStepId = <String, Map<String, dynamic>>{
      'account': {
        'icon': Icons.check_circle_rounded,
        'color': AppColors.success,
        'onTap': null,
      },
      'team': {
        'icon': Icons.group_add_outlined,
        'color': AppColors.primary,
        'onTap': () => Navigator.of(context).pushNamed(AppRoutes.teamForm),
      },
      'athletes': {
        'icon': Icons.person_add_alt_1_outlined,
        'color': AppColors.primary70,
        'onTap': () => Navigator.of(context).pushNamed(
              '/athletes',
              arguments: {
                'teamName': _selectedTeam,
                'teamFlag': _selectedFlag,
                'teamSubtitle': _selectedSubtitle,
              },
            ),
      },
      'evaluation': {
        'icon': Icons.assignment_outlined,
        'color': AppColors.info,
        'onTap': () => setState(() => _selectedIndex = 1),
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
                  stepNumber: i + 1,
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
    required int stepNumber,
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

  Widget _buildEmptyStatsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Tu Resumen'),
        const SizedBox(height: AppSpace.s12),
        AdaptiveStatGrid(
          itemHeight: 112,
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpace.s12,
          crossAxisSpacing: AppSpace.s12,
          childAspectRatio: 1.55,
          children: [
            _emptyStatCard(
              icon: Icons.group_outlined,
              label: 'Atletas',
              value: '0',
              color: AppColors.primary,
              bgColor: AppColors.primary10,
            ),
            _emptyStatCard(
              icon: Icons.assignment_outlined,
              label: 'Evaluaciones',
              value: '0',
              color: AppColors.primary70,
              bgColor: AppColors.primary20,
            ),
            _emptyStatCard(
              icon: Icons.trending_up_rounded,
              label: 'Efectividad',
              value: '—',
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
          // El bloque de texto se encoge si la tarjeta es más baja que su
          // contenido (pantallas angostas / texto grande) en vez de desbordar.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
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
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateCTA() {
    final teams = context.watch<TeamProvider>().teams;
    final bool hasNoTeam = teams.isEmpty;

    return GestureDetector(
      onTap: () {
        if (hasNoTeam) {
          Navigator.of(context).pushNamed(AppRoutes.teamForm);
        } else {
          setState(() => _selectedIndex = 1);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: hasNoTeam
                ? [AppColors.chart5Fill, AppColors.chart5.withValues(alpha: 0.8)]
                : [AppColors.primary, AppColors.primary80],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: hasNoTeam
                  ? AppColors.chart5.withValues(alpha: 0.4)
                  : AppColors.primary40,
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.onColorOverlay,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                  hasNoTeam ? Icons.group_add_rounded : Icons.play_arrow_rounded,
                  color: AppColors.white,
                  size: 30),
            ),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasNoTeam
                        ? 'Crea tu primer equipo'
                        : 'Comienza tu primera evaluación',
                    style: const TextStyle(
                      fontSize: AppType.bodyLg,
                      fontWeight: FontWeight.bold,
                      color: AppColors.white,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s6),
                  Text(
                    hasNoTeam
                        ? 'Registra tu equipo para empezar a gestionar tus atletas y evaluaciones'
                        : 'Evalúa la fuerza y dirección de tus atletas con nuestro módulo especializado',
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.white.withValues(alpha: 0.85),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            const Icon(Icons.arrow_forward_ios_rounded,
                color: AppColors.white, size: 18),
          ],
        ),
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
            child: Icon(Icons.lightbulb_outline_rounded,
                color: AppColors.primary, size: 20),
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
                  'La evaluación de fuerza consiste en 36 tiros distribuidos en 6 cajones '
                  'con 3 distancias diferentes. Esto permite analizar la efectividad, '
                  'precisión y fatiga de cada atleta.',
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
  // HELPERS compartidos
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
