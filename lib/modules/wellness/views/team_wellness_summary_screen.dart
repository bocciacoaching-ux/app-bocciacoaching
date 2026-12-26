import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/wellness_exceptions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/team.dart';
import '../../../data/models/wellness.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/wellness_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../wellness_followup.dart';
import '../wellness_navigation.dart';
import '../widgets/follow_up_widgets.dart';
import '../widgets/readiness_style.dart';
import '../widgets/team_wellness_insights.dart';
import '../../../core/reports/team_wellness.dart';
import '../../shared/widgets/stats_layout.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/feature_tour.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';

/// Resumen diario del bienestar del equipo (entrenador):
/// `GET /teams/{teamId}/wellness/summary?date=`.
class TeamWellnessSummaryScreen extends StatefulWidget {
  const TeamWellnessSummaryScreen({super.key});

  @override
  State<TeamWellnessSummaryScreen> createState() =>
      _TeamWellnessSummaryScreenState();
}

class _TeamWellnessSummaryScreenState extends State<TeamWellnessSummaryScreen> {
  Team? _team;
  late DateTime _date;
  TeamWellnessSummary? _summary;

  /// Historial de 30 días hasta [_date] (mapa, tendencia, alertas y dimensiones).
  TeamWellnessHistory? _history;
  String? _historyError;
  bool _loading = false;
  String? _error;
  bool _forbidden = false;

  /// Filtro de la lista (`null` = todos).
  AthleteAttention? _filter;

  @override
  void initState() {
    super.initState();
    _date = context.read<WellnessProvider>().localToday;
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final teamProvider = context.read<TeamProvider>();
    if (teamProvider.teams.isEmpty) {
      final userId = context.read<SessionProvider>().session?.userId;
      if (userId != null) await teamProvider.fetchTeams(userId);
    }
    if (!mounted) return;
    setState(() => _team = teamProvider.selectedTeam ??
        (teamProvider.teams.isNotEmpty ? teamProvider.teams.first : null));
    await _load();
  }

