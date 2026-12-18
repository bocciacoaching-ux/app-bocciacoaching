import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/coach_dashboard.dart';
import '../../../core/reports/team_overview.dart';
import '../../../core/reports/team_wellness.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/stats_report_service.dart';
import '../../../core/services/team_home_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/team_home.dart';
import '../../../data/models/team_member.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/wellness_provider.dart';
import '../views/athletes_screen.dart' show Athlete;
import '../../wellness/widgets/team_wellness_insights.dart';
import 'coach_dashboard_widgets.dart';
import 'live_training_widgets.dart';
import 'macrocycle_style.dart';
import '../views/training_session_detail_screen.dart' show openSessionDetail;
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/feature_tour.dart';
import '../../../shared/widgets/home_tour.dart';

/// Inicio del entrenador con datos reales del equipo seleccionado:
/// bienestar de hoy, evaluaciones abiertas y recientes, rendimiento por
/// atleta, planificación en curso, próximos eventos y sesiones.
///
/// Todo sale de `GET /api/v1/teams/{teamId}/home` (una sola consulta). Si la
/// API desplegada aún no tiene ese endpoint se muestra [fallback].
class CoachTeamHome extends StatefulWidget {
  final Widget quickActions;
  final VoidCallback onOpenEvaluations;
  final Widget Function() fallback;

  /// Se llama al deslizar para refrescar (para recargar otros datos).
  final Future<void> Function()? onRefresh;

  /// Recorrido de bienvenida: marcas de cada parte y desplazamiento.
  final HomeTour? tour;

  const CoachTeamHome({
    super.key,
    required this.quickActions,
    required this.onOpenEvaluations,
    required this.fallback,
    this.tour,
    this.onRefresh,
  });

  @override
  State<CoachTeamHome> createState() => _CoachTeamHomeState();
}

class _CoachTeamHomeState extends State<CoachTeamHome> {
  TeamHome? _home;

  /// Equipo al que pertenece [_home] (el id con el que se pidió).
  String? _homeTeamId;
  String? _loadedTeamId;
  String? _error;
  bool _loading = false;
  bool _unsupported = false;

  /// Resumen de Estadísticas (8 semanas) e historial de bienestar (14 días) del
  /// equipo [_extrasTeamId]. Si fallan, el inicio se muestra sin esas partes.
  TeamOverview? _overview;
  TeamWellnessHistory? _wellnessHistory;
  String? _extrasTeamId;
  final _stats = StatsReportService();

  static String _kindLabel(String kind) => switch (kind) {
        'fuerza' => 'Fuerza',
        'direccion' => 'Dirección',
        'saremas' => 'SAREMAS+',
        _ => 'Evaluación',
      };

  static Color _kindColor(String kind) => switch (kind) {
        'fuerza' => AppColors.distanceShort,
        'direccion' => AppColors.distanceMedium,
        'saremas' => AppColors.distanceLong,
        _ => AppColors.primary,
      };

  static IconData _kindIcon(String kind) => switch (kind) {
        'fuerza' => Icons.fitness_center_rounded,
        'direccion' => Icons.explore_rounded,
        'saremas' => Icons.track_changes_rounded,
        _ => Icons.assignment_outlined,
      };

  Future<void> _load(String teamId) async {
    setState(() {
      _loading = true;
      _loadedTeamId = teamId;
      _error = null;
    });
    final team = context.read<TeamProvider>();
    // Integrantes con su foto (para los avatares).
    if (!team.isMembersLoading) team.fetchMembers(teamId);
    unawaited(_loadExtras(teamId));
    final result = await TeamHomeService.instance.fetch(teamId);
    if (!mounted || _loadedTeamId != teamId) return;
    setState(() {
      _loading = false;
      _unsupported = result.unsupported;
      if (result.data != null) {
        _home = result.data;
        _homeTeamId = teamId;
      }
      _error = result.data == null ? result.error : null;
    });
  }

