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
import '../wellness_navigation.dart';
import '../widgets/readiness_style.dart';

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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
              const SizedBox(height: 16),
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
      return const [
        Padding(
          padding: EdgeInsets.all(40),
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
                  backgroundColor: AppColors.primary),
            ),
          ),
      ];
    }

    return [
      _Counters(summary: summary),
      const SizedBox(height: 16),
      if (summary.assessments.isNotEmpty) ...[
        const _SectionTitle('Respuestas'),
        for (final a in summary.assessments) ...[
          _AssessmentTile(
            assessment: a,
            onTap: () => WellnessNavigation.openResult(context, a),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
      ],
      if (summary.pendingAthletes.isNotEmpty) ...[
        _SectionTitle('Pendientes (${summary.pendingAthletes.length})'),
        for (final p in summary.pendingAthletes) ...[
          _PendingTile(athlete: p, onRegister: () => _registerFor(p)),
          const SizedBox(height: 8),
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
      spacing: 12,
      runSpacing: 12,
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
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text('$value',
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: color)),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.neutral8),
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
                      fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: summary.progress,
                    minHeight: 8,
                    backgroundColor: AppColors.neutral8,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              counter('Verde', summary.green, ReadinessStyle.green),
              const SizedBox(width: 8),
              counter('Amarillo', summary.yellow, ReadinessStyle.amber),
              const SizedBox(width: 8),
              counter('Rojo', summary.red, ReadinessStyle.red),
              const SizedBox(width: 8),
              counter('Pendientes', summary.pending, AppColors.neutral4),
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
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          header: true,
          child: Text(text,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.neutral8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(assessment.athleteName ?? 'Atleta',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                  Flexible(child: ReadinessChip(assessment: assessment)),
                ],
              ),
              for (final alert in alerts)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          size: 16, color: Color(0xFFEF6C00)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(alert.message,
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.textSecondary)),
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

class _PendingTile extends StatelessWidget {
  final PendingAthlete athlete;
  final VoidCallback onRegister;
  const _PendingTile({required this.athlete, required this.onRegister});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.schedule_rounded, color: AppColors.neutral5),
              const SizedBox(width: 8),
              Text(athlete.athleteName,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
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
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.neutral5),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }
}