  Future<void> _load() async {
    final team = _team;
    if (team == null) return;
    setState(() {
      _loading = _summary == null;
      _error = null;
      _forbidden = false;
    });
    final service = context.read<WellnessProvider>().service;
    // El historial va en paralelo y su error no impide ver el resumen del día.
    final history = service
        .getTeamHistory(team.teamId, days: 30, to: _date)
        .then<Object?>((h) => h)
        .catchError((Object e) => e);
    try {
      final summary = await service.getTeamSummary(team.teamId, date: _date);
      final h = await history;
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _history = h is TeamWellnessHistory ? h : null;
        _historyError = h is TeamWellnessHistory
            ? null
            : (h is WellnessException ? h.message : 'teamWellnessSummary.noPudoCargarHistorial'.tr);
      });
    } on WellnessForbidden catch (e) {
      if (!mounted) return;
      setState(() {
        _summary = null;
        _forbidden = true;
        _error = e.message;
      });
    } on WellnessException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final today = context.read<WellnessProvider>().localToday;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today.subtract(Duration(days: 365)),
      lastDate: today,
      helpText: 'teamWellnessSummary.fechaResumen'.tr,
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _summary = null;
      _history = null;
    });
    await _load();
  }

  Future<void> _registerFor(PendingAthlete athlete) async {
    await Navigator.of(context).pushNamed(
      AppRoutes.wellnessQuestionnaire,
      arguments: WellnessQuestionnaireArgs.assisted(
        athleteId: athlete.athleteId,
        athleteName: athlete.athleteName,
        teamId: _team?.teamId,
        date: _date,
      ),
    );
    if (mounted) await _load();
  }

  // ── Recorrido de la pantalla ────────────────────────────────────────
  final _scroll = ScrollController();
  final _kFilters = GlobalKey();
  final _kKpis = GlobalKey();
  final _kResponses = GlobalKey();
  final _kAlerts = GlobalKey();
  final _kHeatmap = GlobalKey();
  static const _tourId = 'coach_bienestar';

  List<TourStep> _tourSteps() => [
        TourStep(
          target: _kFilters,
          title: 'tour.bienEq.filtro.titulo'.tr,
          body: 'tour.bienEq.filtro'.tr,
        ),
        TourStep(
          target: _kKpis,
          title: 'tour.bienEq.numeros.titulo'.tr,
          body: 'tour.bienEq.numeros'.tr,
        ),
        TourStep(
          target: _kResponses,
          title: 'tour.bienEq.respuestas.titulo'.tr,
          body: 'tour.bienEq.respuestas'.tr,
        ),
        TourStep(
          target: _kAlerts,
          title: 'tour.bienEq.vigilar.titulo'.tr,
          body: 'tour.bienEq.vigilar'.tr,
        ),
        TourStep(
          target: _kHeatmap,
          title: 'tour.bienEq.historial.titulo'.tr,
          body: 'tour.bienEq.historial'.tr,
        ),
      ];

  void _startTour() => FeatureTour.start(context, id: _tourId, steps: _tourSteps(), scroll: _scroll);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teams = context.watch<TeamProvider>().teams;
    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(activeRoute: AppDrawerRoute.bienestar),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('nav.bienestarEquipo'.tr,
            style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          if (_summary != null) FeatureTourButton(onPressed: _startTour),
          NotificationBell(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: FeatureTourAutoStart(
            id: _tourId,
            ready: _summary != null,
            steps: _tourSteps,
            scroll: _scroll,
            child: ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
            children: [
              _Filters(
                key: _kFilters,
                teams: teams,
                team: _team,
                date: _date,
                onTeamChanged: (t) {
                  setState(() {
                    _team = t;
                    _summary = null;
                    _history = null;
                  });
                  _load();
                },
                onPickDate: _pickDate,
              ),
              SizedBox(height: AppSpace.s16),
              ..._buildContent(teams),
            ],
          ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContent(List<Team> teams) {
    if (teams.isEmpty && !_loading) {
      return [_Empty(message: 'teamWellnessSummary.noTienesEquiposTodavia'.tr)];
    }
    if (_loading) {
      return [
        Padding(
          padding: EdgeInsets.all(AppSpace.s40),
          child: Center(
              child: CircularProgressIndicator(color: AppColors.primary)),
        ),
      ];
    }
    if (_forbidden) {
      return [_Empty(message: _error ?? 'teamWellnessSummary.sinPermiso'.tr, icon: Symbols.lock_outline_rounded)];
    }
    final summary = _summary;
    if (summary == null) {
      return [
        _Empty(message: _error ?? 'teamMacrocycle.seleccionaEquipo'.tr),
        if (_error != null)
          Center(
            child: AppButton.primary(onPressed: _load, icon: const Icon(Symbols.refresh_rounded), child: Text('ic.reintentar'.tr)),
          ),
      ];
    }

    // Banderas rojas del seguimiento primero; el resto en el orden del
    // backend (rojos primero).
    bool isRed(WellnessAssessment a) =>
        evaluatePainFlag(a.followUp) == FollowUpFlag.red;
    final sorted = [
      ...summary.assessments.where(isRed),
      ...summary.assessments.where((a) => !isRed(a)),
    ];
    final visible = _filter == null
        ? sorted
        : sorted.where((a) => attentionFor(a) == _filter).toList();

    final history = _history;
    final analytics = history == null ? null : TeamWellnessAnalytics(history, _date);
    final redFlags = summary.assessments.where(isRed).length;

    final responses = StatsCard(
      key: _kResponses,
      title: 'teamWellnessSummary.respuestasDia'.tr,
      subtitle: 'teamWellnessSummary.tocaParaVerDetalle'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (summary.assessments.isNotEmpty) ...[
            _AttentionFilter(
              assessments: summary.assessments,
              selected: _filter,
              onChanged: (f) => setState(() => _filter = f),
            ),
            const SizedBox(height: AppSpace.s8),
            if (visible.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
                child: Text('teamWellnessSummary.ningunAtletaEsteFiltro'.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppType.body, color: AppColors.textSecondary)),
              ),
            for (final a in visible) ...[
              _AssessmentTile(
                assessment: a,
                onTap: () => WellnessNavigation.openResult(context, a),
              ),
              const SizedBox(height: AppSpace.s8),
            ],
          ] else
            Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpace.s8),
              child: Text('teamWellnessInsights.nadieHaRespondidoEste'.tr,
                  style: TextStyle(fontSize: AppType.body, color: AppColors.textSecondary)),
            ),
          if (summary.pendingAthletes.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s4),
            _SectionTitle('tws.pendientes'.trParams({'a': '${summary.pendingAthletes.length}'})),
            for (final p in summary.pendingAthletes) ...[
              _PendingTile(athlete: p, onRegister: () => _registerFor(p)),
              const SizedBox(height: AppSpace.s8),
            ],
          ],
        ],
      ),
    );

    void openAthlete(TeamWellnessAthlete a) =>
        WellnessNavigation.openHistory(context, athleteId: a.id, athleteName: a.name);

    final historyMessage = StatsCard(
      title: 'teamWellnessSummary.historialEquipo'.tr,
      child: StatsMessage(
        icon: Symbols.cloud_off_rounded,
        text: _historyError ?? 'teamWellnessSummary.noPudoCargarHistorial'.tr,
        action: TextButton(onPressed: _load, child: Text('ic.reintentar'.tr)),
      ),
    );

    return [
      StatsKpiGrid(key: _kKpis, teamWellnessKpis(
        completed: summary.completed,
        total: summary.totalAthletes,
        pendingNames: [for (final p in summary.pendingAthletes) p.athleteName],
        green: summary.green,
        yellow: summary.yellow,
        red: summary.red,
        redFlags: redFlags,
        analytics: analytics,
      )),
      const SizedBox(height: AppSpace.s12),
      // Primero lo de hoy (respuestas, a quién vigilar, cómo está el equipo);
      // después el historial (mapa de 14 días y tendencia).
      LayoutBuilder(builder: (context, c) {
        const gap = 12.0;
        final alerts = analytics == null
            ? null
            : TeamWellnessAlerts(key: _kAlerts, alerts: analytics.alerts, onAthlete: openAthlete);
        final dims = analytics == null ? null : TeamWellnessDimensions(dimensions: analytics.dimensions);
        final Widget today;
        if (c.maxWidth >= 1000 && alerts != null) {
          // Escritorio: respuestas a la izquierda y, al lado, el resumen.
          final side = (c.maxWidth - gap) / 3;
          today = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: responses),
            const SizedBox(width: gap),
            SizedBox(
              width: side,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                alerts,
                const SizedBox(height: gap),
                dims!,
              ]),
            ),
          ]);
        } else {
          today = StatsGrid(equalHeight: true, [
            StatsCell.wide(responses),
            if (alerts != null) StatsCell(3, alerts),
            if (dims != null) StatsCell(3, dims),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          today,
          const SizedBox(height: gap),
          if (analytics == null)
            historyMessage
          else ...[
            TeamWellnessHeatmap(key: _kHeatmap, analytics: analytics, onAthlete: openAthlete),
            const SizedBox(height: gap),
            TeamWellnessTrend(analytics: analytics),
          ],
        ]);
      }),
      if (summary.assessments.isEmpty && summary.pendingAthletes.isEmpty)
        _Empty(message: 'tws.sinAtletas'.tr),
    ];
  }
}

