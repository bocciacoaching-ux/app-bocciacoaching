import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/wellness_exceptions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../../../data/providers/wellness_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../wellness_navigation.dart';
import '../wellness_followup.dart';
import '../widgets/follow_up_widgets.dart';
import '../widgets/readiness_style.dart';
import '../../../core/reports/athlete_home.dart';
import '../../athlete/widgets/wellness_panel.dart';

/// Historial de bienestar de un atleta (`GET /athletes/{id}/wellness`).
/// Sin argumentos muestra el del usuario actual (claim `sub` o perfil).
class WellnessHistoryScreen extends StatefulWidget {
  final WellnessHistoryArgs? args;
  const WellnessHistoryScreen({super.key, this.args});

  @override
  State<WellnessHistoryScreen> createState() => _WellnessHistoryScreenState();
}

class _WellnessHistoryScreenState extends State<WellnessHistoryScreen> {
  WellnessHistory? _history;
  String? _error;
  bool _loading = true;
  late final String? _athleteId;

  bool get _isOwn => widget.args == null;

  @override
  void initState() {
    super.initState();
    _athleteId =
        widget.args?.athleteId ?? WellnessNavigation.currentUserId(context);
    _load();
  }

  Future<void> _load() async {
    final athleteId = _athleteId;
    if (athleteId == null) {
      setState(() {
        _loading = false;
        _error = 'No se pudo identificar al atleta.';
      });
      return;
    }
    setState(() {
      _loading = _history == null;
      _error = null;
    });
    try {
      final history = await context
          .read<WellnessProvider>()
          .service
          .getAthleteHistory(athleteId);
      if (!mounted) return;
      setState(() => _history = history);
    } on WellnessException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.args?.athleteName ?? _history?.athleteName;
    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      drawer: _isOwn
          ? const AppDrawer(activeRoute: AppDrawerRoute.bienestar)
          : null,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(
          _isOwn ? 'Mi bienestar' : 'Bienestar · ${name ?? ''}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _buildBody(),
        ),
      ),
    );
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Registros del historial en el formato del panel (un registro por día).
  static List<HomeWellness> _entries(WellnessHistory h) {
    final byDay = <DateTime, HomeWellness>{};
    for (final r in h.records) {
      final d = r.assessmentDate ?? r.createdAt;
      if (d == null || r.scaleVersion != 2) continue;
      final day = DateTime(d.year, d.month, d.day);
      byDay[day] = HomeWellness(
        day,
        r.averageScore,
        switch (r.readinessLevel) {
          ReadinessLevel.green => 'Green',
          ReadinessLevel.yellow => 'Yellow',
          ReadinessLevel.red => 'Red',
          _ => null,
        },
        sleep: r.sleep,
        fatigue: r.fatigue,
        musclePain: r.musclePain,
        stress: r.stress,
        mood: r.mood,
      );
    }
    return byDay.values.toList()..sort((a, b) => a.date.compareTo(b.date));
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
          child: CircularProgressIndicator(color: AppColors.primary));
    }
    final history = _history;
    if (history == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.s24),
        children: [
          const SizedBox(height: AppSpace.s64),
          Icon(Icons.info_outline_rounded,
              size: 48, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s12),
          Text(_error ?? 'Sin datos.', textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s16),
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
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
      children: [
        // Análisis del bienestar: 14, 30 o 90 días, dimensiones y tendencia.
        WellnessPanel(entries: _entries(history), today: _today()),
        const SizedBox(height: 16),
        if (history.records.isEmpty)
          Padding(
            padding: EdgeInsets.all(AppSpace.s24),
            child: Text('Aún no hay registros.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary)),
          )
        else
          for (final record in history.records) ...[
            _RecordTile(
              record: record,
              onTap: () => WellnessNavigation.openResult(context, record),
            ),
            const SizedBox(height: AppSpace.s8),
          ],
      ],
    );
  }
}

class _RecordTile extends StatelessWidget {
  final WellnessAssessment record;
  final VoidCallback onTap;
  const _RecordTile({required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = record.assessmentDate;
    final date = d == null
        ? '—'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.calendar_today_outlined,
                      size: 18, color: AppColors.iconMuted),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(date,
                        style: const TextStyle(
                            fontSize: AppType.body, fontWeight: FontWeight.w600)),
                  ),
                  Flexible(child: ReadinessChip(assessment: record)),
                  const SizedBox(width: AppSpace.s6),
                  Icon(Icons.chevron_right_rounded,
                      color: AppColors.iconMuted),
                ],
              ),
              for (final alert in followUpAlerts(record.followUp))
                FollowUpAlertLine(alert: alert),
            ],
          ),
        ),
      ),
    );
  }
}
