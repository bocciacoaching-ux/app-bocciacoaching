import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/team_home_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/team_home.dart';
import '../../../data/models/team_member.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/adaptive_layout.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../views/athletes_screen.dart' show Athlete;
import 'live_training_widgets.dart';
import 'macrocycle_style.dart';
import '../views/training_session_detail_screen.dart' show openSessionDetail;
import '../../../core/theme/app_dimens.dart';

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

  const CoachTeamHome({
    super.key,
    required this.quickActions,
    required this.onOpenEvaluations,
    required this.fallback,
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
          action: FilledButton.icon(
            onPressed: () => _load(teamId),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reintentar'),
          ));
    } else {
      body = _content(home, teamProvider.members);
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: SingleChildScrollView(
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
    final byId = {for (final m in members) m.userId: m};
    final wellness = h.wellness.available ? _wellnessSection(h.wellness, byId) : null;
    final today = h.todaySessions.isNotEmpty ? _todaySessionsSection(h) : null;

    Widget stack(List<Widget?> items) {
      final list = items.whereType<Widget>().toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.s24),
          list[i],
        ],
      ]);
    }

    Widget pair(Widget? a, Widget? b) {
      if (a == null && b == null) return const SizedBox.shrink();
      if (a == null || b == null) return a ?? b!;
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: AppSpace.s20),
        Expanded(child: b),
      ]);
    }

    return LayoutBuilder(builder: (context, c) {
      final top = <Widget>[
        _header(h),
        const SizedBox(height: AppSpace.s16),
        // Atletas entrenando en este momento (solo aparece si hay alguno).
        LiveNowBanner(onOpen: () => Navigator.of(context).pushNamed(AppRoutes.liveTrainings)),
        _kpis(h),
        const SizedBox(height: AppSpace.s20),
      ];

      // ── Computador: tablero. Izquierda lo del equipo (bienestar, evaluaciones,
      //    rendimiento); derecha lo del día (acciones, sesiones, planificación, eventos).
      if (c.maxWidth >= _boardBreakpoint) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...top,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 7,
              child: stack([wellness, _evaluationsSection(h), _performanceSection(h, byId)]),
            ),
            const SizedBox(width: AppSpace.s24),
            Expanded(
              flex: 5,
              child: stack([widget.quickActions, today, _planningSection(h), _eventsSection(h)]),
            ),
          ]),
        ]);
      }

      // ── Tablet: secciones de a dos.
      if (c.maxWidth >= _pairBreakpoint) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...top,
          widget.quickActions,
          const SizedBox(height: AppSpace.s24),
          if (wellness != null || today != null) ...[
            pair(wellness, today),
            const SizedBox(height: AppSpace.s24),
          ],
          pair(_planningSection(h), _eventsSection(h)),
          const SizedBox(height: AppSpace.s24),
          pair(_evaluationsSection(h), _performanceSection(h, byId)),
        ]);
      }

      // ── Celular: una columna.
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ...top,
        widget.quickActions,
        const SizedBox(height: AppSpace.s24),
        stack([
          if (today != null) today,
          wellness,
          _planningSection(h),
          _eventsSection(h),
          _evaluationsSection(h),
          _performanceSection(h, byId),
        ]),
      ]);
    });
  }

  // ── Encabezado ──────────────────────────────────────────────────────

  Widget _header(TeamHome h) {
    final firstName = context.watch<SessionProvider>().session?.firstName ?? '';
    final today = h.today ?? DateTime.now();
    return MacroHeader(
      title: firstName.isEmpty ? '¡Hola!' : '¡Hola, ${firstName.split(' ').first}!',
      subtitle: [
        h.teamName,
        if ((h.country ?? '').isNotEmpty) h.country!,
        _weekday(today),
      ].join(' · '),
      icon: Icons.groups_rounded,
      chips: [
        MacroHeaderChip(
          icon: Icons.person_outline_rounded,
          label: '${h.athletesTotal} ${h.athletesTotal == 1 ? 'deportista' : 'deportistas'}',
        ),
        for (final c in h.byCategory.take(4))
          MacroHeaderChip(icon: Icons.emoji_events_outlined, label: '${c.label} · ${c.count}'),
        if (h.todaySessionsPlanned > 0)
          MacroHeaderChip(
            icon: Icons.sports_handball_rounded,
            label: '${h.todaySessionsPlanned} ${h.todaySessionsPlanned == 1 ? 'sesión' : 'sesiones'} hoy',
            highlight: true,
          ),
      ],
    );
  }

  // ── Indicadores ─────────────────────────────────────────────────────

  Widget _kpis(TeamHome h) {
    final w = h.wellness;
    final e = h.evaluations;
    final evalDiff = e.last30Days - e.previous30Days;
    final overall = h.performance.overall;

    final items = <_Kpi>[
      if (w.available)
        _Kpi(
          icon: Icons.favorite_rounded,
          color: w.red > 0 ? AppColors.readinessRed : (w.yellow > 0 ? AppColors.readinessAmber : AppColors.readinessGreen),
          label: 'Bienestar hoy',
          value: '${w.completed}/${w.total}',
          caption: w.red > 0
              ? '${w.red} en rojo · ${w.pending} sin responder'
              : w.pending > 0
                  ? '${w.pending} sin responder'
                  : 'Todos respondieron',
        ),
      _Kpi(
        icon: Icons.assignment_turned_in_outlined,
        color: AppColors.primary,
        label: 'Evaluaciones · 30 días',
        value: '${e.last30Days}',
        caption: e.active.isNotEmpty
            ? '${e.active.length} en curso'
            : e.lastDate != null
                ? 'Última: ${MacroStyle.date(e.lastDate!.toLocal())}'
                : 'Sin evaluaciones aún',
        trend: e.previous30Days == 0 && e.last30Days == 0 ? null : evalDiff.toDouble(),
        trendSuffix: ' vs mes anterior',
      ),
      _Kpi(
        icon: Icons.insights_rounded,
        color: AppColors.chart2,
        label: 'Rendimiento medio',
        value: overall == null ? '—' : '${overall.toStringAsFixed(1)}%',
        caption: [
          if (h.performance.strengthAverage != null) 'F ${h.performance.strengthAverage!.toStringAsFixed(0)}%',
          if (h.performance.directionAverage != null) 'D ${h.performance.directionAverage!.toStringAsFixed(0)}%',
          if (h.performance.saremasAverage != null) 'S+ ${h.performance.saremasAverage!.toStringAsFixed(0)}%',
        ].join(' · ').ifEmpty('Última evaluación de cada deportista'),
      ),
      _Kpi(
        icon: Icons.event_available_rounded,
        color: AppColors.chart3,
        label: 'Sesiones de la semana',
        value: '${h.weekSessionsCompleted}/${h.weekSessionsPlanned}',
        caption: h.weekSessionsPlanned == 0 ? 'Sin sesiones programadas' : 'completadas',
      ),
    ];

    return LayoutBuilder(builder: (context, c) {
      final columns = c.maxWidth > 760 ? 4 : 2;
      final width = (c.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(
        spacing: AppSpace.s12,
        runSpacing: AppSpace.s12,
        children: [for (final k in items) SizedBox(width: width, child: _KpiTile(k))],
      );
    });
  }

  // ── Bienestar ──────────────────────────────────────────────────────

  Widget _wellnessSection(TeamHomeWellness w, Map<String, TeamMember> byId) {
    final total = w.total == 0 ? 1 : w.total;
    Widget seg(int n, Color c) => n == 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(color: c));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroSectionTitle(
          title: 'Bienestar de hoy',
          icon: Icons.favorite_outline_rounded,
          subtitle: '${w.completed} de ${w.total} respondieron el cuestionario',
          trailing: TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.teamWellness),
            child: const Text('Ver detalle'),
          ),
        ),
        MacroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 12,
                  child: w.total == 0
                      ? Container(color: AppColors.surfaceVariant)
                      : Row(children: [
                          seg(w.green, AppColors.readinessGreen),
                          seg(w.yellow, AppColors.readinessAmber),
                          seg(w.red, AppColors.readinessRed),
                          seg(total - w.green - w.yellow - w.red, AppColors.surfaceVariant),
                        ]),
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
                _legend(AppColors.readinessGreen, 'Óptimo ${w.green}'),
                _legend(AppColors.readinessAmber, 'Precaución ${w.yellow}'),
                _legend(AppColors.readinessRed, 'Riesgo ${w.red}'),
                _legend(AppColors.iconMuted, 'Sin responder ${w.pending}'),
              ]),
              if (w.alerts.isNotEmpty) ...[
                const Divider(height: 24),
                Text('Requieren atención hoy',
                    style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s8),
                for (final a in w.alerts)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
                    child: Row(children: [
                      UserAvatar(image: byId[a.athleteId]?.image, name: a.athleteName, radius: 16, fontSize: AppType.caption),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.athleteName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
                          if ((a.observations ?? '').trim().isNotEmpty)
                            Text(a.observations!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                        ]),
                      ),
                      MacroTag(
                        label: '${a.isRed ? 'Riesgo' : 'Precaución'} · ${a.totalScore}/25',
                        color: a.isRed ? AppColors.error : AppColors.warning,
                      ),
                    ]),
                  ),
              ],
              if (w.pendingAthletes.isNotEmpty) ...[
                const Divider(height: 24),
                Text('Sin responder (${w.pending})',
                    style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s8),
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                  for (final p in w.pendingAthletes)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: UserAvatar(image: byId[p.$1]?.image, name: p.$2, radius: 11, fontSize: AppType.caption),
                      label: Text(p.$2.split(' ').first, style: const TextStyle(fontSize: AppType.label)),
                      backgroundColor: AppColors.background,
                      side: BorderSide.none,
                    ),
                ]),
              ],
            ],
          ),
        ),
      ],
    );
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
            borderRadius: BorderRadius.circular(4),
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
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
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
                  borderRadius: BorderRadius.circular(4),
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
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
      child: Icon(_kindIcon(kind), color: color, size: 20),
    );
  }

  // ── Rendimiento ───────────────────────────────────────────────────

  Widget _performanceSection(TeamHome h, Map<String, TeamMember> byId) {
    final evaluated = h.performance.athletes.where((a) => a.overall != null).toList();
    final top = evaluated.take(5).toList();
    final now = DateTime.now();
    final attention = h.performance.athletes.where((a) {
      final stale = a.lastEvaluationDate == null || now.difference(a.lastEvaluationDate!.toLocal()).inDays > 45;
      final dropping = (a.trend ?? 0) <= -5;
      return stale || dropping;
    }).take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroSectionTitle(
          title: 'Rendimiento del equipo',
          icon: Icons.leaderboard_outlined,
          subtitle: 'Última evaluación de cada deportista',
          trailing: TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.statistics),
            child: const Text('Estadísticas'),
          ),
        ),
        TwoColumnSection(
          left: top.isEmpty
              ? _emptyCard(Icons.insights_outlined, 'Cuando termines evaluaciones verás aquí a tus mejores deportistas.')
              : MacroCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
                  child: Column(children: [
                    for (var i = 0; i < top.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _athleteRow(top[i], byId, rank: i + 1),
                    ],
                  ]),
                ),
          right: attention.isEmpty
              ? _emptyCard(Icons.verified_outlined, 'Todos los deportistas tienen evaluaciones recientes y sin caídas.')
              : MacroCard(
                  accent: AppColors.warning,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s4),
                        child: Text('Requieren atención',
                            style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.warning)),
                      ),
                      for (var i = 0; i < attention.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _attentionRow(attention[i], byId),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  void _openAthlete(String athleteId) {
    final member = context.read<TeamProvider>().members.where((m) => m.userId == athleteId).firstOrNull;
    if (member == null) return;
    Navigator.of(context).pushNamed(AppRoutes.athleteProfile, arguments: Athlete.fromTeamMember(member));
  }

  Widget _athleteRow(TeamHomeAthletePerformance a, Map<String, TeamMember> byId, {required int rank}) {
    final medal = switch (rank) {
      1 => AppColors.chart5,
      2 => AppColors.iconMuted,
      3 => AppColors.medalBronze,
      _ => AppColors.primary30,
    };
    final t = a.trend;
    return InkWell(
      onTap: () => _openAthlete(a.athleteId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        child: Row(children: [
          SizedBox(
            width: 22,
            child: Text('$rank', textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold, color: medal, fontSize: AppType.bodySm)),
          ),
          const SizedBox(width: AppSpace.s6),
          UserAvatar(image: byId[a.athleteId]?.image, name: a.athleteName, radius: 17, fontSize: AppType.caption),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.athleteName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
              Text(
                [
                  if ((a.category ?? '').isNotEmpty) a.category!,
                  if (a.strength != null) 'F ${a.strength!.toStringAsFixed(0)}%',
                  if (a.direction != null) 'D ${a.direction!.toStringAsFixed(0)}%',
                  if (a.saremas != null) 'S+ ${a.saremas!.toStringAsFixed(0)}%',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${a.overall!.toStringAsFixed(1)}%',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body, color: AppColors.textPrimary)),
            if (t != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(t >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    size: 14, color: t >= 0 ? AppColors.trendUp : AppColors.trendDown),
                Text(' ${t >= 0 ? '+' : ''}${t.toStringAsFixed(1)}',
                    style: TextStyle(fontSize: AppType.caption, color: t >= 0 ? AppColors.trendUp : AppColors.trendDown)),
              ]),
          ]),
        ]),
      ),
    );
  }

  Widget _attentionRow(TeamHomeAthletePerformance a, Map<String, TeamMember> byId) {
    final last = a.lastEvaluationDate?.toLocal();
    final reason = last == null
        ? 'Sin evaluaciones registradas'
        : DateTime.now().difference(last).inDays > 45
            ? 'Sin evaluar desde ${MacroStyle.dateYear(last)}'
            : 'Bajó ${a.trend!.abs().toStringAsFixed(1)} pts en su última evaluación';
    return InkWell(
      onTap: () => _openAthlete(a.athleteId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        child: Row(children: [
          UserAvatar(image: byId[a.athleteId]?.image, name: a.athleteName, radius: 17, fontSize: AppType.caption),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.athleteName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
              Text(reason, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
        ]),
      ),
    );
  }

  // ── Sesiones de hoy ───────────────────────────────────────────────

  Widget _todaySessionsSection(TeamHome h) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroSectionTitle(
          title: 'Sesiones de hoy',
          icon: Icons.sports_handball_rounded,
          subtitle: '${h.todaySessionsPlanned} programadas',
          trailing: TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.microcycleOverview),
            child: const Text('Entrenamiento'),
          ),
        ),
        MacroCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          child: Column(children: [
            for (var i = 0; i < h.todaySessions.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _sessionRow(h.todaySessions[i]),
            ],
          ]),
        ),
      ],
    );
  }

  Widget _sessionRow(TeamHomeSession s) {
    final color = s.isDone
        ? AppColors.success
        : s.statusKey == 'en_proceso'
            ? AppColors.inProgress
            : s.statusKey == 'cancelada'
                ? AppColors.error
                : AppColors.primary;
    final label = switch (s.statusKey) {
      'terminada' || 'finalizada' => 'Completada',
      'en_proceso' => 'En proceso',
      'cancelada' => 'Cancelada',
      _ => 'Programada',
    };
    final type = (s.microcycleType ?? '').isEmpty ? null : MicrocycleType.parse(s.microcycleType);
    return InkWell(
      onTap: () => openSessionDetail(context, s.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.athleteName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
              Text(
                [s.macrocycleName, if (s.duration > 0) '${s.duration} min', if (type != null) type.label].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            ]),
          ),
          MacroTag(label: label, color: color),
        ]),
      ),
    );
  }

  // ── Comunes ───────────────────────────────────────────────────────

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.s6),
        Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);

  Widget _emptyCard(IconData icon, String text) => MacroCard(
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(11)),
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

class _Kpi {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String caption;
  final double? trend;
  final String trendSuffix;
  const _Kpi({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.caption,
    this.trend,
    this.trendSuffix = '',
  });
}

class _KpiTile extends StatelessWidget {
  final _Kpi k;
  const _KpiTile(this.k);

  @override
  Widget build(BuildContext context) {
    final t = k.trend;
    return MacroCard(
      padding: const EdgeInsets.all(AppSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: k.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
              child: Icon(k.icon, size: 17, color: k.color),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(k.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            ),
          ]),
          const SizedBox(height: AppSpace.s8),
          Text(k.value,
              maxLines: 1,
              style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s2),
          Text(k.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          if (t != null && t != 0) ...[
            const SizedBox(height: AppSpace.s6),
            MacroTag(
              label: '${t > 0 ? '+' : ''}${t.toStringAsFixed(0)}${k.trendSuffix}',
              color: t > 0 ? AppColors.trendUp : AppColors.trendDown,
              icon: t > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            ),
          ],
        ],
      ),
    );
  }
}
