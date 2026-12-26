import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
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
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/feature_tour.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';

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

  // ── Recorrido de la pantalla (solo en «Mi bienestar» del atleta) ─────
  final _scroll = ScrollController();
  final _kRange = GlobalKey();
  final _kSummary = GlobalKey();
  final _kDims = GlobalKey();
  final _kRecords = GlobalKey();
  static const _tourId = 'atleta_bienestar';

  List<TourStep> _tourSteps() => [
        TourStep(
          target: _kRange,
          title: 'tour.miBien.periodo.titulo'.tr,
          body: 'tour.miBien.periodo'.tr,
        ),
        TourStep(
          target: _kSummary,
          title: 'tour.miBien.estado.titulo'.tr,
          body: 'tour.miBien.estado'.tr,
        ),
        TourStep(
          target: _kDims,
          title: 'tour.miBien.dimension.titulo'.tr,
          body: 'tour.miBien.dimension'.tr,
        ),
        TourStep(
          target: _kRecords,
          title: 'tour.miBien.registros.titulo'.tr,
          body: 'tour.miBien.registros'.tr,
        ),
        TourStep(
          title: 'tour.miBien.donde.titulo'.tr,
          body: 'tour.miBien.donde'.tr,
        ),
      ];

  void _startTour() => FeatureTour.start(context, id: _tourId, steps: _tourSteps(), scroll: _scroll);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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
        _error = 'bn.noIdentificado'.tr;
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
          ? AppDrawer(activeRoute: AppDrawerRoute.bienestar)
          : null,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(
          _isOwn ? 'bn.miBienestar'.tr : 'bn.bienestarDe'.trParams({'nombre': name ?? ''}),
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: [
          if (_isOwn && _history != null) FeatureTourButton(onPressed: _startTour),
          if (_isOwn) ...[
            NotificationBell(),
            const ProfileMenuButton(),
            const SizedBox(width: AppSpace.s8),
          ],
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _isOwn
              ? FeatureTourAutoStart(
                  id: _tourId,
                  ready: _history != null,
                  steps: _tourSteps,
                  scroll: _scroll,
                  child: _buildBody(),
                )
              : _buildBody(),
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
        padding: EdgeInsets.all(AppSpace.s24),
        children: [
          SizedBox(height: AppSpace.s64),
          Icon(Symbols.info_rounded,
              size: 48, color: AppColors.iconMuted),
          SizedBox(height: AppSpace.s12),
          Text(_error ?? 'bn.sinDatos'.tr, textAlign: TextAlign.center),
          SizedBox(height: AppSpace.s16),
          Center(
            child: AppButton.primary(onPressed: _load, icon: Icon(Symbols.refresh_rounded), child: Text('ic.reintentar'.tr)),
          ),
        ],
      );
    }

    return ListView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
      children: [
        // Análisis del bienestar: 14, 30 o 90 días, dimensiones y tendencia.
        WellnessPanel(
          entries: _entries(history),
          today: _today(),
          rangeKey: _kRange,
          summaryKey: _kSummary,
          dimensionsKey: _kDims,
        ),
        SizedBox(height: AppSpace.s16),
        if (history.records.isEmpty)
          Padding(
            padding: EdgeInsets.all(AppSpace.s24),
            child: Text('bn.sinRegistros'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary)),
          )
        else
          for (final (i, record) in history.records.indexed) ...[
            _RecordTile(
              key: i == 0 ? _kRecords : null,
              record: record,
              onTap: () => WellnessNavigation.openResult(context, record),
            ),
            SizedBox(height: AppSpace.s8),
          ],
      ],
    );
  }
}

class _RecordTile extends StatelessWidget {
  final WellnessAssessment record;
  final VoidCallback onTap;
  const _RecordTile({super.key, required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = record.assessmentDate;
    final date = d == null
        ? '—'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: 56),
          padding: EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Symbols.calendar_today_rounded,
                      size: 18, color: AppColors.iconMuted),
                  SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(date,
                        style: TextStyle(
                            fontSize: AppType.body, fontWeight: FontWeight.w600)),
                  ),
                  ReadinessChip(assessment: record),
                  SizedBox(width: AppSpace.s6),
                  Icon(Symbols.chevron_right_rounded,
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
