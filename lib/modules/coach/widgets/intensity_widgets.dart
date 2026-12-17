import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Color de la zona de intensidad (baja, media, alta).
Color zoneColor(num v) => switch (rpeZone(v)) {
      'baja' => AppColors.scaleLow,
      'media' => AppColors.scaleMid,
      _ => AppColors.scaleHigh,
    };

/// Texto de ayuda con lo que suele reportar el atleta para [planned].
String? calibrationHint(IntensityCalibration? c, int? planned, {String? athleteName}) {
  if (c == null || planned == null || !c.enough) return null;
  final e = c.expectedFor(planned);
  if (e == null) return null;
  final who = (athleteName ?? '').trim().isEmpty ? 'el atleta' : athleteName!.trim().split(' ').first;
  final diff = e - planned;
  final how = diff >= 1
      ? 'la suele sentir más dura'
      : diff <= -1
          ? 'la suele sentir más suave'
          : 'la suele sentir parecida';
  return 'Cuando esperas $planned, $who $how: reporta ≈ ${e.toStringAsFixed(1)}.';
}

// ═══════════════════════════════════════════════════════════════════════
// SELECTOR DE INTENSIDAD ESPERADA (CR-10)
// ═══════════════════════════════════════════════════════════════════════

class IntensityPicker extends StatelessWidget {
  final int? value;
  final ValueChanged<int?> onChanged;
  final IntensityCalibration? calibration;
  final String? athleteName;
  final bool enabled;

  const IntensityPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.calibration,
    this.athleteName,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final hint = calibrationHint(calibration, value, athleteName: athleteName);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.speed_rounded, size: 18, color: AppColors.primary),
        const SizedBox(width: AppSpace.s6),
        const Expanded(
          child: Text('¿Qué intensidad esperas de esta sesión?',
              style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
        ),
        if (value != null)
          Text('$value · ${rpeName(value)}',
              style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.label, color: zoneColor(value!))),
      ]),
      const SizedBox(height: AppSpace.s8),
      LayoutBuilder(builder: (context, c) {
        final size = ((c.maxWidth - 10 * 4) / 11).clamp(26.0, 40.0);
        return Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
          for (var i = 0; i <= 10; i++)
            Tooltip(
              message: rpeName(i),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: enabled ? () => onChanged(value == i ? null : i) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == i ? zoneColor(i) : zoneColor(i).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: value == i ? zoneColor(i) : zoneColor(i).withValues(alpha: 0.25)),
                  ),
                  child: Text('$i',
                      style: TextStyle(fontFamily: AppType.fontFamily, 
                          fontWeight: FontWeight.w900, color: value == i ? Colors.white : AppColors.textPrimary)),
                ),
              ),
            ),
        ]);
      }),
      Padding(
        padding: EdgeInsets.only(top: AppSpace.s4),
        child: Text('Baja 0-3 · Media 4-6 · Alta 7-10 (misma escala que el RPE del atleta)',
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
      ),
      if (hint != null) ...[
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.tune_rounded, size: 16, color: AppColors.info),
            const SizedBox(width: AppSpace.s6),
            Expanded(child: Text(hint, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.info))),
          ]),
        ),
      ],
    ]);
  }
}

/// Hoja para fijar la intensidad esperada de una sesión ya programada.
/// Devuelve true si se guardó.
Future<bool> showPlannedRpeSheet(
  BuildContext context, {
  required String sessionId,
  int? current,
  String? athleteId,
  String? athleteName,
}) async {
  final saved = await showAppModal<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 620),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
    builder: (_) => _PlannedRpeSheet(sessionId: sessionId, current: current, athleteId: athleteId, athleteName: athleteName),
  );
  return saved ?? false;
}

class _PlannedRpeSheet extends StatefulWidget {
  final String sessionId;
  final int? current;
  final String? athleteId;
  final String? athleteName;
  const _PlannedRpeSheet({required this.sessionId, this.current, this.athleteId, this.athleteName});

  @override
  State<_PlannedRpeSheet> createState() => _PlannedRpeSheetState();
}