class _Filters extends StatelessWidget {
  final List<Team> teams;
  final Team? team;
  final DateTime date;
  final ValueChanged<Team> onTeamChanged;
  final VoidCallback onPickDate;

  const _Filters({
    super.key,
    required this.teams,
    required this.team,
    required this.date,
    required this.onTeamChanged,
    required this.onPickDate,
  });

  @override
  Widget build(BuildContext context) {
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    final selectedId = team?.teamId;
    return Wrap(
      spacing: AppSpace.s12,
      runSpacing: AppSpace.s12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: 220, maxWidth: 360),
          child: DropdownButtonFormField<String>(
            key: ValueKey('team-$selectedId'),
            initialValue: teams.any((t) => t.teamId == selectedId)
                ? selectedId
                : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'teamMacrocycle.equipo'.tr,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final t in teams)
                DropdownMenuItem(value: t.teamId, child: Text(t.nameTeam)),
            ],
            onChanged: (id) {
              final t = teams.where((t) => t.teamId == id);
              if (t.isNotEmpty) onTeamChanged(t.first);
            },
          ),
        ),
        // Misma altura que el selector de equipo.
        SizedBox(
          height: 56,
          child: AppButton.secondary(onPressed: onPickDate, icon: const Icon(Symbols.event_rounded), child: Text('teamWellnessSummary.fecha'.trParams({'a': '$dateText'}))),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: AppSpace.s8),
        child: Semantics(
          header: true,
          child: Text(text,
              style:
                  TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
        ),
      );
}

