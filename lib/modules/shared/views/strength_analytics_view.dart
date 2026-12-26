import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/reports/strength_analytics.dart';
import '../../../core/services/stats_report_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_modal.dart';
import '../widgets/stats_layout.dart';
import '../../../core/theme/app_dimens.dart';

/// Estadísticas › Fuerza › Análisis: herramienta del entrenador para ver cómo está
/// cada atleta o el equipo en la prueba de control de fuerza. Trabaja con cada
/// lanzamiento (distancia, nota, desviación, orden y fecha) y se recalcula al
/// cambiar el atleta, el período o la mano.
class StrengthAnalyticsView extends StatefulWidget {
  final String teamId;
  const StrengthAnalyticsView({super.key, required this.teamId});

  @override
  State<StrengthAnalyticsView> createState() => _StrengthAnalyticsViewState();
}

class _StrengthAnalyticsViewState extends State<StrengthAnalyticsView> {
  final _service = StatsReportService();
  List<StrengthEval>? _evals;
  bool _loading = true;
  bool _failed = false;
  StrengthFilter _filter = const StrengthFilter();

  static get _palette => [
    AppColors.primary,
    AppColors.chart2,
    AppColors.chart3,
    AppColors.chart4,
    AppColors.chart5,
    AppColors.chart6,
    AppColors.warning,
    AppColors.teamRed,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant StrengthAnalyticsView old) {
    super.didUpdateWidget(old);
    if (old.teamId != widget.teamId) {
      _filter = const StrengthFilter();
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final list = await _service.fetchStrengthThrows(widget.teamId);
    if (!mounted) return;
    setState(() {
      _evals = list;
      _failed = list == null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final evals = _evals;
    final a = evals == null ? null : StrengthAnalytics(evals, _filter);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s24 + bottom),
        children: [
          if (_loading) LinearProgressIndicator(color: AppColors.primary),
          if (_failed)
            StatsMessage(
              icon: Symbols.cloud_off_rounded,
              text: 'sa.errorLanz'.tr,
              action: TextButton(onPressed: _load, child: Text('ent.reintentar'.tr)),
            )
          else if (a != null && a.all.isEmpty)
            StatsMessage(
              icon: Symbols.fitness_center_rounded,
              text: 'sa.sinTerminadas'.tr,
            )
          else if (a != null) ...[
            _filters(a),
            const SizedBox(height: AppSpace.s12),
            if (a.isEmpty)
              StatsMessage(
                icon: Symbols.filter_alt_off_rounded,
                text: 'sa.sinFiltro'.tr,
              )
            else
              ..._content(a),
          ],
        ],
      ),
    );
  }

  // ── Filtros ────────────────────────────────────────────────────────

