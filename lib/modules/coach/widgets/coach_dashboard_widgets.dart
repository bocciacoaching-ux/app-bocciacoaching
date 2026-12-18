import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/reports/athlete_home.dart';
import '../../../core/reports/coach_dashboard.dart';
import '../../../core/reports/team_overview.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/team_home.dart';
import '../../shared/widgets/stats_layout.dart';
import '../../wellness/widgets/team_wellness_insights.dart';
import '../../../core/theme/app_dimens.dart';

String _n1(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

// ── Encabezado ─────────────────────────────────────────────────────────

class CoachHero extends StatelessWidget {
  final String greeting;
  final String subtitle;
  final List<String> chips;
  final TeamHomeEvent? next;
  const CoachHero({required this.greeting, required this.subtitle, required this.chips, this.next, super.key});

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  @override
  Widget build(BuildContext context) {
    final e = next;
    final date = e?.startDate?.toLocal();
    final countdown = e == null
        ? null
        : Container(
            constraints: const BoxConstraints(minWidth: 220),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.onColorOverlay,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(e.type.toLowerCase().contains('compet') ? 'PRÓXIMA COMPETENCIA' : 'PRÓXIMO EVENTO',
                  style: const TextStyle(fontSize: AppType.caption, letterSpacing: 0.4, color: AppColors.onColorMuted)),
              const SizedBox(height: AppSpace.s2),
              Text(
                  e.daysLeft == 0
                      ? 'Hoy'
                      : e.daysLeft == 1
                          ? 'Mañana'
                          : '${e.daysLeft} días',
                  style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.bold, color: Colors.white)),
              Text(
                [
                  e.name,
                  if ((e.location ?? '').isNotEmpty) e.location!,
                  if (date != null) '${date.day} ${_months[date.month - 1]}',
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppType.label, color: Colors.white),
              ),
            ]),
          );

    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          colors: [Color(0xFF2F5D78), AppColors.primaryFill],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Wrap(
        spacing: AppSpace.s16,
        runSpacing: AppSpace.s12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(greeting, style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: AppSpace.s4),
              Text(subtitle, style: const TextStyle(fontSize: AppType.bodySm, color: AppColors.onColorMuted)),
              if (chips.isNotEmpty) const SizedBox(height: AppSpace.s8),
              if (chips.isNotEmpty)
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                for (final c in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                    decoration: BoxDecoration(
                      color: AppColors.onColorOverlay,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text(c, style: const TextStyle(fontSize: AppType.label, color: Colors.white)),
                  ),
              ]),
            ]),
          ),
          if (countdown != null) countdown,
        ],
      ),
    );
  }
}

// ── Indicadores ────────────────────────────────────────────────────────

class CoachKpi {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String note;

  /// 1 = bueno (verde), -1 = malo (rojo), 0 = neutro.
  final int tone;
  final List<double> spark;
  const CoachKpi(this.icon, this.color, this.label, this.value, this.note, {this.tone = 0, this.spark = const []});
}

class CoachKpiGrid extends StatelessWidget {
  final List<CoachKpi> kpis;

  /// Columnas según el ancho disponible; si no se indica, 6 / 3 / 2.
  final int Function(double width)? columns;
  const CoachKpiGrid(this.kpis, {this.columns, super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 12.0;
      final cols = columns?.call(c.maxWidth) ?? (c.maxWidth >= 1000 ? 6 : (c.maxWidth >= 600 ? 3 : 2));
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final k in kpis) SizedBox(width: w, child: _KpiTile(k)),
      ]);
    });
  }
}

class _KpiTile extends StatelessWidget {
  final CoachKpi k;
  const _KpiTile(this.k);