  Future<void> _loadExtras(String teamId) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final wellness = context.read<WellnessProvider>().service;
    final overviewFuture = _stats
        .fetchTeamOverview(teamId, 30, from: today.subtract(const Duration(days: 55)), to: today)
        .then<TeamOverview?>((o) => o)
        .catchError((Object _) => null);
    TeamWellnessHistory? history;
    try {
      history = await wellness.getTeamHistory(teamId, days: 14);
    } catch (_) {
      history = null; // sin permiso o API anterior: el inicio sigue sin esa parte
    }
    final overview = await overviewFuture;
    if (!mounted || _loadedTeamId != teamId) return;
    setState(() {
      _overview = overview;
      _wellnessHistory = history;
      _extrasTeamId = teamId;
    });
  }

  Future<void> _refresh() async {
    final teamId = context.read<TeamProvider>().selectedTeam?.teamId;
    await Future.wait([
      if (teamId != null) _load(teamId),
      if (widget.onRefresh != null) widget.onRefresh!(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.watch<TeamProvider>();
    final teamId = teamProvider.selectedTeam?.teamId;

    // Cambio de equipo (o primera carga): se pide el resumen de ese equipo.
    if (teamId != null && teamId != _loadedTeamId && !_loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load(teamId);
      });
    }

    final home = _home != null && _homeTeamId == teamId ? _home : null;

    Widget body;
    if (_unsupported) {
      body = widget.fallback();
    } else if (teamId == null) {
      body = _message(Icons.groups_outlined, 'Selecciona un equipo',
          'Elige un equipo en la parte superior para ver su resumen.');
    } else if (home == null && _error == null) {
      body = Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    } else if (home == null) {
      body = _message(Icons.cloud_off_rounded, 'No pudimos cargar el resumen', _error!,
          action: AppButton.primary(onPressed: () => _load(teamId), icon: const Icon(Icons.refresh_rounded, size: 18), child: const Text('Reintentar')));
    } else {
      body = _content(home, teamProvider.members);
      // La primera vez que hay resumen, el recorrido de bienvenida.
      final tour = widget.tour;
      if (tour != null) {
        body = FeatureTourAutoStart(id: tour.id, ready: tour.ready, steps: tour.steps, scroll: tour.scroll, child: body);
      }
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: SingleChildScrollView(
        controller: widget.tour?.scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_loading && home != null) LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
            body,
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // CONTENIDO
  // ══════════════════════════════════════════════════════════════════

  /// Ancho desde el que el inicio usa un tablero de dos columnas fijas.
  static const double _boardBreakpoint = 1100;

  /// Ancho desde el que las secciones se emparejan de a dos.
  static const double _pairBreakpoint = 760;

  Widget _content(TeamHome h, List<TeamMember> members) {
    final extras = _extrasTeamId != null && _extrasTeamId == _homeTeamId;
    final overview = extras ? _overview : null;
    final history = extras ? _wellnessHistory : null;
    final dash = CoachDashboard(
      h,
      overview: overview,
      wellness: history == null ? null : TeamWellnessAnalytics(history, h.today ?? DateTime.now()),
    );

    final k = widget.tour?.keys;
    Widget? keyed(GlobalKey? key, Widget? child) =>
        child == null ? null : (key == null ? child : KeyedSubtree(key: key, child: child));

    final todayCard = CoachTodayCard(
      home: h,
      dashboard: dash,
      onOpenTraining: () => Navigator.of(context).pushNamed(AppRoutes.microcycleOverview),
      onOpenWellness: () => Navigator.of(context).pushNamed(AppRoutes.teamWellness),
      onOpenSession: (s) => openSessionDetail(context, s.id),
    );
    final attention = CoachAttentionCard(
      items: dash.attention,
      onAthlete: _openAthlete,
      onSeeAll: () => Navigator.of(context).pushNamed(AppRoutes.statistics),
    );
    final sessionsChart = overview == null ? null : CoachSessionsChart(buckets: overview.buckets);
    final perfChart = overview == null ? null : CoachPerformanceChart(months: overview.months);
    final roster = keyed(k?.roster, CoachRosterTable(
      rows: dash.roster,
      onAthlete: _openAthlete,
      onSeeAll: () => Navigator.of(context).pushNamed(AppRoutes.athletes),
    ))!;

    Widget stack(List<Widget?> items, {double gap = 24}) {
      final list = items.whereType<Widget>().toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          list[i],
        ],
      ]);
    }

    Widget row(List<(int, Widget?)> items) {
      final list = items.where((e) => e.$2 != null).toList();
      if (list.isEmpty) return const SizedBox.shrink();
      if (list.length == 1) return list.first.$2!;
      // Sin IntrinsicHeight: los gráficos no informan su altura intrínseca.
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.s16),
          Expanded(flex: list[i].$1, child: list[i].$2!),
        ],
      ]);
    }

    return LayoutBuilder(builder: (context, c) {
      final top = <Widget>[
        keyed(k?.hero, _header(h, dash))!,
        const SizedBox(height: AppSpace.s12),
        // Atletas entrenando en este momento (solo aparece si hay alguno).
        keyed(k?.live, LiveNowBanner(onOpen: () => Navigator.of(context).pushNamed(AppRoutes.liveTrainings)))!,
        keyed(k?.kpis, _kpis(h, overview, dash))!,
        const SizedBox(height: AppSpace.s12),
        keyed(k?.quick, widget.quickActions)!,
        const SizedBox(height: AppSpace.s20),
      ];

      // ── Computador: tablero.
      if (c.maxWidth >= _boardBreakpoint) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...top,
          stack([
            row([(7, keyed(k?.today, todayCard)), (5, keyed(k?.attention, attention))]),
            keyed(k?.charts, row([(1, sessionsChart), (1, perfChart)])),
            roster,
            keyed(k?.upcoming, Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _planningSection(h)),
              const SizedBox(width: AppSpace.s16),
              Expanded(child: _eventsSection(h)),
              const SizedBox(width: AppSpace.s16),
              Expanded(child: _evaluationsSection(h)),
            ])),
          ], gap: 16),
        ]);
      }

      // ── Tablet: de a dos.
      if (c.maxWidth >= _pairBreakpoint) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...top,
          stack([
            row([(1, keyed(k?.today, todayCard)), (1, keyed(k?.attention, attention))]),
            keyed(k?.charts, row([(1, sessionsChart), (1, perfChart)])),
            roster,
            keyed(k?.upcoming, Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _planningSection(h)),
              const SizedBox(width: AppSpace.s16),
              Expanded(child: _eventsSection(h)),
            ])),
            _evaluationsSection(h),
          ], gap: 16),
        ]);
      }

      // ── Celular: una columna.
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...top,
        stack([
          keyed(k?.today, todayCard),
          keyed(k?.attention, attention),
          // Los dos gráficos juntos, para señalarlos en un solo paso.
          if (sessionsChart != null || perfChart != null)
            keyed(k?.charts, stack([sessionsChart, perfChart], gap: 16)),
          roster,
          keyed(k?.upcoming, _planningSection(h)),
          _eventsSection(h),
          _evaluationsSection(h),
        ], gap: 16),
      ]);
    });
  }

  // ── Encabezado ──────────────────────────────────────────────────────

  Widget _header(TeamHome h, CoachDashboard dash) {
    final firstName = context.watch<SessionProvider>().session?.firstName ?? '';
    final today = h.today ?? DateTime.now();
    return CoachHero(
      greeting: firstName.isEmpty ? '¡Hola!' : '¡Hola, ${firstName.split(' ').first}!',
      subtitle: [
        h.teamName,
        if ((h.country ?? '').isNotEmpty) h.country!,
        _weekday(today),
      ].join(' · '),
      chips: [
        '${h.athletesTotal} ${h.athletesTotal == 1 ? 'deportista' : 'deportistas'}',
        for (final c in h.byCategory.take(4)) '${c.label} · ${c.count}',
        if (h.todaySessionsPlanned > 0)
          '${h.todaySessionsPlanned} ${h.todaySessionsPlanned == 1 ? 'sesión' : 'sesiones'} hoy',
      ],
      next: dash.nextCompetition,
    );
  }

  // ── Indicadores ─────────────────────────────────────────────────────

  Widget _kpis(TeamHome h, TeamOverview? o, CoachDashboard dash) {
    final w = h.wellness;
    final e = h.evaluations;
    final evalDiff = e.last30Days - e.previous30Days;
    final perf = h.performance;
    final k = o?.kpis;
    final buckets = o?.buckets ?? const <OverviewBucket>[];
    final compliance = k?.compliance;
    final compDiff = compliance == null || k?.compliancePrevious == null ? null : compliance - k!.compliancePrevious!;
    final pending = h.weekSessionsPlanned - h.weekSessionsCompleted;
    String f0(double v) => v.toStringAsFixed(0);

    return CoachKpiGrid([
      if (w.available)
        CoachKpi(
          Icons.favorite_rounded,
          w.red > 0 ? TeamWellnessStyle.red : (w.yellow > 0 ? TeamWellnessStyle.yellow : AppColors.success),
          'Bienestar hoy',
          '${w.completed}/${w.total}',
          [
            if (w.red > 0) '${w.red} en riesgo',
            if (w.pending > 0) '${w.pending} sin responder',
          ].join(' · ').ifEmpty('Todos respondieron'),
          tone: w.red > 0 || w.pending > 0 ? -1 : 1,
          spark: dash.wellnessSpark(7),
        ),
      CoachKpi(
        Icons.task_alt_rounded,
        AppColors.success,
        'Cumplimiento · 8 semanas',
        compliance == null ? '—' : '${f0(compliance)} %',
        compDiff == null
            ? (k == null ? 'Sesiones terminadas' : '${k.sessionsDone} terminadas · ${k.sessionsMissed} perdidas')
            : '${compDiff >= 0 ? '▲' : '▼'} ${f0(compDiff.abs())} pts vs período anterior',
        tone: compDiff == null || compDiff.abs() < 1 ? 0 : (compDiff > 0 ? 1 : -1),
        spark: [
          for (final b in buckets)
            if (b.sessionsDone + b.sessionsMissed > 0) b.sessionsDone * 100 / (b.sessionsDone + b.sessionsMissed),
        ],
      ),
      CoachKpi(
        Icons.bolt_rounded,
        AppColors.primary,
        'Carga semanal / atleta',
        k?.weeklyLoad == null ? '—' : f0(k!.weeklyLoad!),
        'UA · RPE × minutos',
        spark: [for (final b in buckets) if (b.loadPerAthlete != null) b.loadPerAthlete!],
      ),
      CoachKpi(
        Icons.insights_rounded,
        AppColors.chart3,
        'Rendimiento medio',
        perf.overall == null ? '—' : '${perf.overall!.toStringAsFixed(1).replaceAll('.', ',')} %',
        [
          if (perf.strengthAverage != null) 'F ${f0(perf.strengthAverage!)}',
          if (perf.directionAverage != null) 'D ${f0(perf.directionAverage!)}',
          if (perf.saremasAverage != null) 'S+ ${f0(perf.saremasAverage!)}',
        ].join(' · ').ifEmpty('Última evaluación de cada uno'),
        spark: [
          for (final m in o?.months ?? const <OverviewMonth>[])
            if ([m.strength, m.direction, m.saremas].any((v) => v != null))
              [m.strength, m.direction, m.saremas].whereType<double>().reduce((a, b) => a + b) /
                  [m.strength, m.direction, m.saremas].whereType<double>().length,
        ],
      ),
      CoachKpi(
        Icons.event_available_rounded,
        AppColors.warning,
        'Sesiones de la semana',
        '${h.weekSessionsCompleted}/${h.weekSessionsPlanned}',
        h.weekSessionsPlanned == 0 ? 'Sin sesiones programadas' : (pending > 0 ? '$pending por hacer' : 'Semana completa'),
        tone: h.weekSessionsPlanned > 0 && pending == 0 ? 1 : 0,
        spark: [for (final b in buckets) b.sessionsDone.toDouble()],
      ),
      CoachKpi(
        Icons.assignment_turned_in_outlined,
        AppColors.primary,
        'Evaluaciones · 30 días',
        '${e.last30Days}',
        e.previous30Days == 0 && e.last30Days == 0
            ? 'Sin evaluaciones recientes'
            : '${evalDiff >= 0 ? '▲' : '▼'} ${evalDiff.abs()} vs mes anterior',
        tone: evalDiff == 0 ? 0 : (evalDiff > 0 ? 1 : -1),
        spark: [
          for (final m in o?.months ?? const <OverviewMonth>[])
            (m.strengthCount + m.directionCount + m.saremasCount).toDouble(),
        ],
      ),
    ]);
  }

  // ── Planificación ─────────────────────────────────────────────────

  Widget _planningSection(TeamHome h) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroSectionTitle(
          title: 'Planificación en curso',
          icon: Icons.calendar_month_outlined,
          subtitle: h.macrocycles.isEmpty
              ? 'Sin macrociclos activos'
              : '${h.macrocycles.length} ${h.macrocycles.length == 1 ? 'macrociclo activo' : 'macrociclos activos'}',
          trailing: TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.macrocycles),
            child: const Text('Ver todos'),
          ),
        ),
        if (h.macrocycles.isEmpty)
          _emptyCard(Icons.event_note_outlined, 'Crea un macrociclo para planificar la temporada de tus deportistas.')
        else
          MacroCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
            child: Column(children: [
              for (var i = 0; i < h.macrocycles.length && i < 5; i++) ...[
                if (i > 0) const Divider(height: 1),
                _macroRow(h.macrocycles[i]),
              ],
            ]),
          ),
      ],
    );
  }

  Widget _macroRow(TeamHomeMacrocycle m) {
    final type = (m.microcycleType ?? '').isEmpty ? null : MicrocycleType.parse(m.microcycleType);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(m.athleteName.isEmpty ? m.name : m.athleteName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
            ),
            Text('Semana ${m.currentWeek}/${m.totalWeeks}',
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.primary)),
          ]),
          const SizedBox(height: AppSpace.s2),
          Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: LinearProgressIndicator(
              value: m.progress,
              minHeight: 6,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation(type == null ? AppColors.primary : MacroStyle.micro(type)),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            if ((m.periodName ?? '').isNotEmpty) MacroTag(label: m.periodName!, color: AppColors.primary),
            if ((m.mesocycleName ?? '').isNotEmpty) MacroTag(label: m.mesocycleName!, color: AppColors.chart2),
            if (type != null) MacroTag(label: type.label, color: MacroStyle.micro(type)),
          ]),
        ],
      ),
    );
  }

  // ── Eventos ───────────────────────────────────────────────────────

  Widget _eventsSection(TeamHome h) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroSectionTitle(
          title: 'Próximos eventos',
          icon: Icons.emoji_events_outlined,
          subtitle: h.events.isEmpty ? 'Nada en los próximos 4 meses' : 'Competencias y concentraciones',
        ),
        if (h.events.isEmpty)
          _emptyCard(Icons.event_busy_outlined, 'Agrega competencias a los macrociclos para verlas aquí.')
        else
          MacroCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
            child: Column(children: [
              for (var i = 0; i < h.events.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _eventRow(h.events[i]),
              ],
            ]),
          ),
      ],
    );
  }

  Widget _eventRow(TeamHomeEvent e) {
    final start = e.startDate?.toLocal();
    final isComp = e.type.toLowerCase().contains('compet');
    final color = isComp ? AppColors.chart5 : AppColors.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Row(
        children: [
          Container(
            width: 50,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(children: [
              Text(start == null ? '—' : '${start.day}',
                  style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: color)),
              Text(start == null ? '' : _month(start.month),
                  style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: color)),
            ]),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
              const SizedBox(height: AppSpace.s2),
              Text(
                [
                  if ((e.location ?? '').isNotEmpty) e.location!,
                  if (e.athletes.isNotEmpty)
                    e.athletes.length == 1 ? e.athletes.first : '${e.athletes.length} deportistas',
                ].join(' · ').ifEmpty(_typeLabel(e.type)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
          MacroTag(
            label: e.daysLeft == 0 ? 'Hoy' : (e.daysLeft == 1 ? 'Mañana' : 'En ${e.daysLeft} días'),
            color: e.daysLeft <= 14 ? AppColors.warning : AppColors.primary,
          ),
        ],
      ),
    );
  }

  // ── Evaluaciones ──────────────────────────────────────────────────

  Widget _evaluationsSection(TeamHome h) {
    final e = h.evaluations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroSectionTitle(
          title: 'Evaluaciones',
          icon: Icons.assignment_outlined,
          subtitle: '${e.total} terminadas en total',
          trailing: TextButton(onPressed: widget.onOpenEvaluations, child: const Text('Ir a evaluaciones')),
        ),
        if (e.active.isEmpty && e.recent.isEmpty)
          _emptyCard(Icons.assignment_add, 'Aún no hay evaluaciones del equipo. Empieza con una de fuerza, dirección o SAREMAS+.')
        else
          MacroCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final a in e.active) ...[
                  _activeEvalRow(a),
                  const Divider(height: 1),
                ],
                for (var i = 0; i < e.recent.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _recentEvalRow(e.recent[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _activeEvalRow(TeamHomeActiveEvaluation a) {
    final color = _kindColor(a.kind);
    return InkWell(
      onTap: widget.onOpenEvaluations,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              _kindBadge(a.kind),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.description.isEmpty ? _kindLabel(a.kind) : a.description,
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                  Text('${_kindLabel(a.kind)} · ${a.athletes} ${a.athletes == 1 ? 'deportista' : 'deportistas'}',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              MacroTag(label: 'En curso', color: AppColors.inProgress, icon: Icons.timelapse_rounded),
            ]),
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: LinearProgressIndicator(
                    value: a.progress,
                    minHeight: 6,
                    backgroundColor: AppColors.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Text('${a.throwsDone}/${a.totalThrows} lanz.',
                  style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _recentEvalRow(TeamHomeRecentEvaluation r) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Row(children: [
        _kindBadge(r.kind),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.description.isEmpty ? _kindLabel(r.kind) : r.description,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
            Text(
              '${_kindLabel(r.kind)} · ${r.date == null ? '' : MacroStyle.date(r.date!.toLocal())} · '
              '${r.athletes} ${r.athletes == 1 ? 'deportista' : 'deportistas'}',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        if (r.average != null)
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${r.average!.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: _kindColor(r.kind))),
            Text('promedio', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
      ]),
    );
  }

  Widget _kindBadge(String kind) {
    final color = _kindColor(kind);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Icon(_kindIcon(kind), color: color, size: 20),
    );
  }

  void _openAthlete(String athleteId) {
    final member = context.read<TeamProvider>().members.where((m) => m.userId == athleteId).firstOrNull;
    if (member == null) return;
    Navigator.of(context).pushNamed(AppRoutes.athleteProfile, arguments: Athlete.fromTeamMember(member));
  }

  // ── Comunes ───────────────────────────────────────────────────────

  Widget _emptyCard(IconData icon, String text) => MacroCard(
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))),
        ]),
      );

  Widget _message(IconData icon, String title, String text, {Widget? action}) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s40),
        child: MacroCard(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(children: [
            Icon(icon, color: AppColors.primary, size: 36),
            const SizedBox(height: AppSpace.s8),
            Text(title, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.s4),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            if (action != null) ...[const SizedBox(height: AppSpace.s12), action],
          ]),
        ),
      );

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  static const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

  static String _month(int m) => _months[m - 1].toUpperCase();
  static String _weekday(DateTime d) {
    final w = _weekdays[d.weekday - 1];
    return '${w[0].toUpperCase()}${w.substring(1)} ${d.day} de ${_months[d.month - 1]}';
  }

  static String _typeLabel(String type) => switch (type.toLowerCase()) {
        'competencia' => 'Competencia',
        'concentracion' || 'concentración' => 'Concentración',
        'campus' => 'Campus',
        'evaluacion' || 'evaluación' => 'Evaluación',
        'descanso' => 'Descanso',
        _ => 'Evento',
      };
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
