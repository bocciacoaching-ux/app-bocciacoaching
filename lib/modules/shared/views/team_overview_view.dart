import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/reports/team_overview.dart';
import '../../../core/services/stats_report_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_notice.dart';
import '../widgets/stats_layout.dart';
import '../../../core/theme/app_dimens.dart';

/// Estadísticas › Resumen: vista transversal del equipo. Cruza entrenamiento
/// (sesiones, carga, RPE, aciertos), bienestar diario y las tres pruebas en el
/// período elegido, con alertas y un semáforo por atleta.
/// Marcas de las partes del resumen que señala el recorrido de Estadísticas.
class TeamOverviewTourKeys {
  final period = GlobalKey();
  final kpis = GlobalKey();
  final alerts = GlobalKey();
  final semaphore = GlobalKey();
}

class TeamOverviewView extends StatefulWidget {
  final String teamId;

  /// Desplazamiento de la lista (lo usa el recorrido para llegar a cada parte).
  final ScrollController? controller;
  final TeamOverviewTourKeys? tourKeys;

  /// Abre el detalle del atleta (pestaña Atleta).
  final void Function(String athleteId, String name) onAthleteTap;

  const TeamOverviewView({super.key, required this.teamId, required this.onAthleteTap, this.controller, this.tourKeys});

  @override
  State<TeamOverviewView> createState() => _TeamOverviewViewState();
}

class _TeamOverviewViewState extends State<TeamOverviewView> {
  final _service = StatsReportService();
  int _days = 90;

  /// Rango personalizado; si está, manda sobre [_days].
  DateTimeRange? _range;
  TeamOverview? _data;
  bool _loading = true;
  bool _failed = false;