  @override
  Widget build(BuildContext context) {
    final noteColor = k.tone > 0 ? AppColors.success : (k.tone < 0 ? AppColors.error : AppColors.textSecondary);
    return Semantics(
      label: '${k.label}: ${k.value}. ${k.note}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: k.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Icon(k.icon, size: 15, color: k.color),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(k.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ),
          ]),
          const SizedBox(height: AppSpace.s6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(k.value,
                style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          ),
          const SizedBox(height: AppSpace.s2),
          Text(k.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: AppType.label, color: noteColor)),
          const SizedBox(height: AppSpace.s6),
          SizedBox(
            height: 26,
            width: double.infinity,
            child: k.spark.length < 2 ? null : CustomPaint(painter: _SparkPainter(k.spark, k.color)),
          ),
        ]),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _SparkPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final mn = values.reduce(math.min);
    final mx = values.reduce(math.max);
    final range = (mx - mn).abs() < 1e-9 ? 1.0 : mx - mn;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 3 - (size.height - 6) * (values[i] - mn) / range;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.values != values || old.color != color;
}

// ── Hoy en el equipo ───────────────────────────────────────────────────

class CoachTodayCard extends StatelessWidget {
  final TeamHome home;
  final CoachDashboard dashboard;
  final VoidCallback onOpenTraining;
  final VoidCallback onOpenWellness;
  final void Function(TeamHomeSession s) onOpenSession;
  const CoachTodayCard({
    required this.home,
    required this.dashboard,
    required this.onOpenTraining,
    required this.onOpenWellness,
    required this.onOpenSession,
    super.key,
  });

  static (String, Color) _status(TeamHomeSession s) => switch (s.statusKey) {
        'terminada' || 'finalizada' => ('Terminada', AppColors.success),
        'en_proceso' => ('En curso', AppColors.warning),
        'cancelada' => ('Cancelada', AppColors.error),
        _ => ('Programada', AppColors.primary),
      };

  @override
  Widget build(BuildContext context) {
    final w = home.wellness;
    final total = math.max(1, w.total);
    Widget seg(int n, Color c) => n == 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(color: c));

    return StatsCard(
      title: 'Hoy en el equipo',
      subtitle: home.todaySessions.isEmpty
          ? 'Bienestar del día · no hay sesiones programadas hoy'
          : 'Bienestar del día y ${home.todaySessionsPlanned} ${home.todaySessionsPlanned == 1 ? 'sesión programada' : 'sesiones programadas'}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (w.available) ...[
          InkWell(
            onTap: onOpenWellness,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  height: 10,
                  child: w.total == 0
                      ? Container(color: AppColors.surfaceVariant)
                      : Row(children: [
                          seg(w.green, TeamWellnessStyle.green),
                          seg(w.yellow, TeamWellnessStyle.yellow),
                          seg(w.red, TeamWellnessStyle.red),
                          seg(total - w.green - w.yellow - w.red, AppColors.surfaceVariant),
                        ]),
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              StatsLegend([
                ('Óptimo ${w.green}', TeamWellnessStyle.green),
                ('Precaución ${w.yellow}', TeamWellnessStyle.yellow),
                ('Riesgo ${w.red}', TeamWellnessStyle.red),
                ('Sin responder ${w.pending}', AppColors.borderStrong),
              ]),
            ]),
          ),
          const SizedBox(height: AppSpace.s8),
        ],
        if (home.todaySessions.isNotEmpty) ...[
          const Divider(height: 16),
          for (final (i, s) in home.todaySessions.indexed) ...[
            if (i > 0) Divider(height: 1, color: AppColors.background),
            _sessionRow(s),
          ],
          const SizedBox(height: AppSpace.s4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onOpenTraining, child: const Text('Ver entrenamiento')),
          ),
        ] else
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onOpenWellness, child: const Text('Ver bienestar del equipo')),
          ),
      ]),
    );
  }

  Widget _sessionRow(TeamHomeSession s) {
    final (label, color) = _status(s);
    final today = dashboard.todayOf(s.athleteId);
    final pill = today == null
        ? ('Sin responder', AppColors.textSecondary)
        : ('${TeamWellnessStyle.levelName(today.level)} ${_n1(today.score)}', TeamWellnessStyle.levelColor(today.level));
    final detail = [s.macrocycleName, if (s.duration > 0) '${s.duration} min'].where((t) => t.isNotEmpty).join(' · ');

    return InkWell(
      onTap: () => onOpenSession(s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.athleteName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm, color: AppColors.textPrimary)),
              const SizedBox(height: AppSpace.s2),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                  if (detail.isNotEmpty) TextSpan(text: ' · $detail'),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
          const SizedBox(width: AppSpace.s8),
          _Pill(pill.$1, pill.$2),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: AppColors.tint(color), borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Text(text,
            style: TextStyle(
              fontSize: AppType.label,
              fontWeight: FontWeight.w600,
              color: AppColors.onTint(color),
            )),
      );
}

