import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/intensity_widgets.dart';
import 'training_session_detail_screen.dart' show openSessionDetail;
import '../../../core/theme/app_dimens.dart';

/// Calibración de la intensidad: lo que el entrenador esperaba de cada sesión
/// frente al RPE que reportó el atleta. De un atleta o de todo un equipo.
class IntensityCalibrationScreen extends StatefulWidget {
  final String? athleteId;
  final String? teamId;
  final String? title;

  const IntensityCalibrationScreen.athlete({super.key, required String this.athleteId, this.title}) : teamId = null;
  const IntensityCalibrationScreen.team({super.key, required String this.teamId, this.title}) : athleteId = null;

  @override
  State<IntensityCalibrationScreen> createState() => _IntensityCalibrationScreenState();
}

class _IntensityCalibrationScreenState extends State<IntensityCalibrationScreen> {
  static const _ranges = [30, 90, 180, 365];
  int _days = 180;
  IntensityCalibration? _data;
  String? _error;
  bool _loading = false;

  bool get _team => widget.teamId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final to = DateTime.now();
    final r = await LiveTrainingService.instance.calibration(
      athleteId: widget.athleteId,
      teamId: widget.teamId,
      from: to.subtract(Duration(days: _days)),
      to: to,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _data = r.data;
      } else {
        _error = r.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: Icon(Symbols.arrow_back_rounded, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('athleteProfile.calibracionIntensidad'.tr, style: AppTextStyles.titleLarge.copyWith(fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
          children: [
            Text(_data?.name ?? widget.title ?? '', style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
            const SizedBox(height: AppSpace.s2),
            Text(
              'intensityCalibration.antesCadaSesionIndicas'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s12),
            Wrap(spacing: AppSpace.s6, children: [
              for (final d in _ranges)
                ChoiceChip(
                  label: Text(d == 365 ? 'editProfile.n1Ano'.tr : 'intensityCalibration.dias'.trParams({'a': '$d'})),
                  selected: _days == d,
                  showCheckmark: false,
                  selectedColor: AppColors.primary10,
                  onSelected: _loading
                      ? null
                      : (_) {
                          setState(() => _days = d);
                          _load();
                        },
                ),
            ]),
            const SizedBox(height: AppSpace.s12),
            if (_loading && _data == null)
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s64),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_error != null && _data == null)
              _empty(Symbols.cloud_off_rounded, 'liveTrainings.noPudimosCargar'.tr, _error!)
            else if (_data != null)
              ..._content(_data!),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(IntensityCalibration d) {
    final (title, text) = calibrationPattern(d.pattern, team: _team);
    final patternColor = switch (d.pattern) {
      'calibrado' => AppColors.success,
      'insuficiente' => AppColors.iconMuted,
      _ => AppColors.warning,
    };

    final summary = Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: patternColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: patternColor.withValues(alpha: 0.4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(
              d.pattern == 'calibrado'
                  ? Symbols.verified_rounded
                  : d.pattern == 'insuficiente'
                      ? Symbols.hourglass_empty_rounded
                      : Symbols.tune_rounded,
              color: patternColor),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: AppType.bodyLg, color: patternColor))),
        ]),
        const SizedBox(height: AppSpace.s6),
        Text(text, style: const TextStyle(fontSize: AppType.bodySm)),
        const SizedBox(height: AppSpace.s12),
        Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s8, children: [
          _kpi('${d.pairs}', 'ics.comparadas'.tr),
          _kpi(_f(d.meanPlanned), 'intensityCalibration.esperabasPromedio'.tr),
          _kpi(_f(d.meanAthlete), 'intensityCalibration.percibioPromedio'.tr),
          _kpi(d.bias == null ? '—' : '${d.bias! > 0 ? '+' : ''}${d.bias!.toStringAsFixed(1)}', 'ics.difMedia'.tr),
          _kpi(d.agreement == null ? '—' : '${d.agreement!.round()} %', 'ics.difieren'.tr),
          if (d.slope != null) _kpi(d.slope!.toStringAsFixed(2), 'ics.pendiente'.tr),
        ]),
        if (d.missingPlanned > 0) ...[
          const SizedBox(height: AppSpace.s8),
          Text(
            (d.missingPlanned == 1 ? 'ics.falta1' : 'ics.faltaN').trParams({'a': '${d.missingPlanned}'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
          ),
        ],
      ]),
    );

    if (d.pairs == 0) {
      return [
        summary,
        const SizedBox(height: AppSpace.s16),
        _empty(Symbols.speed_rounded, 'intensityCalibration.aunNoHaySesiones'.tr,
            'intensityCalibration.planificarIndicaIntensidadEspera'.tr),
      ];
    }

    final expected = d.enough && d.expected.isNotEmpty ? _expectedCard(d) : null;
    final scatter = _card('ics.esperadaVs'.tr, Symbols.scatter_plot_rounded,
        CalibrationScatter(points: d.points, slope: d.slope, intercept: d.intercept));
    final zones = _card('intensityCalibration.porZonaIntensidad'.tr, Symbols.stacked_bar_chart_rounded, ZoneComparison(zones: d.zones));

    return [
      summary,
      const SizedBox(height: AppSpace.s16),
      LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 900) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(children: [scatter, if (expected != null) ...[const SizedBox(height: AppSpace.s16), expected]])),
            const SizedBox(width: AppSpace.s16),
            Expanded(child: zones),
          ]);
        }
        return Column(children: [
          zones,
          const SizedBox(height: AppSpace.s16),
          scatter,
          if (expected != null) ...[const SizedBox(height: AppSpace.s16), expected],
        ]);
      }),
      if (_team && d.athletes.isNotEmpty) ...[
        const SizedBox(height: AppSpace.s16),
        _card('microcycleOverview.porAtleta'.tr, Symbols.groups_rounded, Column(children: [for (final a in d.athletes) _athleteRow(a)])),
      ],
      const SizedBox(height: AppSpace.s16),
      _card('intensityCalibration.sesionPorSesion'.tr, Symbols.event_note_rounded, Column(children: [for (final p in d.points.take(40)) _pointRow(p)])),
    ];
  }

  Widget _expectedCard(IntensityCalibration d) {
    return _card(
      'intensityCalibration.tablaCalibracion'.tr,
      Symbols.tune_rounded,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          _team ? 'intensityCalibration.siEsperasEquipoSuele'.tr : 'intensityCalibration.siEsperasAtletaSuele'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final p in [1, 2, 3, 4, 5, 6, 7, 8, 9])
            if (d.expectedFor(p) != null)
              Container(
                width: 76,
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                decoration: BoxDecoration(color: zoneColor(p).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Column(children: [
                  Text('$p', style: TextStyle(fontWeight: FontWeight.w900, color: zoneColor(p))),
                  Icon(Symbols.arrow_downward_rounded, size: 14, color: AppColors.iconMuted),
                  Text(d.expectedFor(p)!.toStringAsFixed(1),
                      style: TextStyle(fontWeight: FontWeight.w900, color: zoneColor(d.expectedFor(p)!))),
                ]),
              ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text('intensityCalibration.usalaPlanificarSiQuieres'.tr,
            style: TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic)),
      ]),
    );
  }

  Widget _athleteRow(AthleteCalibration a) {
    final (title, _) = calibrationPattern(a.pattern);
    final color = switch (a.pattern) {
      'calibrado' => AppColors.success,
      'insuficiente' => AppColors.iconMuted,
      _ => AppColors.warning,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => IntensityCalibrationScreen.athlete(athleteId: a.athleteId, title: a.name),
      )),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        child: Row(children: [
          UserAvatar(image: a.image, name: a.name, radius: 17, fontSize: AppType.label),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                'ics.resumen'.trParams({
                  'a': '${a.pairs}',
                  'b': a.bias == null ? '—' : '${a.bias! > 0 ? '+' : ''}${a.bias!.toStringAsFixed(1)}',
                  'c': a.agreement == null ? '—' : '${a.agreement!.round()} %',
                }),
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
            child: Text(title, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: color)),
          ),
          Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
        ]),
      ),
    );
  }

  Widget _pointRow(IntensityPoint p) {
    final d = p.date;
    final date = d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    final gap = p.gap;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => openSessionDetail(context, p.sessionId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
        child: Row(children: [
          SizedBox(width: 46, child: Text(date, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))),
          if (_team)
            Expanded(
              flex: 3,
              child: Text(p.athleteName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.label)),
            ),
          Expanded(
            flex: 4,
            child: Row(children: [
              _pill('intensityCalibration.esperabas'.trParams({'a': '${p.planned}'}), zoneColor(p.planned)),
              const SizedBox(width: AppSpace.s6),
              _pill('intensityCalibration.atleta'.trParams({'a': '${p.athlete}'}), zoneColor(p.athlete)),
              if (p.blocksAvg != null) ...[
                const SizedBox(width: AppSpace.s6),
                Flexible(
                  child: Text('intensityCalibration.bloques'.trParams({'a': '${p.blocksAvg!.toStringAsFixed(1)}'}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ),
              ],
            ]),
          ),
          SizedBox(
            width: 34,
            child: Text(gap == 0 ? '=' : (gap > 0 ? '+$gap' : '$gap'),
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: FontWeight.w900, color: gap.abs() <= 1 ? AppColors.success : AppColors.warning)),
          ),
        ]),
      ),
    );
  }

  Widget _pill(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Text(t, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: c)),
      );

  Widget _card(String title, IconData icon, Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s6),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: AppType.body)),
          ]),
          const SizedBox(height: AppSpace.s12),
          child,
        ]),
      );

  Widget _kpi(String v, String l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
        Text(l, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);

  String _f(double? v) => v == null ? '—' : v.toStringAsFixed(1);

  Widget _empty(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s32, horizontal: AppSpace.s16),
        child: Column(children: [
          Icon(icon, size: 44, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
          const SizedBox(height: AppSpace.s4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
        ]),
      );
}
