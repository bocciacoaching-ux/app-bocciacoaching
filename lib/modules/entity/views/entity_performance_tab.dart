import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../shared/views/athlete_evaluation_history_screen.dart';
import '../../coach/widgets/coach_dashboard_widgets.dart';
import '../../shared/widgets/stats_layout.dart';
import 'entity_widgets.dart';

String _kindLabel(String? k) => switch (k) {
      'strength' => 'tablero.fuerza'.tr,
      'direction' => 'tablero.direccion'.tr,
      'saremas' => 'SAREMAS',
      _ => 'tablero.evaluacion'.tr,
    };

/// Rendimiento de los atletas de la entidad: indicadores del periodo y una fila por
/// atleta con su efectividad, tendencia, última evaluación y sesiones. Al tocar un
/// atleta se abren sus evaluaciones (solo lectura).
class EntityPerformanceTab extends StatefulWidget {
  final OrgSummary org;
  const EntityPerformanceTab({super.key, required this.org});

  @override
  State<EntityPerformanceTab> createState() => _EntityPerformanceTabState();
}

class _EntityPerformanceTabState extends State<EntityPerformanceTab> {
  OrgPerformance? _data;
  List<OrgTeam> _teams = const [];
  String? _error;
  bool _loading = false;
  int _days = 30;
  String? _teamId;
  String? _category;

  @override
  void initState() {
    super.initState();
    OrganizationService.instance.teams(widget.org.id).then((r) {
      if (mounted && r.data != null) setState(() => _teams = r.data!);
    });
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await OrganizationService.instance.performance(widget.org.id, teamId: _teamId, category: _category, days: _days);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _data = r.data ?? _data;
      _error = r.error;
    });
  }

  void _open(OrgPerformanceRow a) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AthleteEvaluationHistoryScreen(athleteId: a.userId, athleteName: a.name),
      ));

  Widget _filters() => Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _drop<int>(
          value: _days,
          items: {for (final d in const [7, 30, 90]) d: 'rp.ultimosDias'.trParams({'n': '$d'}), 365: 'rp.ultimoAnio'.tr},
          onChanged: (v) => _days = v ?? 30,
        ),
        _drop<String?>(
          value: _teamId,
          items: {null: 'rp.todosEquipos'.tr, for (final t in _teams) t.id: t.name},
          onChanged: (v) => _teamId = v,
        ),
        _drop<String?>(
          value: _category,
          items: {null: 'rp.todasCategorias'.tr, 'BC1': 'BC1', 'BC2': 'BC2', 'BC3': 'BC3', 'BC4': 'BC4'},
          onChanged: (v) => _category = v,
        ),
        if (_loading) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
      ]);

  Widget _drop<T>({required T value, required Map<T, String> items, required ValueChanged<T?> onChanged}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: items.containsKey(value) ? value : items.keys.first,
            items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value))],
            onChanged: (v) {
              setState(() => onChanged(v));
              _load();
            },
            style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    final k = d.kpis;
    final avg = k.averageEffectiveness;
    final prev = k.averageEffectivenessPrevious;
    final evalDiff = k.evaluations - k.evaluationsPrevious;
    return RefreshIndicator(
      onRefresh: _load,
      child: EntityPage(maxWidth: 1440, children: [
        _filters(),
        const SizedBox(height: AppSpace.s12),
        CoachKpiGrid([
          CoachKpi(
            Symbols.insights_rounded,
            AppColors.chart3,
            'ent.efectividadProm'.tr,
            avg == null ? '—' : '${avg.toStringAsFixed(0)} %',
            avg == null || prev == null
                ? 'rp.evalPeriodo'.tr
                : '${avg >= prev ? '▲' : '▼'} ${(avg - prev).abs().toStringAsFixed(0)} ${'ent.ptsVs'.tr}',
            tone: avg == null || prev == null || (avg - prev).abs() < 1 ? 0 : (avg > prev ? 1 : -1),
          ),
          CoachKpi(
            Symbols.assignment_turned_in_rounded,
            AppColors.primary,
            'menu.evaluaciones'.tr,
            '${k.evaluations}',
            '${evalDiff >= 0 ? '▲' : '▼'} ${evalDiff.abs()} ${'ent.vsAnterior'.tr}',
            tone: evalDiff == 0 ? 0 : (evalDiff > 0 ? 1 : -1),
          ),
          CoachKpi(
            Symbols.task_alt_rounded,
            AppColors.success,
            'rp.sesionesHP'.tr,
            '${k.sessionsDone}/${k.sessionsPlanned}',
            k.sessionsPlanned == 0 ? 'ent.sinSesionesProg'.tr : 'rp.cumplimiento'.trParams({'p': '${(k.sessionsDone * 100 / k.sessionsPlanned).round()}'}),
          ),
          CoachKpi(
            Symbols.pause_circle_rounded,
            AppColors.error,
            'ent.sinActividad'.tr,
            '${k.inactiveAthletes}',
            k.inactiveAthletes == 0 ? 'ent.todosEntrenan'.tr : 'ent.atletasSinActividad'.tr,
            tone: k.inactiveAthletes > 0 ? -1 : 1,
          ),
        ], columns: (w) => w >= 900 ? 4 : 2),
        const SizedBox(height: AppSpace.s16),
        StatsCard(
          title: 'menu.atletas'.tr,
          subtitle: (d.athletes.length == 1 ? 'ep.uno' : 'ep.varios').trParams({'a': '${d.athletes.length}'}),
          child: d.athletes.isEmpty
              ? StatsMessage(
                  icon: Symbols.insights_rounded, text: 'ent.rosterVacio'.tr)
              : PerformanceTable(rows: d.athletes, onAthlete: _open),
        ),
      ]),
    );
  }
}

