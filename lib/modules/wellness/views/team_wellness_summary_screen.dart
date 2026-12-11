import 'package:flutter/material.dart';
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
import '../../../core/theme/app_dimens.dart';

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
    try {
      final summary = await context
          .read<WellnessProvider>()
          .service
          .getTeamSummary(team.teamId, date: _date);
      if (!mounted) return;
      setState(() => _summary = summary);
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
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today,
      helpText: 'Fecha del resumen',
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _summary = null;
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

  @override
  Widget build(BuildContext context) {
    final teams = context.watch<TeamProvider>().teams;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.bienestar),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text('Bienestar del equipo',
            style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
            children: [
              _Filters(
                teams: teams,
                team: _team,
                date: _date,
                onTeamChanged: (t) {
                  setState(() {
                    _team = t;
                    _summary = null;
                  });
                  _load();
                },
                onPickDate: _pickDate,
              ),
              const SizedBox(height: AppSpace.s16),
              ..._buildContent(teams),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContent(List<Team> teams) {
    if (teams.isEmpty && !_loading) {
      return const [_Empty(message: 'No tienes equipos todavía.')];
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
      return [_Empty(message: _error ?? 'Sin permiso.', icon: Icons.lock_outline)];
    }
    final summary = _summary;
    if (summary == null) {
      return [
        _Empty(message: _error ?? 'Selecciona un equipo.'),
        if (_error != null)
          Center(
            child: FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: AppColors.primaryFill),
            ),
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

    return [
      _Counters(summary: summary),
      const SizedBox(height: AppSpace.s16),
      if (summary.assessments.isNotEmpty) ...[
        const _SectionTitle('Respuestas'),
        _AttentionFilter(
          assessments: summary.assessments,
          selected: _filter,
          onChanged: (f) => setState(() => _filter = f),
        ),
        const SizedBox(height: AppSpace.s8),
        if (visible.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
            child: Text('Ningún atleta en este filtro.',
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
        const SizedBox(height: AppSpace.s8),
      ],
      if (summary.pendingAthletes.isNotEmpty) ...[
        _SectionTitle('Pendientes (${summary.pendingAthletes.length})'),
        for (final p in summary.pendingAthletes) ...[
          _PendingTile(athlete: p, onRegister: () => _registerFor(p)),
          const SizedBox(height: AppSpace.s8),
        ],
      ],
      if (summary.assessments.isEmpty && summary.pendingAthletes.isEmpty)
        const _Empty(message: 'No hay atletas en este equipo.'),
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
          constraints: const BoxConstraints(minWidth: 220, maxWidth: 360),
          child: DropdownButtonFormField<String>(
            key: ValueKey('team-$selectedId'),
            initialValue: teams.any((t) => t.teamId == selectedId)
                ? selectedId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Equipo',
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
        OutlinedButton.icon(
          onPressed: onPickDate,
          icon: const Icon(Icons.event_rounded),
          label: Text('Fecha: $dateText'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
        ),
      ],
    );
  }
}

class _Counters extends StatelessWidget {
  final TeamWellnessSummary summary;
  const _Counters({required this.summary});

  @override
  Widget build(BuildContext context) {
    Widget counter(String label, int value, Color color) => Expanded(
          child: Semantics(
            label: '$label: $value',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text('$value',
                      style: TextStyle(
                          fontSize: AppType.headline,
                          fontWeight: FontWeight.w900,
                          color: color)),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: AppType.label, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: '${summary.completed} de ${summary.totalAthletes} '
                'atletas respondieron',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${summary.completed}/${summary.totalAthletes} respondieron',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: AppType.body),
                ),
                const SizedBox(height: AppSpace.s8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: summary.progress,
                    minHeight: 8,
                    backgroundColor: AppColors.surfaceVariant,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          Row(
            children: [
              counter('Verde', summary.green, ReadinessStyle.green),
              const SizedBox(width: AppSpace.s8),
              counter('Amarillo', summary.yellow, ReadinessStyle.amber),
              const SizedBox(width: AppSpace.s8),
              counter('Rojo', summary.red, ReadinessStyle.red),
              const SizedBox(width: AppSpace.s8),
              counter('Pendientes', summary.pending, AppColors.iconMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: Semantics(
          header: true,
          child: Text(text,
              style:
                  const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
        ),
      );
}

class _AssessmentTile extends StatelessWidget {
  final WellnessAssessment assessment;
  final VoidCallback onTap;
  const _AssessmentTile({required this.assessment, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final alerts = assessment.feedback?.itemAlerts ?? const [];
    final detail = followUpAlerts(assessment.followUp);
    final redFlag =
        detail.isNotEmpty && detail.first.flag == FollowUpFlag.red;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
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
                    child: Text(assessment.athleteName ?? 'Atleta',
                        style: const TextStyle(
                            fontSize: AppType.body, fontWeight: FontWeight.w700)),
                  ),
                  Flexible(child: ReadinessChip(assessment: assessment)),
                ],
              ),
              // Detalle del seguimiento (más grave primero).
              for (final alert in detail) FollowUpAlertLine(alert: alert),
              for (final alert in alerts)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          size: 16, color: AppColors.readinessAmber),
                      const SizedBox(width: AppSpace.s6),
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
      (null, 'Todos (${assessments.length})', Icons.groups_rounded),
      (
        AthleteAttention.redFlag,
        'Banderas rojas (${count(AthleteAttention.redFlag)})',
        Icons.report_rounded
      ),
      (
        AthleteAttention.caution,
        'En precaución (${count(AthleteAttention.caution)})',
        Icons.warning_amber_rounded
      ),
      (
        AthleteAttention.optimal,
        'Óptimos (${count(AthleteAttention.optimal)})',
        Icons.check_circle_rounded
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
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.s8,
        runSpacing: AppSpace.s8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.schedule_rounded, color: AppColors.iconMuted),
              const SizedBox(width: AppSpace.s8),
              Text(athlete.athleteName,
                  style: const TextStyle(
                      fontSize: AppType.body, fontWeight: FontWeight.w600)),
            ],
          ),
          OutlinedButton.icon(
            onPressed: onRegister,
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('Registrar por el atleta'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String message;
  final IconData icon;
  const _Empty({required this.message, this.icon = Icons.info_outline_rounded});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s40, horizontal: AppSpace.s16),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s12),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: AppType.body)),
        ],
      ),
    );
  }
}
