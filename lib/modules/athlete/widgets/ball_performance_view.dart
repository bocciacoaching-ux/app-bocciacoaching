import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/boccia_ball.dart';
import '../../../core/theme/app_dimens.dart';

/// Color de cada área en la gráfica (paleta validada para daltonismo).
const Map<String, Color> ballAreaColors = {
  'fuerza': Color(0xFF2F6FB0),
  'direccion': Color(0xFFD9822B),
  'saremas': Color(0xFF7A5BB5),
};

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// "18 nov".
String ballDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';

Color get _red => AppColors.teamRed;
Color get _blue => AppColors.teamBlue;

/// Rendimiento en evaluaciones con cada juego de bolas: avisos, gráfica con
/// los cambios marcados y los periodos entre cambios.
class BallPerformanceView extends StatelessWidget {
  final BallPerformance data;

  /// Gráfica y periodos lado a lado (tablet o escritorio con espacio).
  final bool twoColumns;
  final bool readOnly;

  const BallPerformanceView({super.key, required this.data, this.twoColumns = false, this.readOnly = false});

  @override
  Widget build(BuildContext context) {
    if (data.evaluations.isEmpty && data.changes.isEmpty) {
      return _Box(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.insights_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              readOnly
                  ? 'Aún no hay datos para comparar. Cuando el atleta cambie las bolas con las que juega (★) '
                      'y tenga evaluaciones, aquí verás si su rendimiento sube o baja con cada cambio.'
                  : 'Aún no hay datos para comparar. Marca con ★ las bolas con las que juegas: cada vez que '
                      'cambies alguna quedará registrado y se comparará con tus evaluaciones de control de '
                      'fuerza, control de dirección y SAREMAS+.',
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
            ),
          ),
        ]),
      );
    }

    final insights = [for (final i in data.insights) _InsightCard(i)];
    final chart = _Box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Rendimiento con cada juego de bolas',
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
        Text('Efectividad en evaluaciones · las líneas punteadas marcan cada cambio',
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        if (data.evaluations.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
            child: Text('Sin evaluaciones todavía: haz una de control de fuerza, dirección o SAREMAS+.',
                textAlign: TextAlign.center, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
          )
        else
          _PerformanceChart(data: data),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
          for (final e in ballPerformanceAreas.entries)
            if (data.evaluations.any((p) => p.area == e.key))
              _Legend(color: ballAreaColors[e.key]!, label: e.value),
          if (data.changes.isNotEmpty) _Legend(color: AppColors.iconMuted, label: 'Cambio de bolas', dashed: true),
        ]),
      ]),
    );
    final periods = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Juegos de bolas', style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.body, fontWeight: FontWeight.w900)),
      const SizedBox(height: AppSpace.s2),
      for (final p in data.periods) _PeriodCard(p),
    ]);

    if (twoColumns) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final i in insights) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s8), child: i),
        const SizedBox(height: AppSpace.s4),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: chart),
          const SizedBox(width: AppSpace.s16),
          Expanded(flex: 4, child: periods),
        ]),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final i in insights) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s8), child: i),
      const SizedBox(height: AppSpace.s4),
      chart,
      const SizedBox(height: AppSpace.s16),
      periods,
    ]);
  }
}

class _Box extends StatelessWidget {
  final Widget child;
  const _Box({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;
  const _Legend({required this.color, required this.label, this.dashed = false});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (dashed)
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Container(width: 4, height: 3, margin: const EdgeInsets.only(right: AppSpace.s2), color: color),
          ])
        else
          Container(width: 14, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs))),
        const SizedBox(width: AppSpace.s4),
        Text(label, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption)),
      ]);
}

