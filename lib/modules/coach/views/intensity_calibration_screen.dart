import 'package:flutter/material.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/intensity_widgets.dart';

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
        backgroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.neutral3),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('Calibración de la intensidad', style: AppTextStyles.titleLarge.copyWith(fontSize: 18)),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            Text(_data?.name ?? widget.title ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            const Text(
              'Antes de cada sesión indicas qué intensidad esperas (RPE 0-10); al terminar, el atleta reporta la que '
              'sintió. Comparar las dos te ayuda a ajustar la carga a cómo la vive realmente.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
              for (final d in _ranges)
                ChoiceChip(
                  label: Text(d == 365 ? '1 año' : '$d días'),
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
            const SizedBox(height: 14),
            if (_loading && _data == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_error != null && _data == null)
              _empty(Icons.cloud_off_rounded, 'No pudimos cargar', _error!)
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
      'insuficiente' => AppColors.neutral5,
      _ => AppColors.warning,
    };

    final summary = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: patternColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: patternColor.withValues(alpha: 0.4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(
              d.pattern == 'calibrado'
                  ? Icons.verified_rounded
                  : d.pattern == 'insuficiente'
                      ? Icons.hourglass_empty_rounded
                      : Icons.tune_rounded,
              color: patternColor),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: patternColor))),
        ]),
        const SizedBox(height: 6),
        Text(text, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
        Wrap(spacing: 18, runSpacing: 8, children: [
          _kpi('${d.pairs}', 'sesiones comparadas'),
          _kpi(_f(d.meanPlanned), 'esperabas en promedio'),
          _kpi(_f(d.meanAthlete), 'percibió en promedio'),
          _kpi(d.bias == null ? '—' : '${d.bias! > 0 ? '+' : ''}${d.bias!.toStringAsFixed(1)}', 'diferencia media'),
          _kpi(d.agreement == null ? '—' : '${d.agreement!.round()} %', 'difieren ≤ 1 punto'),
          if (d.slope != null) _kpi(d.slope!.toStringAsFixed(2), 'pendiente (1 = ideal)'),
        ]),
        if (d.missingPlanned > 0) ...[
          const SizedBox(height: 10),
          Text(
            '${d.missingPlanned} ${d.missingPlanned == 1 ? 'sesión terminada no tenía' : 'sesiones terminadas no tenían'} '
            'intensidad esperada. Indícala al planificar para que cuenten.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
          ),
        ],
      ]),
    );

    if (d.pairs == 0) {
      return [
        summary,
        const SizedBox(height: 16),
        _empty(Icons.speed_rounded, 'Aún no hay sesiones para comparar',
            'Al planificar, indica la intensidad que esperas de cada sesión. Cuando el atleta la termine y reporte su RPE, aparecerá aquí.'),
      ];
    }

    final expected = d.enough && d.expected.isNotEmpty ? _expectedCard(d) : null;
    final scatter = _card('Esperada vs. percibida', Icons.scatter_plot_rounded,
        CalibrationScatter(points: d.points, slope: d.slope, intercept: d.intercept));
    final zones = _card('Por zona de intensidad', Icons.stacked_bar_chart_rounded, ZoneComparison(zones: d.zones));

    return [
      summary,
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 900) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(children: [scatter, if (expected != null) ...[const SizedBox(height: 16), expected]])),
            const SizedBox(width: 16),
            Expanded(child: zones),
          ]);
        }
        return Column(children: [
          zones,
          const SizedBox(height: 16),
          scatter,
          if (expected != null) ...[const SizedBox(height: 16), expected],
        ]);
      }),
      if (_team && d.athletes.isNotEmpty) ...[
        const SizedBox(height: 16),
        _card('Por atleta', Icons.groups_rounded, Column(children: [for (final a in d.athletes) _athleteRow(a)])),
      ],
      const SizedBox(height: 16),
      _card('Sesión por sesión', Icons.event_note_rounded, Column(children: [for (final p in d.points.take(40)) _pointRow(p)])),
    ];
  }

  Widget _expectedCard(IntensityCalibration d) {
    return _card(
      'Tabla de calibración',
      Icons.tune_rounded,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          _team ? 'Si esperas… el equipo suele reportar:' : 'Si esperas… el atleta suele reportar:',
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final p in [1, 2, 3, 4, 5, 6, 7, 8, 9])
            if (d.expectedFor(p) != null)
              Container(
                width: 76,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: zoneColor(p).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                child: Column(children: [
                  Text('$p', style: TextStyle(fontWeight: FontWeight.w900, color: zoneColor(p))),
                  const Icon(Icons.arrow_downward_rounded, size: 14, color: AppColors.neutral5),
                  Text(d.expectedFor(p)!.toStringAsFixed(1),
                      style: TextStyle(fontWeight: FontWeight.w900, color: zoneColor(d.expectedFor(p)!))),
                ]),
              ),
        ]),
        const SizedBox(height: 8),
        const Text('Úsala al planificar: si quieres que la sienta "alta", quizá debas programar más de lo que crees.',
            style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
      ]),
    );
  }

  Widget _athleteRow(AthleteCalibration a) {
    final (title, _) = calibrationPattern(a.pattern);
    final color = switch (a.pattern) {
      'calibrado' => AppColors.success,
      'insuficiente' => AppColors.neutral5,
      _ => AppColors.warning,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => IntensityCalibrationScreen.athlete(athleteId: a.athleteId, title: a.name),
      )),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          UserAvatar(image: a.image, name: a.name, radius: 17, fontSize: 12),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                '${a.pairs} sesiones · diferencia ${a.bias == null ? '—' : '${a.bias! > 0 ? '+' : ''}${a.bias!.toStringAsFixed(1)}'}'
                ' · acuerdo ${a.agreement == null ? '—' : '${a.agreement!.round()} %'}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.neutral6),
        ]),
      ),
    );
  }

  Widget _pointRow(IntensityPoint p) {
    final d = p.date;
    final date = d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    final gap = p.gap;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.trainingSessionDetail, arguments: p.sessionId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          SizedBox(width: 46, child: Text(date, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          if (_team)
            Expanded(
              flex: 3,
              child: Text(p.athleteName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
            ),
          Expanded(
            flex: 4,
            child: Row(children: [
              _pill('Esperabas ${p.planned}', zoneColor(p.planned)),
              const SizedBox(width: 6),
              _pill('Atleta ${p.athlete}', zoneColor(p.athlete)),
              if (p.blocksAvg != null) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text('bloques ${p.blocksAvg!.toStringAsFixed(1)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c)),
      );

  Widget _card(String title, IconData icon, Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5)),
          ]),
          const SizedBox(height: 12),
          child,
        ]),
      );

  Widget _kpi(String v, String l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        Text(l, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ]);

  String _f(double? v) => v == null ? '—' : v.toStringAsFixed(1);

  Widget _empty(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
        child: Column(children: [
          Icon(icon, size: 44, color: AppColors.neutral5),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ]),
      );
}