class _AssessmentTile extends StatelessWidget {
  final WellnessAssessment assessment;
  final VoidCallback onTap;
  const _AssessmentTile({required this.assessment, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final alerts = assessment.feedback?.itemAlerts ?? [];
    final detail = followUpAlerts(assessment.followUp);
    final redFlag =
        detail.isNotEmpty && detail.first.flag == FollowUpFlag.red;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          constraints: BoxConstraints(minHeight: 56),
          padding: EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: redFlag ? ReadinessStyle.red : AppColors.surfaceVariant,
              width: redFlag ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(assessment.athleteName ?? 'tablero.atleta'.tr,
                        style: TextStyle(
                            fontSize: AppType.body, fontWeight: FontWeight.w700)),
                  ),
                  Flexible(child: ReadinessChip(assessment: assessment)),
                ],
              ),
              // Detalle del seguimiento (más grave primero).
              for (final alert in detail) FollowUpAlertLine(alert: alert),
              for (final alert in alerts)
                Padding(
                  padding: EdgeInsets.only(top: AppSpace.s6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Symbols.warning_amber_rounded,
                          size: 16, color: AppColors.readinessAmber),
                      SizedBox(width: AppSpace.s6),
                      Expanded(
                        child: Text(alert.message,
                            style: TextStyle(
                                fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filtros [Todos] [Banderas rojas] [En precaución] [Óptimos], con el
/// número de atletas en cada uno.
class _AttentionFilter extends StatelessWidget {
  final List<WellnessAssessment> assessments;
  final AthleteAttention? selected;
  final ValueChanged<AthleteAttention?> onChanged;

  const _AttentionFilter({
    required this.assessments,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    int count(AthleteAttention a) =>
        assessments.where((x) => attentionFor(x) == a).length;
    final options = <(AthleteAttention?, String, IconData)>[
      (null, 'tws.todos'.trParams({'a': '${assessments.length}'}), Symbols.groups_rounded),
      (
        AthleteAttention.redFlag,
        'tws.banderas'.trParams({'a': '${count(AthleteAttention.redFlag)}'}),
        Symbols.report_rounded
      ),
      (
        AthleteAttention.caution,
        'teamWellnessSummary.precaucion'.trParams({'a': '${count(AthleteAttention.caution)}'}),
        Symbols.warning_amber_rounded
      ),
      (
        AthleteAttention.optimal,
        'teamWellnessSummary.optimos'.trParams({'a': '${count(AthleteAttention.optimal)}'}),
        Symbols.check_circle_rounded
      ),
    ];
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: 0,
      children: [
        for (final (value, label, icon) in options)
          ChoiceChip(
            selected: selected == value,
            onSelected: (_) => onChanged(value),
            avatar: Icon(icon,
                size: 18,
                color: switch (value) {
                  AthleteAttention.redFlag => ReadinessStyle.red,
                  AthleteAttention.caution => AppColors.warning,
                  AthleteAttention.optimal => ReadinessStyle.green,
                  _ => AppColors.textSecondary,
                }),
            showCheckmark: false,
            label: Text(label),
            labelStyle: TextStyle(
              fontSize: AppType.bodySm,
              color: AppColors.textPrimary,
              fontWeight:
                  selected == value ? FontWeight.w700 : FontWeight.w400,
            ),
            selectedColor: AppColors.primary20,
            backgroundColor: AppColors.surface,
            side: BorderSide(
                color: selected == value
                    ? AppColors.primary
                    : AppColors.border),
            materialTapTargetSize: MaterialTapTargetSize.padded,
          ),
      ],
    );
  }
}

class _PendingTile extends StatelessWidget {
  final PendingAthlete athlete;
  final VoidCallback onRegister;
  const _PendingTile({required this.athlete, required this.onRegister});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final name = Row(children: [
          Icon(Symbols.schedule_rounded, color: AppColors.iconMuted),
          SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(athlete.athleteName,
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600)),
          ),
        ]);
        final button = AppButton.secondary(
            onPressed: onRegister,
            size: AppButtonSize.sm,
            icon: const Icon(Symbols.edit_note_rounded),
            child: Text('bn.asistido'.tr));
        // Nombre a la izquierda y botón a la derecha; si no entra, uno debajo del otro.
        return c.maxWidth >= 380
            ? Row(children: [Expanded(child: name), const SizedBox(width: AppSpace.s8), button])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                name,
                const SizedBox(height: AppSpace.s8),
                button,
              ]);
      }),
    );
  }
}

class _Empty extends StatelessWidget {
  final String message;
  final IconData icon;
  const _Empty({required this.message, this.icon = Symbols.info_rounded});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpace.s40, horizontal: AppSpace.s16),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.iconMuted),
          SizedBox(height: AppSpace.s12),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppType.body)),
        ],
      ),
    );
  }
}