  Widget _filters(StrengthAnalytics a) {
    final options = a.athleteOptions;
    final selected = options.any((o) => o.id == _filter.athleteId) ? _filter.athleteId : null;
    Widget period(String label, int? months) => ChoiceChip(
          label: Text(label),
          selected: !_filter.isRange && _filter.months == months,
          onSelected: (_) => setState(() => _filter = _filter.withMonths(months)),
        );

    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 200, maxWidth: 280),
          child: DropdownButtonFormField<String?>(
            key: ValueKey('atleta-$selected'),
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Symbols.person_outline_rounded, size: 20),
              isDense: true,
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
            ),
            items: [
              DropdownMenuItem(value: null, child: Text('sa.todosAtletas'.tr)),
              for (final o in options)
                DropdownMenuItem(value: o.id, child: Text(o.name, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _filter = _filter.copyWith(athleteId: v)),
          ),
        ),
        period('sa.meses'.trParams({'n': '3'}), 3),
        period('sa.meses'.trParams({'n': '6'}), 6),
        period('sa.meses'.trParams({'n': '12'}), 12),
        period('sa.todo'.tr, null),
        DateRangeChip(
          from: _filter.from,
          to: _filter.to,
          firstDate: a.all.isEmpty ? null : a.all.first.date,
          onChanged: (r) => setState(() => _filter = _filter.withRange(r.start, r.end)),
        ),
        if (a.hasHands)
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 150, maxWidth: 190),
            child: DropdownButtonFormField<String?>(
              key: ValueKey('mano-${_filter.hand}'),
              initialValue: _filter.hand,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Symbols.back_hand_rounded, size: 18),
                isDense: true,
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
              ),
              items: [
                DropdownMenuItem(value: null, child: Text('ae.ambasManos'.tr)),
                DropdownMenuItem(value: 'derecha', child: Text('ae.derecha'.tr)),
                DropdownMenuItem(value: 'izquierda', child: Text('ae.izquierda'.tr)),
              ],
              onChanged: (v) => setState(() => _filter = _filter.copyWith(hand: v)),
            ),
          ),
      ],
    );
  }

  // ── Contenido ──────────────────────────────────────────────────────

  List<Widget> _content(StrengthAnalytics a) {
    final single = a.singleAthlete;
    final insights = a.insights();
    final cells = <StatsCell>[
      if (insights.isNotEmpty)
        StatsCell.wide(StatsCard(
          title: 'sa.hallazgos'.tr,
          subtitle: 'sa.hallazgosSub'.tr,
          child: _Insights(insights),
        )),
      if (single) ...[
        StatsCell(4, StatsCard(
          title: 'sa.evolucion'.tr,
          subtitle: 'sa.evolucionSub'.tr,
          child: StatsDateLines(
            series: [
              StatsDateSeries('sa.efectividadPuntos'.tr, AppColors.primary,
                  [for (final e in a.evals) (e.date, e.tally.effectiveness ?? 0)]),
              StatsDateSeries('sa.precisionAciertos'.tr, AppColors.success,
                  [for (final e in a.evals) (e.date, e.tally.accuracy ?? 0)]),
            ],
          ),
        )),
        StatsCell(2, StatsCard(
          title: 'sa.porRango'.tr,
          subtitle: 'strengthAnalytics.aciertos'.tr,
          child: StatsDateLines(
            height: 200,
            series: [
              for (final r in StrengthRange.values)
                StatsDateSeries(r.label, _rangeColor(r), [
                  for (final e in a.evals)
                    if (e.rangeTally(r).accuracy != null) (e.date, e.rangeTally(r).accuracy!),
                ]),
            ],
          ),
        )),
      ] else ...[
        StatsCell(4, StatsCard(
          title: 'sa.evolucionAtleta'.tr,
          subtitle: 'sa.efectCadaEval'.tr,
          child: StatsDateLines(
            series: [
              for (final (i, at) in a.athletes.indexed)
                StatsDateSeries(at.name, _palette[i % _palette.length],
                    [for (final e in at.evals) (e.date, e.tally.effectiveness ?? 0)]),
            ],
          ),
        )),
        StatsCell(2, StatsCard(
          title: 'sa.ranking'.tr,
          subtitle: 'sa.rankingSub'.tr,
          child: _Ranking(
            a.athletes,
            onTap: (id) => setState(() => _filter = _filter.copyWith(athleteId: id)),
          ),
        )),
      ],
      StatsCell(4, StatsCard(
        title: 'sa.perfilDistancia'.tr,
        subtitle: 'strengthAnalytics.aciertosCadaDistanciaPrueba'.tr,
        child: StrengthDistanceBars(a.byDistance),
      )),
      StatsCell(2, StatsCard(
        title: 'sa.distribucion'.tr,
        subtitle: 'sa.distribucionSub'.tr,
        child: _ScoreBars(a.scoreCounts),
      )),
      StatsCell(a.hasDeviation ? 3 : 6, StatsCard(
        title: 'sa.aLoLargo'.tr,
        subtitle: 'sa.aLoLargoSub'.tr,
        child: _ThirdBars([for (var i = 0; i < 3; i++) a.thirdTally(i)]),
      )),
      if (a.hasDeviation)
        StatsCell(3, StatsCard(
          title: 'sa.desvLateral'.tr,
          subtitle: 'strengthAnalytics.pruebasImportadasExcelNegativo'.tr,
          child: _DeviationBars(a.deviation),
        )),
      if (!single)
        StatsCell.wide(StatsCard(
          title: 'sa.mapaAtleta'.tr,
          subtitle: 'strengthAnalytics.aciertosCadaAtletaPor'.tr,
          child: _Heatmap(a.athletes),
        ))
      else
        StatsCell.wide(StatsCard(
          title: 'sa.evalsAtleta'.tr,
          subtitle: 'sa.evalsAtletaSub'.tr,
          child: _EvalTable(a.evals.reversed.toList(), onTap: _showThrows),
        )),
    ];

    return [
      StatsKpiGrid([for (final k in a.kpis()) StatsKpi(k.label, k.value, note: k.note, tone: k.tone)]),
      const SizedBox(height: AppSpace.s12),
      StatsGrid(cells),
    ];
  }

  void _showThrows(StrengthEval e) {
    final t = e.tally;
    showAppModal(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s20, AppSpace.s20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${e.athleteName} · ${StrengthAnalytics.fullDate(e.date)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
            const SizedBox(height: AppSpace.s4),
            Text(
              'sav.resumen'.trParams({'a': '${t.hits}', 'b': '${t.count}', 'c': '${t.points}', 'd': '${t.maxPoints}'}) +
                  (e.source == 'excel' ? ' · ${'sav.importadaExcel'.tr}' : ''),
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
            ),
            const SizedBox(height: AppSpace.s12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.6),
              child: SingleChildScrollView(
                child: StatsTable(
                  headers: [
                    'sa.numero'.tr,
                    'sa.distancia'.tr,
                    'sa.nota'.tr,
                    if (e.throws.any((x) => x.deviation != null)) 'dx.desviacion'.tr,
                    if (e.throws.any((x) => x.hand != null)) 'ae.mano'.tr,
                  ],
                  rows: [
                    for (final x in e.throws)
                      [
                        _txt('${x.order}'),
                        _txt(StrengthAnalytics.meters(x.distance)),
                        _txt('${x.score}', color: _scoreColor(x.score), bold: true),
                        if (e.throws.any((y) => y.deviation != null))
                          _txt(x.deviation == null ? '–' : (x.deviation! > 0 ? '+${x.deviation}' : '${x.deviation}')),
                        if (e.throws.any((y) => y.hand != null)) _txt(x.hand ?? '–'),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Colores y textos
// ═══════════════════════════════════════════════════════════════════

Color _rangeColor(StrengthRange r) => switch (r) {
      StrengthRange.corta => AppColors.distanceShort,
      StrengthRange.media => AppColors.distanceMedium,
      StrengthRange.larga => AppColors.distanceLong,
    };

// Misma escala de puntaje que en el resto de la app.
List<Color> get _scoreColors => AppColors.scoreScale;

Color _scoreColor(int s) => _scoreColors[s.clamp(0, 5)];

TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);

Widget _txt(String s, {Color? color, bool bold = false}) => Text(s,
    style: TextStyle(
        fontSize: AppType.label,
        color: color ?? AppColors.textPrimary,
        fontWeight: bold ? FontWeight.w700 : FontWeight.normal));

// ═══════════════════════════════════════════════════════════════════
// Hallazgos (texto con **negritas**)
// ═══════════════════════════════════════════════════════════════════

class _Insights extends StatelessWidget {
  final List<String> items;
  const _Insights(this.items);

  List<TextSpan> _spans(String s) {
    final out = <TextSpan>[];
    final parts = s.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      out.add(TextSpan(
          text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: AppSpace.s2, right: AppSpace.s8),
                    child: Icon(Symbols.lightbulb_outline_rounded, size: 16, color: AppColors.warning),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: _spans(s)),
                      style: TextStyle(fontSize: AppType.bodySm, height: 1.35, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
}

// ═══════════════════════════════════════════════════════════════════
// Líneas en el tiempo (eje X = fecha real)
// ═══════════════════════════════════════════════════════════════════

class StatsDateSeries {
  final String name;
  final Color color;
  final List<(DateTime, double)> points;
  const StatsDateSeries(this.name, this.color, this.points);
}

class StatsDateLines extends StatelessWidget {
  final List<StatsDateSeries> series;
  final double height;
  const StatsDateLines({required this.series, this.height = 220, super.key});

  static double _x(DateTime d) => d.millisecondsSinceEpoch / Duration.millisecondsPerDay;

  @override
  Widget build(BuildContext context) {
    final withData = series.where((s) => s.points.isNotEmpty).toList();
    final xs = [for (final s in withData) for (final p in s.points) _x(p.$1)];
    if (xs.isEmpty) return SizedBox(height: 60, child: Center(child: Text('sa.sinDatos'.tr)));
    var minX = xs.reduce((a, b) => a < b ? a : b);
    var maxX = xs.reduce((a, b) => a > b ? a : b);
    if (maxX - minX < 1) {
      minX -= 15;
      maxX += 15;
    }
    final dates = {for (final s in withData) for (final p in s.points) p.$1}.toList()..sort();
    final span = maxX - minX;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: 100,
              minX: minX - span * 0.03,
              maxX: maxX + span * 0.03,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 25,
                getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: 25,
                    getTitlesWidget: (v, meta) => Text('${v.toInt()}%', style: _axis),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: span <= 0 ? 1 : span / 4,
                    getTitlesWidget: (v, meta) {
                      if (v < minX - 0.5 || v > maxX + 0.5) return const SizedBox.shrink();
                      final d = DateTime.fromMillisecondsSinceEpoch((v * Duration.millisecondsPerDay).round());
                      final label = span > 330
                          ? '${d.month.toString().padLeft(2, '0')}/${d.year % 100}'
                          : StrengthAnalytics.date(d);
                      return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(label, style: _axis));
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
                        '${withData[s.barIndex].name}\n'
                        '${StrengthAnalytics.fullDate(DateTime.fromMillisecondsSinceEpoch((s.x * Duration.millisecondsPerDay).round()))}: '
                        '${StrengthAnalytics.pct(s.y)}',
                        const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final s in withData)
                  LineChartBarData(
                    spots: [for (final p in s.points) FlSpot(_x(p.$1), p.$2.clamp(0, 100).toDouble())],
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: s.color,
                    barWidth: 2.5,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, p, bar, i) => FlDotCirclePainter(
                        radius: 3.5,
                        color: AppColors.surface,
                        strokeWidth: 2,
                        strokeColor: s.color,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: withData.length == 1,
                      color: s.color.withValues(alpha: 0.08),
                    ),
                  ),
              ],
            ),
          ),
        ),
        StatsLegend([for (final s in withData) (s.name, s.color)]),
        if (dates.length == 1)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s6),
            child: Text('sa.unaEval'.trParams({'f': StrengthAnalytics.fullDate(dates.first)}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Barras
// ═══════════════════════════════════════════════════════════════════

class _Bars extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final List<Color> colors;
  final double maxY;
  final String Function(double) yLabel;
  final String Function(int) tooltip;
  final double height;
  final double interval;

  const _Bars({
    required this.values,
    required this.labels,
    required this.colors,
    required this.maxY,
    required this.yLabel,
    required this.tooltip,
    this.height = 200,
    required this.interval,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final slot = c.maxWidth / (values.length + 1);
      final barW = (slot * 0.62).clamp(6.0, 34.0);
      final every = slot < 22 ? 2 : 1; // en pantallas angostas, una etiqueta sí y otra no
      return SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            minY: 0,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 36,
                  interval: interval,
                  getTitlesWidget: (v, meta) => Text(yLabel(v), style: _axis),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= labels.length || i % every != 0) return const SizedBox.shrink();
                    return Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(labels[i], style: _axis));
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, gi, rod, ri) =>
                    BarTooltipItem(tooltip(group.x), const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption)),
              ),
            ),
            barGroups: [
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: values[i].clamp(0, maxY).toDouble(),
                    color: colors[i % colors.length],
                    width: barW,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                  ),
                ]),
            ],
          ),
        ),
      );
    });
  }
}