  static Color get _strengthColor => AppColors.primary;
  static Color get _directionColor => AppColors.chart2;
  static Color get _saremasColor => AppColors.chart3;
  static Color get _green => AppColors.success;
  static const _yellow = Color(0xFFE8B13D);
  static Color get _red => AppColors.teamRed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TeamOverviewView old) {
    super.didUpdateWidget(old);
    if (old.teamId != widget.teamId) _load();
  }

  Future<void> _load() async {
    final days = _days, range = _range, team = widget.teamId;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final data = await _service.fetchTeamOverview(team, days, from: range?.start, to: range?.end);
    if (!mounted || days != _days || range != _range || team != widget.teamId) return;
    setState(() {
      _data = data ?? _data;
      _failed = data == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final d = _data;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        controller: widget.controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s24 + bottom),
        children: [
          KeyedSubtree(key: widget.tourKeys?.period, child: _periods()),
          const SizedBox(height: AppSpace.s12),
          if (_loading) LinearProgressIndicator(color: AppColors.primary),
          if (_failed && d == null)
            StatsMessage(
              icon: Symbols.cloud_off_rounded,
              text: 'teamHome.noPudoCargarResumen'.tr,
              action: TextButton(onPressed: _load, child: Text('ic.reintentar'.tr)),
            )
          else if (d != null && d.kpis.athletes == 0)
            StatsMessage(
              icon: Symbols.groups_rounded,
              text: 'teamOverview.equipoAunNoTiene'.tr,
            )
          else if (d != null) ...[
            KeyedSubtree(key: widget.tourKeys?.kpis, child: StatsKpiGrid(_kpis(d.kpis))),
            const SizedBox(height: AppSpace.s12),
            StatsGrid(_cells(d)),
          ],
        ],
      ),
    );
  }

  Widget _periods() {
    Widget chip(String label, int days) => ChoiceChip(
          label: Text(label),
          selected: _range == null && _days == days,
          onSelected: (_) {
            if (_range == null && _days == days) return;
            setState(() {
              _days = days;
              _range = null;
            });
            _load();
          },
        );
    return Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
      chip('teamOverview.n30Dias'.tr, 30),
      chip('to.nMeses'.trParams({'a': '3'}), 90),
      chip('to.nMeses'.trParams({'a': '6'}), 180),
      chip('to.nMeses'.trParams({'a': '12'}), 365),
      DateRangeChip(
        from: _range?.start,
        to: _range?.end,
        onChanged: (r) {
          if (r.duration.inDays > 730) {
            AppNotice.warning(context, 'teamOverview.rangoPuedeSerHasta'.tr);
            return;
          }
          setState(() => _range = r);
          _load();
        },
      ),
    ]);
  }

  // ── Indicadores ────────────────────────────────────────────────────

  static String _n(double v, [int dec = 1]) => v.toStringAsFixed(dec).replaceAll('.', ',');
  static String _pct(double? v, [int dec = 1]) => v == null ? '–' : '${_n(v, dec)} %';
  static String _thousands(double v) {
    final s = v.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }

  static (String?, int) _delta(double? now, double? before, {String unit = 'pts'}) {
    if (now == null || before == null) return (null, 0);
    final d = now - before;
    final tone = d > 0.05 ? 1 : (d < -0.05 ? -1 : 0);
    return ('ih.vsAnterior'.trParams({'cambio': '${d >= 0 ? '▲' : '▼'} ${_n(d.abs())} $unit'}), tone);
  }

  List<StatsKpi> _kpis(OverviewKpis k) {
    final c = _delta(k.compliance, k.compliancePrevious);
    final s = _delta(k.strength, k.strengthPrevious);
    final d = _delta(k.direction, k.directionPrevious);
    final r = _delta(k.saremas, k.saremasPrevious);
    return [
      StatsKpi('to.atletasActivos'.tr, 'teamOverview.de'.trParams({'a': '${k.activeAthletes}', 'b': '${k.athletes}'}), note: 'teamOverview.conActividad30Dias'.tr),
      StatsKpi('ic.colCumplimiento'.tr, _pct(k.compliance, 0),
          note: c.$1 ?? 'teamOverview.sesiones'.trParams({'a': '${k.sessionsDone}', 'b': '${k.sessionsDone + k.sessionsMissed}'}), tone: c.$2),
      StatsKpi('to.horas'.tr, '${_n(k.hours, k.hours >= 10 ? 0 : 1)} h',
          note: 'teamOverview.sesionesRealizadas'.trParams({'a': '${k.sessionsDone}'})),
      StatsKpi('trainingIndicators.cargaSemanal'.tr, k.weeklyLoad == null ? '–' : '${_thousands(k.weeklyLoad!)} UA',
          note: 'teamOverview.porAtletaRpeMin'.tr),
      StatsKpi('tablero.bienestar'.tr, k.wellness == null ? '–' : '${_n(k.wellness!)} / 5',
          note: k.wellnessResponse == null ? null : 'teamOverview.responde'.trParams({'a': '${_n(k.wellnessResponse!, 0)}'}),
          tone: (k.wellnessResponse ?? 100) < 60 ? -1 : 0),
      StatsKpi('react.strength'.tr, _pct(k.strength), note: s.$1 ?? 'ae.efectividadProm'.tr, tone: s.$2),
      StatsKpi('tablero.direccion'.tr, _pct(k.direction), note: d.$1 ?? 'ae.efectividadProm'.tr, tone: d.$2),
      StatsKpi('SAREMAS+', _pct(k.saremas), note: r.$1 ?? 'teamOverview.notaPromedioSobre5'.tr, tone: r.$2),
    ];
  }

  // ── Secciones ──────────────────────────────────────────────────────

  List<StatsCell> _cells(TeamOverview d) {
    final unit = (d.bucketUnit == 'semana' ? 'to.semana' : 'to.mes').tr;
    return [
      StatsCell(3, StatsCard(
        key: widget.tourKeys?.alerts,
        title: 'teamOverview.alertasEquipo'.tr,
        subtitle: 'teamOverview.loConvieneRevisar'.tr,
        child: d.alerts.isEmpty
            ? Text('teamOverview.sinAlertasEstePeriodo'.tr, style: TextStyle(color: AppColors.textSecondary))
            : Column(children: [for (final a in d.alerts) _alert(a)]),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.rendimientoPorPrueba'.tr,
        subtitle: 'ic.evolucionSub'.tr,
        child: d.hasTests
            ? _CatLines(
                labels: [for (final m in d.months) m.label],
                maxY: 100,
                suffix: '%',
                series: [
                  _Series('react.strength'.tr, _strengthColor, [for (final m in d.months) m.strength]),
                  _Series('tablero.direccion'.tr, _directionColor, [for (final m in d.months) m.direction]),
                  _Series('SAREMAS+', _saremasColor, [for (final m in d.months) m.saremas]),
                ],
              )
            : _empty('teamOverview.aunNoHayEvaluaciones'.tr),
      )),
      StatsCell.wide(StatsCard(
        key: widget.tourKeys?.semaphore,
        title: 'teamOverview.semaforoEquipo'.tr,
        subtitle: 'teamOverview.cadaAtletaTodosIndicadores'.tr,
        child: _semaphore(d.athletes),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.sesionesPor'.trParams({'a': '$unit'}),
        subtitle: 'teamOverview.realizadasNoRealizadas'.tr,
        child: d.hasTraining
            ? _Stacked(
                labels: [for (final b in d.buckets) b.labelFor(d.bucketUnit)],
                stacks: [
                  _Stack('comp.realizadas'.tr, _green, [for (final b in d.buckets) b.sessionsDone.toDouble()]),
                  _Stack('teamOverview.noRealizadas'.tr, const Color(0xFFF2B8B8), [for (final b in d.buckets) b.sessionsMissed.toDouble()]),
                ],
              )
            : _empty('teamOverview.sinSesionesEntrenamientoPeriodo'.tr),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.cargaSemanalPorAtleta'.tr,
        subtitle: 'teamOverview.rpePercibidoMinutosUa'.tr,
        child: d.hasLoad
            ? _CatLines(
                labels: [for (final b in d.buckets) b.labelFor(d.bucketUnit)],
                maxY: _niceMax([for (final b in d.buckets) b.loadPerAthlete ?? 0]),
                suffix: '',
                area: true,
                series: [_Series('to.carga'.tr, _saremasColor, [for (final b in d.buckets) b.loadPerAthlete])],
              )
            : _empty('teamOverview.aunNoHaySesiones'.tr),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.bienestarPor'.trParams({'a': '$unit'}),
        subtitle: 'teamOverview.respuestasCuestionarioDiario'.tr,
        child: d.hasWellness
            ? _Stacked(
                labels: [for (final b in d.buckets) b.labelFor(d.bucketUnit)],
                extra: [
                  for (final b in d.buckets)
                    b.wellnessResponse == null ? null : 'to.respuesta'.trParams({'a': _n(b.wellnessResponse!, 0)}),
                ],
                stacks: [
                  _Stack('ih.optimo'.tr, _green, [for (final b in d.buckets) b.wellnessGreen.toDouble()]),
                  _Stack('ih.precaucion'.tr, _yellow, [for (final b in d.buckets) b.wellnessYellow.toDouble()]),
                  _Stack('ih.riesgo'.tr, _red, [for (final b in d.buckets) b.wellnessRed.toDouble()]),
                ],
              )
            : _empty('teamOverview.nadieRespondioCuestionarioBienes'.tr),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.intensidad'.tr,
        subtitle: 'teamOverview.rpePlanificadoFrentePercibido'.tr,
        child: d.hasRpe
            ? _CatLines(
                labels: [for (final b in d.buckets) b.labelFor(d.bucketUnit)],
                maxY: 10,
                suffix: '',
                series: [
                  _Series('twb.planificado'.tr, AppColors.iconMuted, [for (final b in d.buckets) b.rpePlanned], dashed: true),
                  _Series('to.percibido'.tr, AppColors.warning, [for (final b in d.buckets) b.rpeReported]),
                ],
              )
            : _empty('teamOverview.sinRpeRegistradoPeriodo'.tr),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.efectividadEntrenamiento'.tr,
        subtitle: 'teamOverview.aciertosEjerciciosSesiones'.tr,
        child: d.hasTrainingHits
            ? _CatLines(
                labels: [for (final b in d.buckets) b.labelFor(d.bucketUnit)],
                maxY: 100,
                suffix: '%',
                area: true,
                series: [_Series('sa.aciertos'.tr, _green, [for (final b in d.buckets) b.trainingHits])],
              )
            : _empty('teamOverview.aunNoHayAciertos'.tr),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.evaluacionesRealizadas'.tr,
        subtitle: 'teamOverview.porMesTipoPrueba'.tr,
        child: d.months.any((m) => m.strengthCount + m.directionCount + m.saremasCount > 0)
            ? _Stacked(
                labels: [for (final m in d.months) m.label],
                stacks: [
                  _Stack('react.strength'.tr, _strengthColor, [for (final m in d.months) m.strengthCount.toDouble()]),
                  _Stack('tablero.direccion'.tr, _directionColor, [for (final m in d.months) m.directionCount.toDouble()]),
                  _Stack('SAREMAS+', _saremasColor, [for (final m in d.months) m.saremasCount.toDouble()]),
                ],
              )
            : _empty('teamOverview.sinEvaluacionesEstosMeses'.tr),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.masMejorados'.tr,
        subtitle: 'teamOverview.cambioCadaPruebaDurante'.tr,
        child: d.improved.isEmpty ? _empty('teamOverview.necesitanMenosDosEvaluaciones'.tr) : _improved(d.improved),
      )),
      StatsCell(3, StatsCard(
        title: 'teamOverview.pruebasRecientes'.tr,
        subtitle: 'teamOverview.ultimasEvaluacionesTerminadas'.tr,
        child: d.recent.isEmpty ? _empty('teamOverview.aunNoHayEvaluaciones'.tr) : _recent(d.recent),
      )),
    ];
  }

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s24),
        child: Center(
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ),
      );

  static double _niceMax(List<double> v) {
    final top = v.fold(0.0, math.max);
    if (top <= 0) return 100;
    final step = math.pow(10, (math.log(top) / math.ln10).floor()).toDouble();
    return ((top * 1.15) / step).ceil() * step;
  }

  Widget _alert(OverviewAlert a) {
    final color = a.level == 'red' ? _red : (a.level == 'green' ? _green : _yellow);
    return InkWell(
      onTap: a.athleteId.isEmpty ? null : () => widget.onAthleteTap(a.athleteId, a.athleteName),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: AppSpace.s4, right: AppSpace.s8),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: a.athleteName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' ${a.text}'),
                ]),
                style: TextStyle(fontSize: AppType.bodySm, height: 1.35, color: AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Semáforo ───────────────────────────────────────────────────────

  static Widget _pill(String text, int? light) {
    final (bg, fg) = switch (light) {
      1 => (AppColors.successContainer, AppColors.success),
      0 => (AppColors.warningContainer, AppColors.warning),
      -1 => (AppColors.errorContainer, AppColors.error),
      _ => (AppColors.surfaceVariant, AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Text(text, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: fg)),
    );
  }

  static String _day(DateTime d, DateTime today) {
    final dd = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    return d.year == today.year ? dd : '$dd/${d.year % 100}';
  }

  Widget _semaphore(List<OverviewAthlete> athletes) {
    final today = DateTime.now();
    final text = TextStyle(fontSize: AppType.label, color: AppColors.textPrimary);
    return LayoutBuilder(builder: (context, c) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: math.max(c.maxWidth, 1000),
          child: StatsTable(
            headers: [
              'bc.atleta'.tr,
              'ic.colCumplimiento'.tr,
              'tablero.kpiSesiones'.tr,
              'teamOverview.cargaAgudaCronica'.tr,
              'ic.colBienestar7'.tr,
              'react.strength'.tr,
              'tablero.direccion'.tr,
              'SAREMAS+',
              'rp.colUltimaEval'.tr,
            ],
            onTap: [for (final a in athletes) () => widget.onAthleteTap(a.athleteId, a.name)],
            rows: [
              for (final a in athletes)
                [
                  Text(a.name, style: text),
                  _pill(_pct(a.compliance, 0), OverviewLights.compliance(a.compliance)),
                  Text(a.sessionsDue == 0 ? '–' : 'teamOverview.de'.trParams({'a': '${a.sessionsDone}', 'b': '${a.sessionsDue}'}), style: text),
                  _pill(a.acwr == null ? '–' : _n(a.acwr!), OverviewLights.acwr(a.acwr)),
                  _pill(
                      a.wellness7 == null
                          ? '–'
                          : '${_n(a.wellness7!)}${a.wellnessRed7 > 0 ? ' · ${a.wellnessRed7} en riesgo' : ''}',
                      a.wellnessRed7 >= 2 ? -1 : OverviewLights.wellness(a.wellness7)),
                  _pill(_pct(a.strength, 0), OverviewLights.test(a.strength)),
                  _pill(_pct(a.direction, 0), OverviewLights.test(a.direction)),
                  _pill(_pct(a.saremas, 0), OverviewLights.test(a.saremas)),
                  _pill(a.lastEvaluation == null ? 'teamOverview.nunca'.tr : _day(a.lastEvaluation!, today),
                      OverviewLights.lastEvaluation(a.lastEvaluation, today) == 1 ? null : OverviewLights.lastEvaluation(a.lastEvaluation, today)),
                ],
            ],
          ),
        ),
      );
    });
  }

  Widget _improved(List<OverviewImproved> list) {
    Widget delta(double? v) {
      if (v == null) return Text('–', style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label));
      final up = v >= 0;
      return Text('${up ? '▲' : '▼'} ${_n(v.abs())}',
          style: TextStyle(
              fontSize: AppType.label, fontWeight: FontWeight.w700, color: up ? AppColors.success : AppColors.error));
    }

    return StatsTable(
      headers: ['bc.atleta'.tr, 'react.strength'.tr, 'tablero.direccion'.tr, 'SAREMAS+'],
      onTap: [for (final x in list) () => widget.onAthleteTap(x.athleteId, x.name)],
      rows: [
        for (final x in list.take(8))
          [
            Text(x.name, style: const TextStyle(fontSize: AppType.label)),
            delta(x.strength),
            delta(x.direction),
            delta(x.saremas),
          ],
      ],
    );
  }

  Widget _recent(List<OverviewRecent> list) {
    final today = DateTime.now();
    const s = TextStyle(fontSize: AppType.label);
    return StatsTable(
      headers: ['ae.fecha'.tr, 'bc.atleta'.tr, 'to.prueba'.tr, 'achievements.resultado'.tr],
      onTap: [for (final r in list) () => widget.onAthleteTap(r.athleteId, r.athleteName)],
      rows: [
        for (final r in list)
          [
            Text(r.date == null ? '–' : _day(r.date!, today), style: s),
            Text(r.athleteName, style: s, overflow: TextOverflow.ellipsis),
            Text(r.test, style: s),
            Text(_pct(r.value), style: s.copyWith(fontWeight: FontWeight.w700)),
          ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Gráficos
// ═══════════════════════════════════════════════════════════════════

TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);

class _Series {
  final String name;
  final Color color;
  final List<double?> values;
  final bool dashed;
  const _Series(this.name, this.color, this.values, {this.dashed = false});
}

/// Líneas sobre categorías (semanas o meses); los huecos (null) no se unen.
class _CatLines extends StatelessWidget {
  final List<String> labels;
  final List<_Series> series;
  final double maxY;
  final String suffix;
  final bool area;
  const _CatLines({required this.labels, required this.series, required this.maxY, required this.suffix, this.area = false});

  @override
  Widget build(BuildContext context) {
    final shown = series.where((s) => s.values.any((v) => v != null)).toList();
    return LayoutBuilder(builder: (context, c) {
      final every = math.max(1, (labels.length * 46 / math.max(1, c.maxWidth - 40)).ceil());
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 210,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY,
                minX: 0,
                maxX: math.max(1, labels.length - 1).toDouble(),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: maxY / 4,
                      getTitlesWidget: (v, meta) => Text(
                          '${v >= 1000 ? '${(v / 1000).toStringAsFixed(1).replaceAll('.', ',')}k' : v.toStringAsFixed(0)}$suffix',
                          style: _axis),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 24,
                      getTitlesWidget: (v, meta) {
                        final i = v.round();
                        if (v != i.toDouble() || i < 0 || i >= labels.length || i % every != 0) {
                          return const SizedBox.shrink();
                        }
                        return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(labels[i], style: _axis));
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        LineTooltipItem(
                          '${s.barIndex == 0 ? '${labels[s.x.round().clamp(0, labels.length - 1)]}\n' : ''}'
                          '${shown[s.barIndex].name}: ${s.y.toStringAsFixed(s.y >= 100 ? 0 : 1).replaceAll('.', ',')}$suffix',
                          const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  for (final s in shown)
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < s.values.length; i++)
                          s.values[i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), s.values[i]!.clamp(0, maxY).toDouble()),
                      ],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: s.color,
                      barWidth: 2.5,
                      dashArray: s.dashed ? [5, 4] : null,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, p, bar, i) => FlDotCirclePainter(
                          radius: 3.2,
                          color: AppColors.surface,
                          strokeWidth: 2,
                          strokeColor: s.color,
                        ),
                      ),
                      belowBarData: BarAreaData(show: area, color: s.color.withValues(alpha: 0.10)),
                    ),
                ],
              ),
            ),
          ),
          if (shown.length > 1) StatsLegend([for (final s in shown) (s.name, s.color)]),
        ],
      );
    });
  }
}

