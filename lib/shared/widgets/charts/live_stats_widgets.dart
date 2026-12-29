import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

/// Piezas comunes de las estadísticas EN VIVO de las evaluaciones (fuerza,
/// dirección y SAREMAS+): encabezado, indicadores, secciones y gráficas.

/// Color de un puntaje 0..5 (de rojo a verde), igual en toda la app.
Color scoreColor(int score) => AppColors.score(score);

/// Color de un promedio 0..5.
Color averageColor(double avg) => scoreColor(avg.round());

// ══════════════════════════════════════════════════════════════════════
// ESTRUCTURA
// ══════════════════════════════════════════════════════════════════════

/// Encabezado con el degradado de la marca, punto "EN VIVO" y progreso.
class LiveStatsHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int done;
  final int total;

  const LiveStatsHeader({super.key, required this.title, this.subtitle, required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const _LivePill(),
          const Spacer(),
          Text('$done / $total',
              style: const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text(title, style: const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontSize: AppType.bodyLg, fontWeight: FontWeight.w900)),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpace.s2),
          Text(subtitle!, style: TextStyle(fontFamily: AppType.fontFamily, color: AppColors.onColorMuted, fontSize: AppType.label)),
        ],
        const SizedBox(height: AppSpace.s12),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: AppColors.onColorOverlay,
            valueColor: const AlwaysStoppedAnimation(AppColors.white),
          ),
        ),
      ]),
    );
  }
}

class _LivePill extends StatefulWidget {
  const _LivePill();

  @override
  State<_LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<_LivePill> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
      decoration: BoxDecoration(color: AppColors.onColorOverlay, borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        FadeTransition(
          opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Color(0xFF7CFFB2), shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: AppSpace.s6),
        Text('ep.enVivo'.tr,
            style: TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontSize: AppType.caption, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
      ]),
    );
  }
}

/// Indicador grande (valor + etiqueta), con anillo opcional.
class KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  /// 0..1 para dibujar un anillo de progreso; null = solo ícono.
  final double? ring;
  final String? caption;

  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.ring,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        SizedBox(
          width: 40,
          height: 40,
          child: ring == null
              ? Container(
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Icon(icon, color: color, size: 20),
                )
              : Stack(alignment: Alignment.center, children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: ring!.clamp(0.0, 1.0),
                      strokeWidth: 4.5,
                      backgroundColor: AppColors.surfaceVariant,
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                  Icon(icon, color: color, size: 16),
                ]),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 1),
            Text(value, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.titleSm, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
            if (caption != null)
              Text(caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}

/// Dos indicadores por fila.
class KpiGrid extends StatelessWidget {
  final List<Widget> tiles;
  const KpiGrid({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      rows.add(Row(children: [
        Expanded(child: tiles[i]),
        const SizedBox(width: AppSpace.s8),
        Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
      ]));
      if (i + 2 < tiles.length) rows.add(const SizedBox(height: AppSpace.s8));
    }
    return Column(children: rows);
  }
}

/// Tarjeta de sección con título, ícono y explicación corta.
class LiveSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? caption;
  final Widget child;
  final Widget? trailing;

  const LiveSection({super.key, required this.title, required this.icon, this.caption, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppSpace.s12),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.sm,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: 17, color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
          Expanded(
            child: Text(title, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          ),
          if (trailing != null) trailing!,
        ]),
        if (caption != null) ...[
          const SizedBox(height: AppSpace.s2),
          Text(caption!, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.3)),
        ],
        const SizedBox(height: AppSpace.s12),
        child,
      ]),
    );
  }
}

/// Aviso dentro de una sección cuando aún no hay datos.
class LiveEmpty extends StatelessWidget {
  final String text;
  const LiveEmpty(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Symbols.hourglass_empty_rounded, size: 16, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s6),
          Flexible(child: Text(text, style: TextStyle(fontFamily: AppType.fontFamily, color: AppColors.textSecondary, fontSize: AppType.label))),
        ]),
      );
}

/// Fila con barra horizontal (etiqueta, barra, valor).
class LiveBarRow extends StatelessWidget {
  final String label;
  final double fraction;
  final String value;
  final Color color;
  final String? caption;