class _PlannedRpeSheetState extends State<_PlannedRpeSheet> {
  late int? _value = widget.current;
  IntensityCalibration? _calibration;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final id = widget.athleteId;
    if (id != null && id.isNotEmpty) {
      LiveTrainingService.instance.calibration(athleteId: id).then((r) {
        if (mounted && r.ok) setState(() => _calibration = r.data);
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await LiveTrainingService.instance.setPlannedRpe(widget.sessionId, _value);
    if (!mounted) return;
    if (r.error != null) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Intensidad esperada', style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
          Text(
            'Antes de que el atleta entrene, indica qué tan dura crees que será la sesión. '
            'Al terminar la compararemos con su RPE para calibrar tu percepción.',
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpace.s16),
          IntensityPicker(
            value: _value,
            onChanged: (v) => setState(() => _value = v),
            calibration: _calibration,
            athleteName: widget.athleteName,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: Text(_error!, style: TextStyle(fontFamily: AppType.fontFamily, color: AppColors.error, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: AppSpace.s16),
          Row(children: [
            const Spacer(),
            TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
            const SizedBox(width: AppSpace.s8),
            AppButton.primary(onPressed: _saving ? null : _save, child: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Guardar')),
          ]),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// ESPERADA VS. PERCIBIDA (una sesión)
// ═══════════════════════════════════════════════════════════════════════

class IntensityVs extends StatelessWidget {
  final int? planned;
  final int? athlete;
  final bool dense;
  const IntensityVs({super.key, this.planned, this.athlete, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final gap = planned != null && athlete != null ? athlete! - planned! : null;
    Widget box(String label, int? v) => Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(vertical: dense ? AppSpace.s6 : AppSpace.s8, horizontal: AppSpace.s8),
            decoration: BoxDecoration(
              color: v == null ? AppColors.background : zoneColor(v).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
              Text(v == null ? '—' : '$v/10',
                  style: TextStyle(fontFamily: AppType.fontFamily, 
                      fontSize: dense ? 16 : 20,
                      fontWeight: FontWeight.w900,
                      color: v == null ? AppColors.textSecondary : zoneColor(v))),
              if (!dense && v != null) Text(rpeName(v), style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption)),
            ]),
          ),
        );
    return Row(children: [
      box('Esperabas', planned),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
        child: Column(children: [
          Icon(Icons.compare_arrows_rounded, color: gap == null ? AppColors.iconMuted : AppColors.primary),
          if (gap != null)
            Text(gap == 0 ? '=' : (gap > 0 ? '+$gap' : '$gap'),
                style: TextStyle(fontFamily: AppType.fontFamily, 
                    fontWeight: FontWeight.w900,
                    color: gap.abs() <= 1 ? AppColors.success : AppColors.warning)),
        ]),
      ),
      box('Percibió el atleta', athlete),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════
// GRÁFICAS DE CALIBRACIÓN
// ═══════════════════════════════════════════════════════════════════════

/// Dispersión: intensidad esperada (x) vs. RPE del atleta (y), con la línea de
/// acuerdo perfecto (diagonal) y la recta real.
class CalibrationScatter extends StatelessWidget {
  final List<IntensityPoint> points;
  final double? slope;
  final double? intercept;
  const CalibrationScatter({super.key, required this.points, this.slope, this.intercept});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(
        aspectRatio: 1.25,
        child: CustomPaint(painter: _ScatterPainter(points, slope, intercept)),
      ),
      const SizedBox(height: AppSpace.s6),
      Text('Horizontal: lo que esperabas · Vertical: lo que percibió el atleta',
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s4),
      Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s4, children: [
        _legend(AppColors.iconMuted, 'Acuerdo perfecto', dashed: true),
        if (slope != null) _legend(AppColors.primary, 'Tendencia real'),
        _legend(AppColors.chart3, 'Sesión (más grande = varias iguales)', dot: true),
      ]),
    ]);
  }

  Widget _legend(Color c, String t, {bool dashed = false, bool dot = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
        dot
            ? Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle))
            : Container(width: 18, height: dashed ? 1.5 : 3, color: c),
        const SizedBox(width: AppSpace.s4),
        Text(t, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]);
}

class _ScatterPainter extends CustomPainter {
  final List<IntensityPoint> points;
  final double? slope;
  final double? intercept;
  _ScatterPainter(this.points, this.slope, this.intercept);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, bottom = 26.0, top = 8.0, right = 8.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    Offset at(double x, double y) => Offset(left + w * x / 10, top + h * (1 - y / 10));

    // Zonas de fondo (bajo, medio, alto) en el eje del entrenador.
    final zones = [(0.0, 3.5, AppColors.scaleLow), (3.5, 6.5, AppColors.scaleMid), (6.5, 10.0, AppColors.scaleHigh)];
    for (final z in zones) {
      canvas.drawRect(Rect.fromPoints(at(z.$1, 10), at(z.$2, 0)), Paint()..color = z.$3.withValues(alpha: 0.05));
    }

    final grid = Paint()
      ..color = AppColors.surfaceVariant
      ..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i <= 10; i += 2) {
      canvas.drawLine(at(0, i.toDouble()), at(10, i.toDouble()), grid);
      canvas.drawLine(at(i.toDouble(), 0), at(i.toDouble(), 10), grid);
      tp.text = TextSpan(text: '$i', style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary));
      tp.layout();
      tp.paint(canvas, at(0, i.toDouble()) - Offset(tp.width + 6, tp.height / 2));
      tp.paint(canvas, at(i.toDouble(), 0) + Offset(-tp.width / 2, 4));
    }
    // Diagonal de acuerdo perfecto (punteada).
    final diag = Paint()
      ..color = AppColors.iconMuted
      ..strokeWidth = 1.5;
    const dashes = 20;
    for (var i = 0; i < dashes; i += 2) {
      canvas.drawLine(at(10.0 * i / dashes, 10.0 * i / dashes), at(10.0 * (i + 1) / dashes, 10.0 * (i + 1) / dashes), diag);
    }