// ── Requieren atención ─────────────────────────────────────────────────

class CoachAttentionCard extends StatelessWidget {
  final List<CoachAttention> items;
  final void Function(String athleteId) onAthlete;
  final VoidCallback onSeeAll;
  const CoachAttentionCard({required this.items, required this.onAthlete, required this.onSeeAll, super.key});

  @override
  Widget build(BuildContext context) {
    final shown = items.take(6).toList();
    return StatsCard(
      title: 'Requieren atención',
      subtitle: 'Bienestar, carga, cumplimiento y evaluaciones',
      child: shown.isEmpty
          ? const StatsMessage(icon: Icons.verified_outlined, text: 'Todo en orden: nadie necesita atención especial.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, a) in shown.indexed) ...[
                if (i > 0) Divider(height: 1, color: AppColors.background),
                InkWell(
                  onTap: () => onAthlete(a.athleteId),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s2),
                        child: Icon(
                          a.level >= 2
                              ? Icons.error_rounded
                              : a.level == 1
                                  ? Icons.warning_amber_rounded
                                  : Icons.trending_up_rounded,
                          size: 16,
                          color: a.level >= 2
                              ? TeamWellnessStyle.red
                              : a.level == 1
                                  ? AppColors.warning
                                  : AppColors.success,
                        ),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${a.athleteName} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: a.text),
                          ]),
                          style: TextStyle(fontSize: AppType.bodySm, height: 1.35, color: AppColors.textPrimary),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
              if (items.length > shown.length)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(onPressed: onSeeAll, child: Text('Ver los ${items.length} avisos')),
                ),
            ]),
    );
  }
}

// ── Sesiones por semana ────────────────────────────────────────────────

class CoachSessionsChart extends StatelessWidget {
  final List<OverviewBucket> buckets;
  const CoachSessionsChart({required this.buckets, super.key});

  static TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);
  static Color get _missed => AppColors.error;

  @override
  Widget build(BuildContext context) {
    final b = buckets.length > 8 ? buckets.sublist(buckets.length - 8) : buckets;
    final any = b.any((x) => x.sessionsDone + x.sessionsMissed > 0);
    final maxY = b.fold<int>(0, (m, x) => math.max(m, x.sessionsDone + x.sessionsMissed)).toDouble();
    final top = maxY <= 0 ? 5.0 : (maxY * 1.15).ceilToDouble();
    final interval = math.max(1, (top / 4).ceil()).toDouble();

    return StatsCard(
      title: 'Sesiones por semana',
      subtitle: 'Terminadas y perdidas en las últimas ${b.length} semanas',
      child: !any
          ? const StatsMessage(icon: Icons.bar_chart_rounded, text: 'Aún no hay sesiones en este período.')
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 200,
                child: BarChart(BarChartData(
                  minY: 0,
                  maxY: top,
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
                        reservedSize: 28,
                        interval: interval,
                        getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: _axis),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (v, m) {
                          final i = v.toInt();
                          if (i < 0 || i >= b.length) return const SizedBox.shrink();
                          return Padding(
                              padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(b[i].label, style: _axis));
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItem: (g, gi, r, ri) => BarTooltipItem(
                        '${b[g.x].label}\n${b[g.x].sessionsDone} terminadas · ${b[g.x].sessionsMissed} perdidas',
                        const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (final (i, x) in b.indexed)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: (x.sessionsDone + x.sessionsMissed).toDouble(),
                          width: 18,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                          rodStackItems: [
                            BarChartRodStackItem(0, x.sessionsDone.toDouble(), AppColors.primary),
                            if (x.sessionsMissed > 0)
                              BarChartRodStackItem(x.sessionsDone.toDouble(),
                                  (x.sessionsDone + x.sessionsMissed).toDouble(), _missed),
                          ],
                          color: AppColors.primary,
                        ),
                      ]),
                  ],
                )),
              ),
              const SizedBox(height: AppSpace.s8),
              StatsLegend([('Terminadas', AppColors.primary), ('Perdidas', _missed)]),
            ]),
    );
  }
}