/// Tabla de rendimiento por atleta: columnas en pantallas anchas y lista en el teléfono.
class PerformanceTable extends StatelessWidget {
  final List<OrgPerformanceRow> rows;
  final ValueChanged<OrgPerformanceRow> onAthlete;
  const PerformanceTable({super.key, required this.rows, required this.onAthlete});

  static Widget effectiveness(double? v) {
    final (bg, fg) = v == null
        ? (AppColors.surfaceVariant, AppColors.textSecondary)
        : v >= 60
            ? (AppColors.successContainer, AppColors.success)
            : v >= 40
                ? (AppColors.warningContainer, AppColors.warning)
                : (AppColors.errorContainer, AppColors.error);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.full)),
      child: Text(v == null ? '—' : '${v.round()} %', style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: fg)),
    );
  }

  static Widget _sessions(OrgPerformanceRow a) {
    final ratio = a.sessionsPlanned == 0 ? 0.0 : (a.sessionsDone / a.sessionsPlanned).clamp(0.0, 1.0);
    return Row(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation(ratio < 0.6 && a.sessionsPlanned > 0 ? AppColors.error : AppColors.primary),
          ),
        ),
      ),
      const SizedBox(width: AppSpace.s8),
      Text('${a.sessionsDone}/${a.sessionsPlanned}', style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
    ]);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 700) {
          return Column(children: [
            for (final (i, a) in rows.indexed) ...[
              if (i > 0) Divider(height: 1, color: AppColors.background),
              EntityListTile(
                leading: EntityAvatar(text: a.name),
                title: '${a.name}${(a.category ?? '').isEmpty ? '' : ' · ${a.category}'}',
                subtitle: [
                  a.teams.isEmpty ? 'tablero.sinEquipo'.tr : a.teams.join(', '),
                  a.lastEvaluationDate == null
                      ? 'ih.sinEvaluaciones'.tr
                      : '${_kindLabel(a.lastEvaluationKind)} · ${entityDate(a.lastEvaluationDate!)}',
                  'ep.sesiones'.trParams({'a': '${a.sessionsDone}/${a.sessionsPlanned}'}),
                ].join(' · '),
                trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  effectiveness(a.lastEffectiveness),
                  const SizedBox(height: AppSpace.s4),
                  Sparkline(values: a.trend, width: 56, height: 16),
                ]),
                onTap: () => onAthlete(a),
              ),
            ],
          ]);
        }
        final head = TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary);
        final cell = TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary);
        Widget col(Widget child, int flex) => Expanded(flex: flex, child: child);
        Widget text(String s, {TextStyle? style}) => Text(s, maxLines: 2, overflow: TextOverflow.ellipsis, style: style ?? cell);
        return Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
            child: Row(children: [
              col(Text('tablero.atleta'.tr, style: head), 3),
              col(Text('rp.colEquipoEntrenador'.tr, style: head), 3),
              col(Text('rp.colUltimaEval'.tr, style: head), 2),
              col(Text('rp.colEfectividad'.tr, style: head), 1),
              col(Text('rp.colTendencia'.tr, style: head), 2),
              col(Text('tablero.kpiSesiones'.tr, style: head), 2),
            ]),
          ),
          for (final a in rows) ...[
            Divider(height: 1, color: AppColors.background),
            InkWell(
              onTap: () => onAthlete(a),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                child: Row(children: [
                  col(
                    Text.rich(TextSpan(children: [
                      TextSpan(text: a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      if ((a.category ?? '').isNotEmpty)
                        TextSpan(text: ' ${a.category}', style: TextStyle(color: AppColors.textSecondary)),
                    ]), style: cell, maxLines: 1, overflow: TextOverflow.ellipsis),
                    3,
                  ),
                  col(
                    text(a.teams.isEmpty
                        ? 'tablero.sinEquipo'.tr
                        : '${a.teams.join(', ')}${a.coaches.isEmpty ? '' : ' · ${a.coaches.join(', ')}'}',
                        style: a.teams.isEmpty ? cell.copyWith(color: AppColors.textSecondary) : null),
                    3,
                  ),
                  col(
                    text(a.lastEvaluationDate == null
                        ? '—'
                        : '${_kindLabel(a.lastEvaluationKind)} · ${entityDate(a.lastEvaluationDate!)}'),
                    2,
                  ),
                  col(Align(alignment: Alignment.centerLeft, child: effectiveness(a.lastEffectiveness)), 1),
                  col(
                    a.trend.length < 2
                        ? text('rp.sinDatos'.tr, style: cell.copyWith(color: AppColors.textSecondary))
                        : Align(alignment: Alignment.centerLeft, child: Sparkline(values: a.trend, width: 90, height: 20)),
                    2,
                  ),
                  col(_sessions(a), 2),
                ]),
              ),
            ),
          ],
        ]);
      });
}

/// Línea pequeña con la tendencia (verde si sube, roja si baja).
class Sparkline extends StatelessWidget {
  final List<double> values;
  final double width;
  final double height;
  const Sparkline({super.key, required this.values, required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(width: width, height: height);
    final up = values.last >= values.first;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _SparkPainter(values, up ? AppColors.success : AppColors.error)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _SparkPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final span = (max - min).abs() < 0.001 ? 1.0 : max - min;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 2 - (size.height - 4) * (values[i] - min) / span;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}