class StrengthDistanceBars extends StatelessWidget {
  final List<DistancePoint> points;
  const StrengthDistanceBars(this.points, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Bars(
          values: [for (final p in points) p.tally.accuracy ?? 0],
          labels: [for (final p in points) StrengthAnalytics.meters(p.distance, unit: false)],
          colors: [for (final p in points) _rangeColor(StrengthRange.of(p.distance))],
          maxY: 100,
          interval: 25,
          yLabel: (v) => '${v.toInt()}%',
          tooltip: (i) {
            final p = points[i];
            if (p.tally.count == 0) return '${StrengthAnalytics.meters(p.distance)}\nSin lanzamientos';
            return '${StrengthAnalytics.meters(p.distance)}\n'
                '${p.tally.hits} de ${p.tally.count} aciertos (${StrengthAnalytics.pct(p.tally.accuracy, decimals: 0)})\n'
                'sa.notaMedia'.trParams({'v': p.tally.avgScore!.toStringAsFixed(1).replaceAll('.', ',')});
          },
        ),
        StatsLegend([for (final r in StrengthRange.values) ('${r.label} ${r.meters}', _rangeColor(r))]),
      ],
    );
  }
}

class _ScoreBars extends StatelessWidget {
  final List<int> counts;
  const _ScoreBars(this.counts);