class _Stack {
  final String name;
  final Color color;
  final List<double> values;
  const _Stack(this.name, this.color, this.values);
}

/// Barras apiladas por categoría (semana o mes).
class _Stacked extends StatelessWidget {
  final List<String> labels;
  final List<_Stack> stacks;

  /// Texto extra por barra para el tooltip (p. ej. el % de respuesta).
  final List<String?>? extra;
  const _Stacked({required this.labels, required this.stacks, this.extra});

  @override
  Widget build(BuildContext context) {
    final totals = [for (var i = 0; i < labels.length; i++) stacks.fold(0.0, (s, k) => s + k.values[i])];
    final top = totals.fold(0.0, math.max);
    final maxY = top <= 0 ? 4.0 : math.max(4.0, (top * 1.15).ceilToDouble());
    return LayoutBuilder(builder: (context, c) {
      final slot = (c.maxWidth - 40) / math.max(1, labels.length);
      final barW = (slot * 0.6).clamp(5.0, 30.0);
      final every = math.max(1, (46 / math.max(1, slot)).ceil());
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 210,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                minY: 0,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: math.max(1.0, (maxY / 4).ceilToDouble()),
                  getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: math.max(1.0, (maxY / 4).ceilToDouble()),
                      getTitlesWidget: (v, meta) => Text(v.toInt().toString(), style: _axis),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= labels.length || i % every != 0) return const SizedBox.shrink();
                        return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(labels[i], style: _axis));
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItem: (group, gi, rod, ri) {
                      final i = group.x;
                      final lines = [
                        labels[i],
                        for (final k in stacks)
                          if (k.values[i] > 0) '${k.name}: ${k.values[i].toInt()}',
                        if (extra != null && extra![i] != null) extra![i]!,
                      ];
                      return BarTooltipItem(lines.join('\n'), const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption));
                    },
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < labels.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: totals[i],
                        width: barW,
                        color: Colors.transparent,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                        rodStackItems: () {
                          final items = <BarChartRodStackItem>[];
                          var y = 0.0;
                          for (final k in stacks) {
                            final v = k.values[i];
                            if (v <= 0) continue;
                            items.add(BarChartRodStackItem(y, y + v, k.color));
                            y += v;
                          }
                          return items;
                        }(),
                      ),
                    ]),
                ],
              ),
            ),
          ),
          StatsLegend([for (final k in stacks) (k.name, k.color)]),
        ],
      );
    });
  }
}