class _InsightCard extends StatelessWidget {
  final BallInsight insight;
  const _InsightCard(this.insight);

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon) = switch (insight.kind) {
      'baja' => (AppColors.warningContainer, AppColors.warning.withValues(alpha: 0.35), AppColors.onTint(AppColors.warning), Icons.warning_amber_rounded),
      'sube' => (AppColors.successContainer, AppColors.success.withValues(alpha: 0.35), AppColors.onTint(AppColors.success), Icons.trending_up_rounded),
      _ => (AppColors.background, AppColors.surfaceVariant, AppColors.textSecondary, Icons.event_note_outlined),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: border)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 19, color: fg),
        const SizedBox(width: AppSpace.s8),
        Expanded(child: Text(insight.text, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, height: 1.4, color: fg))),
      ]),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final BallPeriod p;
  const _PeriodCard(this.p);

  String get _title {
    if (p.current) return 'Juego actual';
    if (p.from == null) return 'Antes del ${ballDay(p.to!)}';
    final end = p.to!.subtract(const Duration(days: 1));
    return '${ballDay(p.from!)} – ${ballDay(end)}';
  }

  String get _subtitle {
    final evals = '${p.evaluations} ${p.evaluations == 1 ? 'evaluación' : 'evaluaciones'}';
    if (p.current && p.from != null) return 'desde ${ballDay(p.from!)} · $evals';
    return evals;
  }

  @override
  Widget build(BuildContext context) {
    final ins = p.changes.where((c) => c.entered).toList();
    final outs = p.changes.where((c) => !c.entered).toList();
    String names(List<BallChangeItem> l) => l.map((c) => c.ballName.split(' · ').first).join(', ');
    String details(List<BallChangeItem> l) =>
        l.length == 1 && l.first.detail != null ? ' (${l.first.detail})' : '';
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s8),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.current ? AppColors.primary : AppColors.border, width: p.current ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_title, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: FontWeight.w800))),
          Text(_subtitle, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]),
        if (p.changes.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s4),
          Text.rich(
            TextSpan(style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.45), children: [
              if (ins.isNotEmpty) ...[
                TextSpan(
                    text: '${ins.length == 1 ? 'Entró' : 'Entraron'} ${names(ins)}',
                    style: TextStyle(fontFamily: AppType.fontFamily, color: AppColors.success, fontWeight: FontWeight.w700)),
                TextSpan(text: details(ins)),
              ],
              if (ins.isNotEmpty && outs.isNotEmpty) const TextSpan(text: ' · '),
              if (outs.isNotEmpty) ...[
                TextSpan(
                    text: '${outs.length == 1 ? 'Salió' : 'Salieron'} ${names(outs)}',
                    style: TextStyle(fontFamily: AppType.fontFamily, color: AppColors.error, fontWeight: FontWeight.w700)),
                TextSpan(text: details(outs)),
              ],
            ]),
          ),
        ],
        if (p.balls.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s6),
          Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
            for (final b in p.balls)
              Tooltip(
                message: b.detail == null ? b.name : '${b.name} · ${b.detail}',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                  decoration: BoxDecoration(
                    color: (b.isRed ? _red : _blue).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: b.isRed ? _red : _blue, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpace.s4),
                    Text(b.name.split(' · ').first,
                        style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
          ]),
        ],
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          for (final (i, a) in p.areas.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.s6),
            Expanded(child: _AreaCell(a)),
          ],
        ]),
      ]),
    );
  }
}

class _AreaCell extends StatelessWidget {
  final BallPeriodArea a;
  const _AreaCell(this.a);

  @override
  Widget build(BuildContext context) {
    final label = switch (a.area) {
      'fuerza' => 'Fuerza',
      'direccion' => 'Dirección',
      _ => 'SAREMAS+',
    };
    final c = a.change;
    final changeColor = c == null || c.abs() < 1
        ? AppColors.iconMuted
        : (c < 0 ? AppColors.error : AppColors.success);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
        Text.rich(TextSpan(children: [
          TextSpan(
            text: a.average == null ? '—' : '${a.average!.round()} %',
            style: TextStyle(fontFamily: AppType.fontFamily, 
              fontSize: AppType.body,
              fontWeight: FontWeight.w800,
              color: a.average == null ? AppColors.textSecondary : AppColors.textPrimary,
            ),
          ),
          if (c != null)
            TextSpan(
              text: '  ${c > 0 ? '+' : c < 0 ? '−' : ''}${c.abs().round()}',
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w800, color: changeColor),
            ),
        ])),
      ]),
    );
  }
}

/// Gráfica de líneas: efectividad por área en el tiempo, con los cambios de
/// bolas como líneas punteadas. Al tocar un punto se ve su valor.
class _PerformanceChart extends StatefulWidget {
  final BallPerformance data;
  const _PerformanceChart({required this.data});

  @override
  State<_PerformanceChart> createState() => _PerformanceChartState();
}

class _PerformanceChartState extends State<_PerformanceChart> {
  BallEvalPoint? _selected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, 220);
      final geo = _ChartGeometry(widget.data, size);
      return MouseRegion(
        onHover: (e) => _pick(geo, e.localPosition, hover: true),
        onExit: (_) => setState(() => _selected = null),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (e) => _pick(geo, e.localPosition),
          child: Semantics(
            label: 'Gráfica de efectividad en evaluaciones con los cambios de bolas',
            child: CustomPaint(size: size, painter: _ChartPainter(widget.data, geo, _selected)),
          ),
        ),
      );
    });
  }

  void _pick(_ChartGeometry geo, Offset pos, {bool hover = false}) {
    BallEvalPoint? best;
    var bestD = double.infinity;
    for (final p in widget.data.evaluations) {
      final d = (geo.point(p) - pos).distance;
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    final pick = bestD <= 24 ? best : null;
    if (pick != _selected && (pick != null || hover)) setState(() => _selected = pick);
  }
}

class _ChartGeometry {
  final Rect plot;
  final DateTime start;
  final DateTime end;
  final double minY;
  final double maxY;

