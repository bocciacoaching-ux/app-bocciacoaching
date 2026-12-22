import 'package:flutter/material.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../shared/views/athlete_evaluation_history_screen.dart';
import 'entity_widgets.dart';

String _kindLabel(String? k) => switch (k) {
      'strength' => 'Fuerza',
      'direction' => 'Dirección',
      'saremas' => 'SAREMAS',
      _ => 'Evaluación',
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
          items: const {7: 'Últimos 7 días', 30: 'Últimos 30 días', 90: 'Últimos 90 días', 365: 'Último año'},
          onChanged: (v) => _days = v ?? 30,
        ),
        _drop<String?>(
          value: _teamId,
          items: {null: 'Todos los equipos', for (final t in _teams) t.id: t.name},
          onChanged: (v) => _teamId = v,
        ),
        _drop<String?>(
          value: _category,
          items: const {null: 'Todas las categorías', 'BC1': 'BC1', 'BC2': 'BC2', 'BC3': 'BC3', 'BC4': 'BC4'},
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
    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 900;
        return EntityPage(maxWidth: 1200, children: [
          _filters(),
          const SizedBox(height: AppSpace.s12),
          KpiGrid(kpis: d.kpis),
          const EntitySectionTitle('Atletas'),
          if (d.athletes.isEmpty)
            const EntityEmpty(
              icon: Icons.insights_outlined,
              title: 'Sin atletas para mostrar',
              text: 'Cuando tus atletas acepten la invitación verás aquí su rendimiento.',
              compact: true,
            )
          else if (wide)
            _table(d.athletes)
          else
            EntityCard(child: Column(children: [for (final a in d.athletes) _row(a)])),
          const SizedBox(height: AppSpace.s8),
          Text('Toca un atleta para ver sus evaluaciones (solo lectura).',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]);
      }),
    );
  }

  Widget _effectiveness(double? v) => Text(
        v == null ? '—' : '${v.round()}%',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: v == null ? AppColors.textSecondary : (v >= 60 ? AppColors.success : (v >= 40 ? AppColors.warning : AppColors.error)),
        ),
      );

  Widget _row(OrgPerformanceRow a) => EntityListTile(
        leading: EntityAvatar(text: a.name),
        title: a.name,
        subtitle: [
          if (a.category != null && a.category!.isNotEmpty) a.category!,
          a.teams.isEmpty ? 'sin equipo' : a.teams.join(', '),
          a.lastEvaluationDate == null
              ? 'sin evaluaciones'
              : '${_kindLabel(a.lastEvaluationKind)} · ${entityDate(a.lastEvaluationDate!)}',
          'sesiones ${a.sessionsDone}/${a.sessionsPlanned}',
        ].join(' · '),
        trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          _effectiveness(a.lastEffectiveness),
          Sparkline(values: a.trend, width: 56, height: 16),
        ]),
        onTap: () => _open(a),
      );

  Widget _table(List<OrgPerformanceRow> rows) {
    TextStyle head = TextStyle(color: AppColors.textSecondary, fontSize: AppType.label, fontWeight: FontWeight.w600);
    Widget cell(Widget child, {int flex = 1}) => Expanded(flex: flex, child: child);
    Widget text(String s) => Text(s, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.bodySm));
    return EntityCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          child: Row(children: [
            cell(Text('Atleta', style: head), flex: 3),
            cell(Text('Categoría', style: head)),
            cell(Text('Equipo · entrenador', style: head), flex: 3),
            cell(Text('Última evaluación', style: head), flex: 2),
            cell(Text('Efectividad', style: head)),
            cell(Text('Tendencia', style: head), flex: 2),
            cell(Text('Sesiones', style: head)),
          ]),
        ),
        for (final a in rows) ...[
          Divider(height: 1, color: AppColors.border),
          InkWell(
            onTap: () => _open(a),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
              child: Row(children: [
                cell(Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)), flex: 3),
                cell(text(a.category ?? '—')),
                cell(
                  text(a.teams.isEmpty
                      ? 'Sin equipo'
                      : '${a.teams.join(', ')}${a.coaches.isEmpty ? '' : ' · ${a.coaches.join(', ')}'}'),
                  flex: 3,
                ),
                cell(
                  text(a.lastEvaluationDate == null
                      ? '—'
                      : '${_kindLabel(a.lastEvaluationKind)} · ${entityDate(a.lastEvaluationDate!)}'),
                  flex: 2,
                ),
                cell(_effectiveness(a.lastEffectiveness)),
                cell(
                  a.trend.length < 2
                      ? Text('sin datos', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))
                      : Align(alignment: Alignment.centerLeft, child: Sparkline(values: a.trend, width: 80, height: 20)),
                  flex: 2,
                ),
                cell(text('${a.sessionsDone} / ${a.sessionsPlanned}')),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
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