    // Recta real.
    if (slope != null && intercept != null) {
      double y(double x) => (intercept! + slope! * x).clamp(0.0, 10.0);
      canvas.drawLine(
          at(0, y(0)),
          at(10, y(10)),
          Paint()
            ..color = AppColors.primary
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round);
    }

    // Puntos agrupados (varias sesiones con los mismos valores = punto más grande).
    final counts = <(int, int), int>{};
    for (final p in points) {
      counts[(p.planned, p.athlete)] = (counts[(p.planned, p.athlete)] ?? 0) + 1;
    }
    counts.forEach((k, n) {
      final r = 4.0 + math.min(8.0, (n - 1) * 1.6);
      final o = at(k.$1.toDouble(), k.$2.toDouble());
      canvas.drawCircle(o, r + 1.5, Paint()..color = Colors.white);
      canvas.drawCircle(o, r, Paint()..color = AppColors.chart3.withValues(alpha: 0.85));
    });
  }

  @override
  bool shouldRepaint(covariant _ScatterPainter old) =>
      old.points != points || old.slope != slope || old.intercept != intercept;
}

/// Barras por zona: promedio de lo que esperabas vs. lo que percibió el atleta.
class ZoneComparison extends StatelessWidget {
  final List<IntensityZone> zones;
  const ZoneComparison({super.key, required this.zones});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final z in zones) ...[
        _zone(z),
        const SizedBox(height: AppSpace.s12),
      ],
    ]);
  }

  Widget _zone(IntensityZone z) {
    final color = switch (z.zone) { 'baja' => AppColors.scaleLow, 'media' => AppColors.scaleMid, _ => AppColors.scaleHigh };
    Widget bar(String label, double? v, Color c) => Row(children: [
          SizedBox(width: 72, child: Text(label, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: v == null ? 0 : (v / 10).clamp(0.0, 1.0),
                minHeight: 12,
                backgroundColor: AppColors.surfaceVariant,
                valueColor: AlwaysStoppedAnimation(c),
              ),
            ),
          ),
          SizedBox(
              width: 36,
              child: Text(v == null ? '—' : v.toStringAsFixed(1),
                  textAlign: TextAlign.right, style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w900, fontSize: AppType.label))),
        ]);
    final gap = z.gap;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('Sesiones que esperabas ${z.label.toLowerCase()}',
              style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
          const Spacer(),
          Text('${z.sessions}', style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s8),
        if (z.sessions == 0)
          Text('Sin sesiones en esta zona.', style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary))
        else ...[
          bar('Esperabas', z.coachAvg, AppColors.primary),
          const SizedBox(height: AppSpace.s4),
          bar('Atleta', z.athleteAvg, AppColors.chart3),
          const SizedBox(height: AppSpace.s6),
          Text(
            gap == null
                ? ''
                : gap >= 1
                    ? 'La sintió ${gap.toStringAsFixed(1)} puntos más dura (${z.harderPct?.round() ?? 0} % de las veces).'
                    : gap <= -1
                        ? 'La sintió ${(-gap).toStringAsFixed(1)} puntos más suave (${z.easierPct?.round() ?? 0} % de las veces).'
                        : 'Percepción parecida a la tuya.',
            style: TextStyle(fontFamily: AppType.fontFamily, 
                fontSize: AppType.label, fontWeight: FontWeight.w600, color: gap != null && gap.abs() >= 1 ? AppColors.warning : AppColors.success),
          ),
        ],
      ]),
    );
  }
}