  factory _ChartGeometry(BallPerformance d, Size s) {
    final dates = [
      ...d.evaluations.map((e) => e.date),
      ...d.changes.map((c) => c.date),
    ]..sort();
    var start = dates.isEmpty ? DateTime.now().subtract(const Duration(days: 30)) : dates.first;
    var end = dates.isEmpty ? DateTime.now() : dates.last;
    if (end.difference(start).inDays < 14) {
      start = start.subtract(const Duration(days: 7));
      end = end.add(const Duration(days: 7));
    }
    final values = d.evaluations.map((e) => e.percent);
    var minY = values.isEmpty ? 40.0 : ((values.reduce(math.min) - 5) / 10).floorToDouble() * 10;
    var maxY = values.isEmpty ? 90.0 : ((values.reduce(math.max) + 5) / 10).ceilToDouble() * 10;
    minY = minY.clamp(0, 90).toDouble();
    maxY = maxY.clamp(minY + 10, 100).toDouble();
    return _ChartGeometry._(Rect.fromLTRB(36, 22, s.width - 10, s.height - 22), start, end, minY, maxY);
  }

  _ChartGeometry._(this.plot, this.start, this.end, this.minY, this.maxY);

  double x(DateTime d) {
    final total = end.difference(start).inMinutes.toDouble();
    final t = total <= 0 ? 0.5 : d.difference(start).inMinutes / total;
    return plot.left + plot.width * t.clamp(0.0, 1.0);
  }

  double y(double v) => plot.bottom - plot.height * ((v - minY) / (maxY - minY)).clamp(0.0, 1.0);

  Offset point(BallEvalPoint p) => Offset(x(p.date), y(p.percent));
}

class _ChartPainter extends CustomPainter {
  final BallPerformance data;
  final _ChartGeometry g;
  final BallEvalPoint? selected;

  _ChartPainter(this.data, this.g, this.selected);

  void _text(Canvas canvas, String t, Offset at, {double size = 10, Color? color,
      FontWeight weight = FontWeight.w400, TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: size, color: color ?? AppColors.iconMuted, fontWeight: weight)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.right => at.dx - tp.width,
      TextAlign.center => at.dx - tp.width / 2,
      _ => at.dx,
    };
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = g.plot;
    // Cuadrícula recesiva y eje Y.
    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var v = g.minY; v <= g.maxY + 0.1; v += 10) {
      canvas.drawLine(Offset(p.left, g.y(v)), Offset(p.right, g.y(v)), grid);
      _text(canvas, '${v.round()}%', Offset(p.left - 6, g.y(v)), align: TextAlign.right);
    }
    // Meses en el eje X.
    var m = DateTime(g.start.year, g.start.month + 1);
    while (!m.isAfter(g.end)) {
      _text(canvas, _months[m.month - 1], Offset(g.x(m), p.bottom + 12), align: TextAlign.center);
      m = DateTime(m.year, m.month + 1);
    }
    // Cambios de bolas: línea punteada y etiqueta.
    final dash = Paint()
      ..color = AppColors.iconMuted
      ..strokeWidth = 1.2;
    for (final c in data.changes) {
      final x = g.x(c.date);
      for (var y = p.top; y < p.bottom; y += 7) {
        canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 4, p.bottom)), dash);
      }
      final label = '⇄ ${ballDay(c.date)}';
      final tp = TextPainter(
        text: TextSpan(text: label, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: Colors.white, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = tp.width + 12;
      final left = (x - w / 2).clamp(0.0, size.width - w);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, p.top - 20, w, 16), const Radius.circular(8)),
        Paint()..color = const Color(0xFF1F2A33),
      );
      tp.paint(canvas, Offset(left + 6, p.top - 20 + (16 - tp.height) / 2));
    }
    // Una línea por área (2 px) con marcadores de 8 px y anillo de superficie.
    for (final e in ballAreaColors.entries) {
      final pts = data.evaluations.where((v) => v.area == e.key).map(g.point).toList();
      if (pts.isEmpty) continue;
      final line = Paint()
        ..color = e.value
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final o in pts.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, line);
      for (final o in pts) {
        canvas.drawCircle(o, 5, Paint()..color = Colors.white);
        canvas.drawCircle(o, 4, Paint()..color = e.value);
      }
    }
    // Punto elegido: valor y juego de bolas.
    final s = selected;
    if (s != null) {
      final o = g.point(s);
      canvas.drawCircle(o, 7, Paint()
        ..color = ballAreaColors[s.area] ?? AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      final since = data.changes.where((c) => !c.date.isAfter(s.date)).firstOrNull;
      final line1 = '${ballPerformanceAreas[s.area] ?? s.area} · ${ballDay(s.date)}';
      final line2 = '${s.percent.round()} %${since == null ? '' : ' · juego del ${ballDay(since.date)}'}';
      final t1 = TextPainter(
        text: TextSpan(text: line1, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        textDirection: TextDirection.ltr,
      )..layout();
      final t2 = TextPainter(
        text: TextSpan(text: line2, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = math.max(t1.width, t2.width) + 16;
      const h = 40.0;
      var left = o.dx + 10;
      if (left + w > size.width) left = o.dx - 10 - w;
      var top = o.dy + 10;
      if (top + h > size.height) top = o.dy - 10 - h;
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(left, top, w, h), const Radius.circular(8));
      canvas.drawRRect(r, Paint()..color = AppColors.surface);
      canvas.drawRRect(r, Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke);
      t1.paint(canvas, Offset(left + 8, top + 5));
      t2.paint(canvas, Offset(left + 8, top + 21));
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.data != data || old.selected != selected || old.g.plot != g.plot;
}