// ── Evolución del rendimiento ──────────────────────────────────────────

class CoachPerformanceChart extends StatelessWidget {
  final List<OverviewMonth> months;
  const CoachPerformanceChart({required this.months, super.key});

  static TextStyle get _axis => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);
  static Color get strength => AppColors.warning;
  static Color get direction => AppColors.primary;
  static Color get saremas => AppColors.chart3;

  @override
  Widget build(BuildContext context) {
    final m = months.length > 6 ? months.sublist(months.length - 6) : months;
    final series = [
      ('Fuerza', strength, [for (final x in m) x.strength]),
      ('Dirección', direction, [for (final x in m) x.direction]),
      ('SAREMAS+', saremas, [for (final x in m) x.saremas]),
    ].where((s) => s.$3.any((v) => v != null)).toList();
    final values = [for (final s in series) ...s.$3.whereType<double>()];

    if (values.isEmpty) {
      return const StatsCard(
        title: 'Evolución del rendimiento',
        subtitle: 'Promedio del equipo por mes',
        child: StatsMessage(icon: Icons.show_chart_rounded, text: 'Aún no hay evaluaciones en los últimos meses.'),
      );
    }
    final lo = math.max(0.0, ((values.reduce(math.min) - 5) / 10).floor() * 10.0);
    final hi = math.min(100.0, ((values.reduce(math.max) + 5) / 10).ceil() * 10.0);

    return StatsCard(
      title: 'Evolución del rendimiento',
      subtitle: 'Promedio del equipo por mes en cada evaluación (%)',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 200,
          child: LineChart(LineChartData(
            minX: 0,
            maxX: math.max(1, m.length - 1).toDouble(),
            minY: lo,
            maxY: hi <= lo ? lo + 10 : hi,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: 10,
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
                  interval: 10,
                  getTitlesWidget: (v, meta) => Text('${v.toInt()}%', style: _axis),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 24,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (v != i.toDouble() || i < 0 || i >= m.length) return const SizedBox.shrink();
                    return Padding(padding: const EdgeInsets.only(top: AppSpace.s6), child: Text(m[i].label, style: _axis));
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
                    LineTooltipItem('${series[s.barIndex].$1}: ${_n1(s.y)} %',
                        TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption, fontWeight: s.barIndex == 0 ? FontWeight.w600 : null)),
                ],
              ),
            ),
            lineBarsData: [
              for (final s in series)
                LineChartBarData(
                  spots: [
                    for (final (i, v) in s.$3.indexed) v == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), v),
                  ],
                  color: s.$2,
                  barWidth: 2.5,
                  isCurved: false,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, p, bar, i) => FlDotCirclePainter(
                        radius: 3.5, color: s.$2, strokeColor: Colors.white, strokeWidth: 2),
                  ),
                ),
            ],
          )),
        ),
        const SizedBox(height: AppSpace.s8),
        StatsLegend([for (final s in series) (s.$1, s.$2)]),
      ]),
    );
  }
}

// ── Estado de los deportistas ──────────────────────────────────────────

class CoachRosterTable extends StatelessWidget {
  final List<CoachRosterRow> rows;
  final void Function(String athleteId) onAthlete;
  final VoidCallback onSeeAll;
  const CoachRosterTable({required this.rows, required this.onAthlete, required this.onSeeAll, super.key});