  @override
  Widget build(BuildContext context) {
    final total = counts.fold(0, (a, b) => a + b);
    final top = counts.fold(0, (a, b) => a > b ? a : b);
    final maxY = top <= 0 ? 4.0 : (top * 1.15).ceilToDouble();
    return _Bars(
      values: [for (final c in counts) c.toDouble()],
      labels: const ['0', '1', '2', '3', '4', '5'],
      colors: _scoreColors,
      maxY: maxY,
      interval: math.max(1.0, (maxY / 4).ceilToDouble()),
      yLabel: (v) => '${v.toInt()}',
      tooltip: (i) => '${'sa.notaLanz'.trParams({'i': '$i', 'n': '${counts[i]}'})}'
          '${total == 0 ? '' : ' (${StrengthAnalytics.pct(counts[i] * 100 / total, decimals: 0)})'}',
    );
  }
}

class _ThirdBars extends StatelessWidget {
  final List<StrengthTally> thirds;
  const _ThirdBars(this.thirds);

  static List<String> get _names => ['sa.tercio1'.tr, 'sa.tercio2'.tr, 'sa.tercio3'.tr];

  @override
  Widget build(BuildContext context) {
    return _Bars(
      height: 180,
      values: [for (final t in thirds) t.avgScore ?? 0],
      labels: ['sa.inicio'.tr, 'sa.mitad'.tr, 'sa.final'.tr],
      colors: [AppColors.primary],
      maxY: 5,
      interval: 1,
      yLabel: (v) => v.toInt().toString(),
      tooltip: (i) => '${_names[i]}\n'
          '${'sa.notaMedia'.trParams({'v': (thirds[i].avgScore ?? 0).toStringAsFixed(2).replaceAll('.', ',')})}\n'
          '${'sa.deAciertos'.trParams({'p': StrengthAnalytics.pct(thirds[i].accuracy, decimals: 0)})}',
    );
  }
}

