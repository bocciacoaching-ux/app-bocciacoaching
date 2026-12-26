import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../../core/services/planning_names_service.dart';
import '../../shared/views/evaluations_screen.dart';
import '../../../shared/widgets/feature_tour.dart';
import '../../../shared/widgets/home_tour.dart';
import '../../../shared/widgets/setup_progress_card.dart';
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
import '../../../shared/widgets/app_button.dart';
import '../../shared/widgets/new_user_home.dart';
import '../widgets/coach_dashboard_widgets.dart';
import '../../../shared/widgets/pending_sync_banner.dart';
import '../../../shared/widgets/upcoming_competitions_card.dart';
import '../../../data/providers/feature_provider.dart';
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
    // En modo oscuro va la versión crema oficial del logo.
    if (AppColors.isDark) {
      return SvgPicture.asset('assets/images/isologo-h-crema.svg',
          semanticsLabel: 'Boccia Coaching', height: size, fit: BoxFit.contain);
    }
    return Image.asset(
      'assets/images/isologo-horizontal.png',
      semanticLabel: 'Boccia Coaching',
      height: size,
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
  final _evaluationsKey = GlobalKey();

  // Helpers para obtener datos del equipo seleccionado desde el provider.
  String get _selectedTeam =>
      context.read<TeamProvider>().selectedTeam?.nameTeam ?? 'tablero.sinEquipo'.tr;
  String get _selectedFlag => '';
  String get _selectedSubtitle =>
      context.read<TeamProvider>().selectedTeam?.country ?? '';

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // ── Datos simulados del dashboard ──────────────────────────────────
  // Considera al usuario «nuevo» mientras no haya completado todos los
  // pasos de onboarding (configurar equipo, agregar atletas, primera
  // evaluación). Esto activa el empty-state guiado.
  // ── Recorrido de bienvenida del inicio ──────────────────────────────
  final _tourKeys = HomeTourKeys();
  final _homeScroll = ScrollController();

  /// Ya se cargaron equipos y datos: recién ahí se sabe si es usuario nuevo
  /// (antes, el inicio de usuario nuevo aparece un instante a todos).
  bool _homeReady = false;

  HomeTour get _homeTour {
    final newUser = _isNewUser;
    String name() => context.read<SessionProvider>().session?.firstName ?? '';
    bool persistent() => AppScaffold.usesPersistentDrawer(context);
    return HomeTour(
      id: newUser ? 'coach_inicio_nuevo' : 'coach_inicio',
      keys: _tourKeys,
      scroll: _homeScroll,
      steps: () => newUser
          ? HomeTourSteps.newUser(_tourKeys, coach: true, firstName: name(), persistentMenu: persistent())
          : HomeTourSteps.coach(_tourKeys, firstName: name(), persistentMenu: persistent()),
      ready: _homeReady,
    );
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
        'title': t['testType'] ?? 'tablero.evaluacion'.tr,
        'subtitle': '${t['athleteName'] ?? ''} · ${t['effectiveness'] ?? ''}%',
        'time': t['date'] ?? '',
        'icon': Symbols.check_circle_rounded,
        'color': AppColors.primary,
      };
    }).toList();
  }

  // Atletas destacados desde la API
  List<Map<String, dynamic>> get _topAthletes {
    final top = context.read<StatisticsProvider>().topAthletes;
    if (top.isEmpty) return [];
    return top.map((a) {
      final name = a['athleteName'] as String? ?? 'tablero.atleta'.tr;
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
      final intro = maybeShowOnboardingIntro(context);
      _loadNotifications();
      // Nombres de microciclos y mesociclos definidos en el back office.
      PlanningNamesService.instance.load();
      // Primero el equipo: así los indicadores se piden ya filtrados por él.
      await _loadTeams();
      if (mounted) await _loadDashboardData();
      await intro;
      if (mounted) setState(() => _homeReady = true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _homeScroll.dispose();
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
      if (!mounted) return;
      await onboarding.markSetupStartedIfPending(
        session: session,
        teamProvider: context.read<TeamProvider>(),
        statsProvider: stats,
      );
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
          // Sin equipo: lleva directo a crearlo.
          emptyAction: 'tablero.crearEquipo'.tr,
          onTap: selected != null
              ? () => _scaffoldKey.currentState?.openEndDrawer()
              : () async {
                  final created = await Navigator.of(context).pushNamed(AppRoutes.teamForm);
                  if (created == true && mounted) {
                    final session = context.read<SessionProvider>().session;
                    if (session != null) {
                      context.read<TeamProvider>().fetchTeams(session.userId);
                    }
                  }
                },
        ),
        actions: [
          if (_selectedIndex == 1)
            FeatureTourButton(onPressed: () => EvaluationsBody.startTourOf(_evaluationsKey))
          else if (_homeReady)
            FeatureTourButton(onPressed: () => _homeTour.start(context)),
          _buildNotificationButton(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      drawer: AppDrawer(
        key: _tourKeys.menu,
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
            ? EvaluationsBody(key: _evaluationsKey)
            : _buildMobileLayout(),
      ),
    );
  }

  Widget _buildNotificationButton() =>
      NotificationBell();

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
          tour: _homeTour,
        ),
      );
    }
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final tour = _homeTour;
    return FeatureTourAutoStart(
      id: tour.id,
      ready: tour.ready,
      steps: tour.steps,
      scroll: tour.scroll,
      child: SingleChildScrollView(
        controller: _homeScroll,
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + bottomPadding),
        child: ResponsiveUtils.constrainedContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Evaluaciones guardadas sin conexión, pendientes de enviarse.
              const PendingSyncBanner(),
              _isNewUser ? _buildEmptyStateContent() : _buildContent(),
            ],
          ),
        ),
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
              context.watch<SessionProvider>().session?.firstName ?? 'tablero.usuario'.tr;
          return Text('tablero.hola'.trParams({'nombre': firstName}),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold, color: AppColors.textStrong));
        }),
        const SizedBox(height: AppSpace.s4),
        Text('tablero.resumenCoach'.tr,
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
          icon: Symbols.group_rounded,
          label: 'menu.atletas'.tr,
          value: '$_totalAthletes',
          color: AppColors.primary,
          bgColor: AppColors.primary10,
        ),
        _statCard(
          icon: Symbols.assignment_rounded,
          label: 'menu.evaluaciones'.tr,
          value: '$_totalEvaluations',
          color: AppColors.primary70,
          bgColor: AppColors.primary20,
        ),
        // Efectividad promedio solo si tiene evaluaciones
        if (isLoading)
          _statCardPlaceholder(label: 'tablero.efectividad'.tr)
        else if (hasEvals)
          _statCard(
            icon: Symbols.trending_up_rounded,
            label: 'tablero.efectividad'.tr,
            value: '${_avgEffectiveness.toStringAsFixed(1)}%',
            color: AppColors.secondary,
            bgColor: AppColors.secondary20,
          )
        else
          _statCardLocked(
            icon: Symbols.trending_up_rounded,
            label: 'tablero.efectividad'.tr,
            color: AppColors.secondary,
            bgColor: AppColors.secondary20,
          ),
        _statCard(
          icon: Symbols.pending_actions_rounded,
          label: 'tablero.pendientes'.tr,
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.sm,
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
              borderRadius: BorderRadius.circular(AppRadius.md),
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.sm,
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
              borderRadius: BorderRadius.circular(AppRadius.md),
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
              borderRadius: BorderRadius.circular(AppRadius.xs),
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadow.sm,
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
                  borderRadius: BorderRadius.circular(AppRadius.md),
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
                  child: Icon(Symbols.lock_rounded,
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
            'tablero.sinEvaluaciones'.tr,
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
        _sectionHeader('tablero.accionesRapidas'.tr),
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            Expanded(
              child: _quickActionButton(
                icon: Symbols.bolt_rounded,
                label: 'tablero.nuevaEvaluacion'.tr,
                color: AppColors.primary,
                bgColor: AppColors.primary10,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _quickActionButton(
                icon: Symbols.person_add_rounded,
                label: 'tablero.agregarAtleta'.tr,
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
                icon: Symbols.group_rounded,
                label: 'tablero.verEquipo'.tr,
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
                icon: Symbols.fitness_center_rounded,
                label: 'menu.entrenamiento'.tr,
                color: AppColors.chart2,
                bgColor: AppColors.chart2.withValues(alpha: 0.1),
                onTap: () => Navigator.of(context)
                    .pushNamed('/microcycle-overview'),
              ),
            ),
          ],
        ),
        // Entrenamiento teórico: cuestionarios del reglamento World Boccia.
        if (!context.watch<FeatureProvider>().isHidden(FeatureKeys.coachTheory)) ...[
          const SizedBox(height: AppSpace.s12),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => FeatureGate.run(context, FeatureKeys.coachTheory,
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuizzesScreen()))),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.chart4.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(Symbols.menu_book_rounded, color: AppColors.chart4),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('tablero.teorico'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                    Text('tablero.teoricoSub'.tr,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ]),
                ),
                Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
              ]),
            ),
          ),
        ],
      ],
    );
  }

  /// Acciones rápidas del inicio con datos: una fila compacta (se desliza en el celular).
  Widget _buildQuickActionsBar() {
    final nav = Navigator.of(context);
    // Las apagadas para toda la app (back office) no se ofrecen.
    final features = context.watch<FeatureProvider>();
    bool shown(String key) => !features.isHidden(key);
    final anyEvaluation = [
      FeatureKeys.coachEvalStrength,
      FeatureKeys.coachEvalDirection,
      FeatureKeys.coachEvalSaremas,
    ].any(shown);
    final actions = <(IconData, String, VoidCallback)>[
      if (anyEvaluation)
        (Symbols.add_rounded, 'qa.nuevaEvaluacion'.tr, () => setState(() => _selectedIndex = 1)),
      if (shown(FeatureKeys.coachTraining)) ...[
        (Symbols.play_arrow_rounded, 'qa.enVivo'.tr, () => nav.pushNamed(AppRoutes.liveTrainings)),
        (Symbols.fitness_center_rounded, 'menu.entrenamiento'.tr, () => nav.pushNamed(AppRoutes.microcycleOverview)),
      ],
      if (shown(FeatureKeys.coachMacrocycles))
        (Symbols.calendar_month_rounded, 'qa.planificacion'.tr, () => nav.pushNamed(AppRoutes.macrocycles)),
      if (shown(FeatureKeys.coachAthletes))
        (Symbols.group_rounded, 'menu.atletas'.tr, () => nav.pushNamed(AppRoutes.athletes, arguments: {
              'teamName': _selectedTeam,
              'teamFlag': _selectedFlag,
              'teamSubtitle': _selectedSubtitle,
            })),
      if (shown(FeatureKeys.coachStatistics))
        (Symbols.bar_chart_rounded, 'tablero.estadisticas'.tr, () => nav.pushNamed(AppRoutes.statistics)),
      if (shown(FeatureKeys.coachWellnessTeam))
        (Symbols.favorite_rounded, 'tablero.bienestar'.tr, () => nav.pushNamed(AppRoutes.teamWellness)),
      if (shown(FeatureKeys.coachTheory))
      (
        Symbols.menu_book_rounded,
        'tablero.teorico'.tr,
        () => FeatureGate.run(context, FeatureKeys.coachTheory,
            () => nav.push(MaterialPageRoute(builder: (_) => const QuizzesScreen()))),
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (i, a) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpace.s8),
          AppButton.secondary(onPressed: a.$3, icon: Icon(a.$1, size: 18), size: AppButtonSize.sm, color: AppColors.primaryStrong, child: Text(a.$2)),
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

  Widget _buildTopAthletesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('tablero.rendimientoEquipo'.tr, actionLabel: 'tablero.verTodos'.tr,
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
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadow.sm,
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
            borderRadius: BorderRadius.circular(AppRadius.sm),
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
                        ? Symbols.trending_up_rounded
                        : Symbols.trending_down_rounded,
                    size: 14,
                    color: isUp ? AppColors.trendUp : AppColors.trendDown,
                  ),
                  const SizedBox(width: AppSpace.s4),
                  Text(
                    isUp ? 'tablero.enProgreso'.tr : 'tablero.necesitaAtencion'.tr,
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
                borderRadius: BorderRadius.circular(AppRadius.xs),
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
        _sectionHeader('tablero.actividadReciente'.tr),
        const SizedBox(height: AppSpace.s12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadow.sm,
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
              borderRadius: BorderRadius.circular(AppRadius.md),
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
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.onColorOverlay,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Symbols.calendar_today_rounded,
                color: AppColors.white, size: 22),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'tablero.evalPendientes'.tr,
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.bold,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: AppSpace.s4),
                Text(
                  'tablero.evalPendientesMsj'.trParams({'n': '$_pendingEvaluations'}),
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.onColorMuted,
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
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              'tablero.ver'.tr,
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
    final session = context.watch<SessionProvider>().session;
    return NewUserHome(
      tourKeys: _tourKeys,
      firstName: session?.firstName ?? '',
      setupCard: _buildSetupCard(),
      // Competencias programadas más cercanas (toca para gestionarlas).
      belowGreeting: const UpcomingCompetitionsCard(athlete: false),
      tip: 'tablero.tipFuerza'.tr,
      previewKpis: [
        CoachKpi(Symbols.groups_rounded, AppColors.primary, 'menu.atletas'.tr, '$_totalAthletes',
            _totalAthletes == 0 ? 'tablero.kpiSinAtletas'.tr : 'tablero.kpiEnTuEquipo'.tr),
        CoachKpi(Symbols.assignment_turned_in_rounded, AppColors.chart3, 'menu.evaluaciones'.tr, '0', 'tablero.kpiUltimos30'.tr),
        CoachKpi(Symbols.trending_up_rounded, AppColors.chart2, 'tablero.kpiRendimientoMedio'.tr, '—', 'tablero.kpiTrasPrimera'.tr),
        CoachKpi(Symbols.event_note_rounded, AppColors.chart6, 'tablero.kpiSesiones'.tr, '0', 'tablero.kpiEstaSemana'.tr),
      ],
    );
  }

  /// Primeros pasos: crea el equipo y, al guardarlo, lo deja activo y sigue
  /// directo a invitar al primer atleta.
  Future<void> _createTeamThenInvite() async {
    final tp = context.read<TeamProvider>();
    final before = tp.teams.map((t) => t.teamId).toSet();
    final created = await Navigator.of(context).pushNamed(AppRoutes.teamForm);
    if (created != true || !mounted) return;
    // El formulario ya recargó los equipos: el nuevo es el que no estaba antes.
    final team = tp.teams.where((t) => !before.contains(t.teamId)).firstOrNull;
    if (team == null) return;
    // Queda como equipo activo (los datos del encabezado salen de aquí).
    await tp.selectTeam(team);
    if (!mounted) return;
    _openInviteAthlete();
  }

  void _openInviteAthlete() {
    Navigator.of(context).pushNamed(
      '/athletes',
      arguments: {
        'teamName': _selectedTeam,
        'teamFlag': _selectedFlag,
        'teamSubtitle': _selectedSubtitle,
        'openInvite': true,
      },
    );
  }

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
        'team': SetupStepAction(Symbols.group_add_rounded, _createTeamThenInvite),
        'athletes': SetupStepAction(
          Symbols.person_add_rounded,
          () => context.read<TeamProvider>().teams.isEmpty
              // Sin equipo no hay a dónde invitar: primero se crea.
              ? _createTeamThenInvite()
              : _openInviteAthlete(),
        ),
        'evaluation': SetupStepAction(
          Symbols.assignment_rounded,
          () => setState(() => _selectedIndex = 1),
        ),
      },
      onClose: onboarding.closeSetup,
      onGoToEvaluations: () {
        onboarding.closeSetup();
        setState(() => _selectedIndex = 1);
      },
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