  static TextStyle get _head => TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);
  static TextStyle get _cell => TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary);

  static Color _lightColor(int? light) => switch (light) {
        1 => TeamWellnessStyle.green,
        0 => TeamWellnessStyle.yellow,
        -1 => TeamWellnessStyle.red,
        _ => AppColors.iconMuted,
      };

  @override
  Widget build(BuildContext context) {
    // Columnas: nombre, bienestar 7 días, hoy, cumplimiento, carga, fuerza, tendencia, dirección, SAREMAS+.
    const widths = [170.0, 130.0, 120.0, 150.0, 120.0, 80.0, 90.0, 90.0, 90.0];
    const headers = [
      'Deportista',
      'Bienestar 7 días',
      'Hoy',
      'Cumplimiento',
      'Carga aguda/crónica',
      'Fuerza',
      'Tendencia',
      'Dirección',
      'SAREMAS+',
    ];

    Widget pct(double? v) => Text(v == null ? '—' : '${v.round()} %', style: _cell);

    Widget row(CoachRosterRow r, double scale) {
      final week = r.week.isEmpty ? List<HomeWellness?>.filled(7, null) : r.week;
      final t = r.strengthTrend;
      final today = r.today;
      final acwrLight = OverviewLights.acwr(r.acwr);
      final cells = <Widget>[
        Text.rich(
          TextSpan(children: [
            TextSpan(text: r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if ((r.category ?? '').isNotEmpty)
              TextSpan(text: '  ${r.category}', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _cell,
        ),
        Row(children: [
          for (final w in week)
            Container(
              width: 13,
              height: 13,
              margin: const EdgeInsets.only(right: AppSpace.s2),
              decoration: BoxDecoration(
                color: w == null ? TeamWellnessStyle.empty : TeamWellnessStyle.levelColor(w.level),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
            ),
        ]),
        Align(
          alignment: Alignment.centerLeft,
          child: today == null
              ? _Pill('Sin responder', AppColors.textSecondary)
              : _Pill(TeamWellnessStyle.levelName(today.level), TeamWellnessStyle.levelColor(today.level)),
        ),
        r.compliance == null
            ? Text('—', style: _cell)
            : Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                    child: LinearProgressIndicator(
                      value: (r.compliance! / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: AppColors.surfaceVariant,
                      color: (OverviewLights.compliance(r.compliance) ?? 1) < 0 ? TeamWellnessStyle.red : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                SizedBox(width: 40, child: Text('${r.compliance!.round()} %', style: _cell)),
              ]),
        Align(
          alignment: Alignment.centerLeft,
          child: r.acwr == null ? Text('—', style: _cell) : _Pill(_n1(r.acwr!), _lightColor(acwrLight)),
        ),
        pct(r.strength),
        Text(
          t == null ? '—' : '${t >= 0 ? '+' : ''}${_n1(t)}',
          style: _cell.copyWith(
              color: t == null ? AppColors.textSecondary : (t >= 0 ? AppColors.success : AppColors.error)),
        ),
        pct(r.direction),
        pct(r.saremas),
      ];
      return InkWell(
        onTap: () => onAthlete(r.athleteId),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.background))),
          child: Row(children: [
            for (final (i, c) in cells.indexed)
              SizedBox(width: widths[i] * scale, child: Padding(padding: const EdgeInsets.only(right: AppSpace.s12), child: c)),
          ]),
        ),
      );
    }

    Widget table(double scale) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.only(bottom: AppSpace.s6),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(children: [
          for (final (i, h) in headers.indexed) SizedBox(width: widths[i] * scale, child: Text(h, style: _head)),
        ]),
      ),
      for (final r in rows) row(r, scale),
    ]);
    final tableWidth = widths.reduce((a, b) => a + b);

    return StatsCard(
      title: 'Estado de los deportistas',
      subtitle: 'Bienestar de 7 días, cumplimiento y carga de las últimas semanas y última evaluación. '
          'Toca un deportista para abrir su perfil.',
      child: rows.isEmpty
          ? const StatsMessage(icon: Icons.groups_outlined, text: 'El equipo aún no tiene deportistas.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: table(math.max(1.0, c.maxWidth / tableWidth)),
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Row(children: [
                Expanded(child: StatsLegend(TeamWellnessStyle.legend)),
                TextButton(onPressed: onSeeAll, child: const Text('Ver atletas')),
              ]),
            ]),
    );
  }
}