class _DeviationBars extends StatelessWidget {
  final Map<int, int> deviation;
  const _DeviationBars(this.deviation);

  @override
  Widget build(BuildContext context) {
    final values = [for (var d = -5; d <= 5; d++) (deviation[d] ?? 0).toDouble()];
    final top = values.fold(0.0, (a, b) => a > b ? a : b);
    final maxY = top <= 0 ? 4.0 : (top * 1.15).ceilToDouble();
    return _Bars(
      height: 180,
      values: values,
      labels: [for (var d = -5; d <= 5; d++) d > 0 ? '+$d' : '$d'],
      colors: [
        for (var d = -5; d <= 5; d++)
          d < 0 ? AppColors.chart3 : (d == 0 ? AppColors.iconMuted : AppColors.warning),
      ],
      maxY: maxY,
      interval: math.max(1.0, (maxY / 4).ceilToDouble()),
      yLabel: (v) => '${v.toInt()}',
      tooltip: (i) {
        final d = i - 5;
        final side = d == 0 ? 'sa.sinDesviacion'.tr : (d < 0 ? 'st.izquierdaN'.trParams({'n': '${-d}'}) : 'st.derechaN'.trParams({'n': '$d'}));
        return '$side\n${'ev.hLanz'.trParams({'n': '${values[i].toInt()}'})}';
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Tablas
// ═══════════════════════════════════════════════════════════════════

class _Ranking extends StatelessWidget {
  final List<AthleteSummary> athletes;
  final ValueChanged<String> onTap;
  const _Ranking(this.athletes, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return StatsTable(
      headers: ['tablero.atleta'.tr, 'sa.ult'.tr, 'sa.tend'.tr],
      onTap: [for (final a in athletes) () => onTap(a.athleteId)],
      rows: [
        for (final a in athletes)
          [
            _txt(a.name),
            _txt(StrengthAnalytics.pct(a.lastEffectiveness)),
            a.trend == null
                ? _txt('–', color: AppColors.textSecondary)
                : _txt(
                    '${a.trend! >= 0 ? '▲' : '▼'} ${a.trend!.abs().toStringAsFixed(1).replaceAll('.', ',')}',
                    color: a.trend! >= 0 ? AppColors.success : AppColors.error,
                    bold: true),
          ],
      ],
    );
  }
}

class _Heatmap extends StatelessWidget {
  final List<AthleteSummary> athletes;
  const _Heatmap(this.athletes);

  static Color _bg(double? v) {
    if (v == null) return AppColors.surfaceVariant;
    // Rojo (0 %) → amarillo (50 %) → verde (100 %), suave para que el texto se lea.
    return HSLColor.fromAHSL(1, (v * 1.2).clamp(0, 120).toDouble(), 0.55, 0.86 - v * 0.0015).toColor();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
            width: c.maxWidth < 420 ? 420.0 : c.maxWidth,
            child: StatsTable(
              headers: ['tablero.atleta'.tr, 'ev.distCorta'.tr, 'ev.distMedia'.tr, 'ev.distLarga'.tr, 'menu.evaluaciones'.tr],
              backgrounds: [
                for (final a in athletes)
                  [null, for (final r in StrengthRange.values) _bg(a.range(r).accuracy), null],
              ],
              rows: [
                for (final a in athletes)
                  [
                    _txt(a.name),
                    for (final r in StrengthRange.values)
                      _txt(StrengthAnalytics.pct(a.range(r).accuracy, decimals: 0), bold: true),
                    _txt('${a.evals.length}', color: AppColors.textSecondary),
                  ],
              ],
            ),
        ),
      );
    });
  }
}

class _EvalTable extends StatelessWidget {
  final List<StrengthEval> evals;
  final ValueChanged<StrengthEval> onTap;
  const _EvalTable(this.evals, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
            width: c.maxWidth < 520 ? 520.0 : c.maxWidth,
            child: StatsTable(
              headers: ['ae.fecha'.tr, 'sa.origen'.tr, 'sa.aciertos'.tr, 'sa.puntos'.tr, 'ev.distCorta'.tr, 'ev.distMedia'.tr, 'ev.distLarga'.tr],
              onTap: [for (final e in evals) () => onTap(e)],
              rows: [
                for (final e in evals)
                  [
                    _txt(StrengthAnalytics.fullDate(e.date)),
                    _txt(e.source == 'excel' ? 'Excel' : 'App', color: AppColors.textSecondary),
                    _txt('${e.tally.hits}/${e.tally.count}'),
                    _txt('${e.tally.points}/${e.tally.maxPoints}'),
                    for (final r in StrengthRange.values)
                      _txt(StrengthAnalytics.pct(e.rangeTally(r).accuracy, decimals: 0)),
                  ],
              ],
            ),
        ),
      );
    });
  }
}