  const LiveBarRow({super.key, required this.label, required this.fraction, required this.value, required this.color, this.caption});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs))),
          const SizedBox(width: AppSpace.s6),
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ),
          Text(value, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: FontWeight.w800, color: color)),
        ]),
        const SizedBox(height: AppSpace.s4),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: AppSpace.s2),
          Text(caption!, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// GRÁFICAS
// ══════════════════════════════════════════════════════════════════════

/// Barras de promedio (0-5) con etiqueta abajo. Las barras sin datos no se dibujan.
class AverageBarChart extends StatelessWidget {
  final List<String> labels;
  final List<double?> averages;
  final List<int>? counts;

  /// Color fijo por barra (si no, según el promedio).
  final List<Color>? colors;
  final double aspectRatio;

  const AverageBarChart({
    super.key,
    required this.labels,
    required this.averages,
    this.counts,
    this.colors,
    this.aspectRatio = 1.7,
  });

  @override
  Widget build(BuildContext context) {
    final n = labels.length;
    final barWidth = n > 12 ? 8.0 : (n > 7 ? 12.0 : 18.0);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: BarChart(
        BarChartData(
          maxY: 5,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 1,
            getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 22,
                getTitlesWidget: (v, _) => Text('${v.toInt()}',
                    style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= n) return const SizedBox();
                  // Con muchas barras se muestra una etiqueta sí y otra no.
                  if (n > 12 && i.isOdd) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpace.s4),
                    child: Text(labels[i],
                        style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              tooltipRoundedRadius: 8,
              getTooltipItem: (group, _, rod, __) {
                final i = group.x;
                final avg = averages[i];
                if (avg == null) return null;
                final c = counts == null ? '' : ' · ${'eh.lanz'.trParams({'n': '${counts![i]}'})}';
                return BarTooltipItem(
                  '${labels[i]}\n${avg.toStringAsFixed(1)} / 5$c',
                  const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontWeight: FontWeight.w700, fontSize: AppType.caption),
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < n; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: averages[i] ?? 0,
                  width: barWidth,
                  color: averages[i] == null
                      ? Colors.transparent
                      : (colors != null ? colors![i] : averageColor(averages[i]!)),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                  backDrawRodData: BackgroundBarChartRodData(show: true, toY: 5, color: AppColors.background),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Promedio por bloque, en orden: muestra si el atleta mantiene el nivel o
/// se cansa. Solo dibuja los bloques que ya tienen lanzamientos.
class BlockTrendChart extends StatelessWidget {
  final List<double?> averages;
  final String prefix;

  /// Muestra los promedios en porcentaje (SAREMAS+) en vez de sobre 5.
  final bool percent;

  const BlockTrendChart({super.key, required this.averages, this.prefix = 'B', this.percent = false});

  String _value(double avg) => percent ? '${(avg * 20).round()}%' : avg.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (var i = 0; i < averages.length; i++)
        if (averages[i] != null) FlSpot(i.toDouble(), averages[i]!),
    ];
    final overall = spots.isEmpty ? null : spots.map((s) => s.y).reduce((a, b) => a + b) / spots.length;
    return AspectRatio(
      aspectRatio: 1.8,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: math.max(1, averages.length - 1).toDouble(),
          minY: 0,
          maxY: 5,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 1,
            getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: percent ? 34 : 22,
                getTitlesWidget: (v, _) => Text(percent ? '${v.toInt() * 20}%' : '${v.toInt()}', style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: math.max(1, (averages.length / 8).ceil()).toDouble(),
                reservedSize: 24,
                getTitlesWidget: (v, _) => Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s4),
                  child: Text('$prefix${v.toInt() + 1}',
                      style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
          extraLinesData: ExtraLinesData(horizontalLines: [
            if (overall != null)
              HorizontalLine(
                y: overall,
                color: AppColors.iconMuted,
                strokeWidth: 1,
                dashArray: [4, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                  labelResolver: (l) => 'ep.prom'.trParams({'n': _value(l.y)}),
                ),
              ),
          ]),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              tooltipRoundedRadius: 8,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem('$prefix${s.x.toInt() + 1}: ${percent ? _value(s.y) : '${_value(s.y)} / 5'}',
                      const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontWeight: FontWeight.w700, fontSize: AppType.caption)),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.primary,
              barWidth: 3,
              dotData: FlDotData(
                show: true,
                getDotPainter: (s, _, __, ___) => FlDotCirclePainter(
                  radius: 4.5,
                  color: averageColor(s.y),
                  strokeWidth: 2,
                  strokeColor: AppColors.white,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [AppColors.primary.withValues(alpha: 0.22), AppColors.primary.withValues(alpha: 0.02)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cuántos lanzamientos hubo de cada puntaje (0 a 5).
class ScoreDistributionChart extends StatelessWidget {
  final List<int> counts; // 6 valores

  /// Rotula los niveles en porcentaje (0 %, 20 %… 100 %) en vez de 0 a 5.
  final bool percent;
  const ScoreDistributionChart({super.key, required this.counts, this.percent = false});

  @override
  Widget build(BuildContext context) {
    final total = counts.fold<int>(0, (a, b) => a + b);
    final maxC = counts.fold<int>(0, math.max);
    return Column(children: [
      SizedBox(
        height: 110,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i <= 5; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(counts[i] == 0 ? '' : '${counts[i]}',
                      style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w800, color: scoreColor(i))),
                  const SizedBox(height: AppSpace.s2),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    height: maxC == 0 ? 4 : math.max(4, 82 * counts[i] / maxC),
                    decoration: BoxDecoration(
                      color: counts[i] == 0 ? AppColors.surfaceVariant : scoreColor(i),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
      const SizedBox(height: AppSpace.s6),
      Row(children: [
        for (var i = 0; i <= 5; i++)
          Expanded(
            child: Column(children: [
              Container(
                width: percent ? 40 : 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: scoreColor(i), borderRadius: BorderRadius.circular(AppRadius.full)),
                child: Text(percent ? '${i * 20}%' : '$i', style: const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontWeight: FontWeight.w900, fontSize: AppType.caption)),
              ),
              const SizedBox(height: AppSpace.s2),
              Text(total == 0 ? '—' : '${(100 * counts[i] / total).round()}%',
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
          ),
      ]),
    ]);
  }
}

// ── Dispersión de los impactos ───────────────────────────────────────

/// Un impacto marcado en la diana (coordenadas 0-100) con su puntaje.
class ImpactPoint {
  final double x;
  final double y;
  final int score;
  final bool latest;
  const ImpactPoint(this.x, this.y, this.score, {this.latest = false});
}

/// Diana de fuerza (como en la prueba) con todos los impactos y el centro
/// del agrupamiento: muestra si el atleta tiende a quedarse corto o largo.
class ForceImpactScatter extends StatelessWidget {
  final List<ImpactPoint> points;
  const ForceImpactScatter({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _ForceScatterPainter(points))),
        ),
      ),
      const SizedBox(height: AppSpace.s8),
      _BiasText(points: points, vertical: true),
    ]);
  }
}

/// Franja de dirección (zonas 0-5 a lo ancho) con los impactos: muestra si
/// el atleta se desvía a la izquierda o a la derecha.
class DirectionImpactScatter extends StatelessWidget {
  final List<ImpactPoint> points;
  const DirectionImpactScatter({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(aspectRatio: 2.4, child: CustomPaint(painter: _DirectionScatterPainter(points))),
      const SizedBox(height: AppSpace.s8),
      _BiasText(points: points, vertical: false),
    ]);
  }
}

class _BiasText extends StatelessWidget {
  final List<ImpactPoint> points;
  final bool vertical;
  const _BiasText({required this.points, required this.vertical});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final mx = points.map((p) => p.x).reduce((a, b) => a + b) / points.length - 50;
    final my = points.map((p) => p.y).reduce((a, b) => a + b) / points.length - 50;
    String side(double v, String neg, String pos) => v.abs() < 4 ? 'ep.centrado'.tr : (v < 0 ? neg : pos);
    final parts = <String>[
      'ep.lateral'.trParams({'lado': side(mx, 'ep.aLaIzquierda'.tr, 'ep.aLaDerecha'.tr)}),
      if (vertical) 'ep.profundidad'.trParams({'lado': side(my, 'ep.largo'.tr, 'ep.corto'.tr)}),
    ];
    final left = points.where((p) => p.score < 5 && p.x < 50).length;
    final right = points.where((p) => p.score < 5 && p.x > 50).length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
      decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(children: [
        Icon(Symbols.my_location_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(
            '${'ep.tendencia'.tr} · ${parts.join(' · ')}'
            '${vertical ? '' : ' · ${'ep.fallos'.trParams({'izq': '$left', 'der': '$right'})}'}',
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.primaryStrong, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

void _paintImpacts(Canvas canvas, Size size, List<ImpactPoint> points, {double yScale = 1}) {
  final r = math.max(4.0, size.width * 0.025);
  for (final p in points) {
    final c = Offset(p.x / 100 * size.width, p.y / 100 * size.height * yScale);
    canvas.drawCircle(c, r, Paint()..color = scoreColor(p.score).withValues(alpha: 0.85));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = p.latest ? 2.5 : 1.2
        ..color = p.latest ? AppColors.headerGradientTop : AppColors.white,
    );
  }
  if (points.length >= 2) {
    // Centro del agrupamiento.
    final mx = points.map((p) => p.x).reduce((a, b) => a + b) / points.length;
    final my = points.map((p) => p.y).reduce((a, b) => a + b) / points.length;
    final c = Offset(mx / 100 * size.width, my / 100 * size.height * yScale);
    final k = r * 1.6;
    final paint = Paint()
      ..color = AppColors.headerGradientTop
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c.translate(-k, 0), c.translate(k, 0), paint);
    canvas.drawLine(c.translate(0, -k), c.translate(0, k), paint);
    canvas.drawCircle(c, k * 0.55, paint..style = PaintingStyle.stroke);
  }
}

class _ForceScatterPainter extends CustomPainter {
  final List<ImpactPoint> points;
  _ForceScatterPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final c = Offset(w / 2, size.height / 2);
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(rr);
    // Mismas zonas que la diana de la prueba de fuerza.
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFC68B3F));
    canvas.drawRect(Rect.fromLTWH(w * 0.07, w * 0.07, w * 0.86, w * 0.86), Paint()..color = const Color(0xFFF5E6C8));
    final sq = Rect.fromCenter(center: c, width: w * 0.68, height: w * 0.68);
    canvas.drawRect(sq, Paint()..color = const Color(0xFFDAE5C5));
    canvas.drawCircle(c, w * 0.24, Paint()..color = const Color(0xFFC2D6A8));
    canvas.drawCircle(c, w * 0.14, Paint()..color = const Color(0xFF4E9A3D));
    canvas.drawRect(
      sq,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014
        ..color = const Color(0xFFBDB89A),
    );
    final axis = Paint()
      ..color = const Color(0x552C2C2C)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, size.height), axis);
    canvas.drawLine(Offset(0, c.dy), Offset(w, c.dy), axis);
    _paintImpacts(canvas, size, points);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ForceScatterPainter old) => old.points != points;
}

class _DirectionScatterPainter extends CustomPainter {
  final List<ImpactPoint> points;
  _DirectionScatterPainter(this.points);

  // Mismas zonas que la diana de dirección (anchos relativos y puntajes).
  static const _units = [1.0, 1.0, 0.6, 1.0, 0.6, 1.0, 0.6, 1.0, 0.6, 1.0, 1.0];
  static const _scores = [0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 0];

  @override
  void paint(Canvas canvas, Size size) {
    final total = _units.reduce((a, b) => a + b);
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(rr);
    var x = 0.0;
    for (var i = 0; i < _units.length; i++) {
      final zw = _units[i] / total * size.width;
      canvas.drawRect(Rect.fromLTWH(x, 0, zw, size.height), Paint()..color = scoreColor(_scores[i]).withValues(alpha: 0.16));
      if (i > 0) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), Paint()..color = const Color(0x22000000));
      }
      final tp = TextPainter(
        text: TextSpan(
          text: '${_scores[i]}',
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w800, color: scoreColor(_scores[i])),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + zw / 2 - tp.width / 2, 3));
      x += zw;
    }
    canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height),
        Paint()..color = const Color(0x552C2C2C));
    // En la prueba el alto de la diana es el 75 % del ancho; aquí se ajusta a la franja.
    _paintImpacts(canvas, size, points);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DirectionScatterPainter old) => old.points != points;
}

/// Últimos puntajes como fichas de color (el más reciente a la derecha, resaltado).
class RecentScoresStrip extends StatelessWidget {
  final List<int> scores;
  final int slots;

  /// Texto de cada puntaje, en el mismo orden (por defecto, el número).
  final List<String>? labels;
  const RecentScoresStrip({super.key, required this.scores, this.slots = 12, this.labels});

  @override
  Widget build(BuildContext context) {
    final recent = scores.length <= slots ? scores : scores.sublist(scores.length - slots);
    final skipped = scores.length - recent.length;
    return Row(children: [
      for (var i = 0; i < slots; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
            child: Container(
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i < recent.length ? scoreColor(recent[i]) : AppColors.background,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: i == recent.length - 1 ? Border.all(color: AppColors.headerGradientTop, width: 2) : null,
              ),
              child: i < recent.length
                  ? Text(labels == null ? '${recent[i]}' : labels![skipped + i],
                      maxLines: 1,
                      style: TextStyle(
                          fontFamily: AppType.fontFamily,
                          color: AppColors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: labels == null ? AppType.label : AppType.caption))
                  : null,
            ),
          ),
        ),
    ]);
  }
}
