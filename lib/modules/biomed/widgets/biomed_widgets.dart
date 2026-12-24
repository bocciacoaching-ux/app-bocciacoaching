import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/i18n/i18n_dates.dart';
import '../../../core/services/biomed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/wellness.dart';
import '../../../shared/widgets/body_map_widget.dart';
import '../../wellness/wellness_followup.dart';
import '../../wellness/widgets/follow_up_widgets.dart';

/// Colores de la disponibilidad para entrenar.
(Color, Color) availabilityColors(String availability) => switch (availability) {
      'available' => (AppColors.success, AppColors.successBg),
      'unavailable' => (AppColors.error, AppColors.errorBg),
      _ => (AppColors.warning, AppColors.warningBg),
    };

/// Color del semáforo de bienestar (Red, Yellow, Green).
Color readinessColor(String? level) => switch (level) {
      'Red' => AppColors.readinessRed,
      'Yellow' => AppColors.readinessAmber,
      'Green' => AppColors.readinessGreen,
      _ => AppColors.iconMuted,
    };

String readinessLabel(String? level) => switch (level) {
      'Red' => 'rs.rojo'.tr,
      'Yellow' => 'rs.amarillo'.tr,
      'Green' => 'rs.verde'.tr,
      _ => 'ic.sinSemaforo'.tr,
    };

/// Color por especialidad (identidad del profesional en notas y lesiones).
Color specialtyColor(String specialty) => switch (specialty) {
      'doctor' => AppColors.primary,
      'trainer' => AppColors.warning,
      'psych' => const Color(0xFF6B4EA0),
      _ => AppColors.success,
    };

/// Pastilla con texto y color de fondo suave.
class BioPill extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  final IconData? icon;
  const BioPill({super.key, required this.text, required this.color, required this.background, this.icon});

  factory BioPill.availability(String availability, {Key? key}) {
    final (fg, bg) = availabilityColors(availability);
    return BioPill(key: key, text: availabilityLabel(availability), color: fg, background: bg);
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.full)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: AppSpace.s4)],
          Text(text, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: color)),
        ]),
      );
}

/// Etiqueta gris (tejido, aparición, contexto...).
class BioTag extends StatelessWidget {
  final String text;
  const BioTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.xs + 2)),
        child: Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
      );
}

/// Tarjeta blanca con borde, como el resto de la app.
class BioCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final double borderWidth;
  const BioCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.s16),
    this.onTap,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: borderColor ?? AppColors.border, width: borderWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class BioSectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const BioSectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s8),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textStrong)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Barras de los cinco ítems del cuestionario (1 = pésimo, 5 = excelente).
class WellnessItemsBars extends StatelessWidget {
  final int fatigue;
  final int sleep;
  final int musclePain;
  final int stress;
  final int mood;
  const WellnessItemsBars({
    super.key,
    required this.fatigue,
    required this.sleep,
    required this.musclePain,
    required this.stress,
    required this.mood,
  });

  static Color _color(int v) => v <= 2
      ? AppColors.readinessRed
      : v == 3
          ? AppColors.readinessAmber
          : AppColors.readinessGreen;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('bio.item.sueno'.tr, sleep),
      ('bio.item.fatiga'.tr, fatigue),
      ('bio.item.dolor'.tr, musclePain),
      ('bio.item.estres'.tr, stress),
      ('bio.item.animo'.tr, mood),
    ];
    return Column(children: [
      for (final (label, v) in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
          child: Semantics(
            label: '$label: $v/5',
            excludeSemantics: true,
            child: Row(children: [
              SizedBox(width: 96, child: Text(label, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary))),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: LinearProgressIndicator(
                    value: (v.clamp(0, 5)) / 5,
                    minHeight: 8,
                    backgroundColor: AppColors.surfaceVariant,
                    color: _color(v),
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text('$v/5',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Todo lo que el atleta reportó en las preguntas de seguimiento de un
/// cuestionario: zonas de dolor en el mapa corporal, intensidad, dónde lo
/// siente más, cómo es y cuándo molesta, tipo de fatiga y fuentes de estrés,
/// con las alertas clínicas que se calculan de esas respuestas.
class PainAreasView extends StatelessWidget {
  final WellnessFollowUp? followUp;
  final bool compact;
  const PainAreasView({super.key, required this.followUp, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final f = followUp;
    if (f == null || f.isEmpty) {
      return Text('bio.sinDetalleReportado'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary));
    }
    final muscles = {for (final a in f.painAreas) ...a.muscleIds};
    final height = compact ? 150.0 : 190.0;
    Widget map(BodyView view) => SizedBox(
          height: height,
          child: IgnorePointer(
            child: HumanBodyMap(view: view, selectedMuscles: muscles, onMuscleTap: (_) {}, showHints: false),
          ),
        );
    final rows = <(String, String)>[
      if (f.painAreas.isNotEmpty) ('bodyMap.zonasConDolor'.tr, painAreasText(f.painAreas)),
      if (f.painIntensity != null)
        ('teamOverview.intensidad'.tr, '${f.painIntensity}/10 · ${painIntensityLabel(f.painIntensity!)}'),
      if (f.trimmedPainNote != null) ('followUp.dondeSienteMas'.tr, '«${f.trimmedPainNote}»'),
      if (f.painNature.isNotEmpty) ('followUp.sensacion'.tr, f.painNature.map((n) => n.label).join(' · ')),
      if (f.painBehavior != null) ('followUp.cuandoMolesta'.tr, f.painBehavior!.label),
      if (f.fatigueType != null) ('followUp.tipoFatiga'.tr, f.fatigueType!.label),
      if (f.stressSources.isNotEmpty)
        ('followUp.fuenteTension'.tr, f.stressSources.map((s) => s.label).join(' · ')),
    ];
    final alerts = followUpAlerts(f).where((a) => a.flag != FollowUpFlag.none).toList();
    final details = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (label, value) in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s6),
          child: Semantics(
            label: '$label: $value',
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              Text(value, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
            ]),
          ),
        ),
      for (final a in alerts) FollowUpAlertLine(alert: a),
    ]);
    if (muscles.isEmpty) return details;
    return LayoutBuilder(builder: (context, c) {
      final maps = Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: compact ? 70 : 90, child: map(BodyView.front)),
        SizedBox(width: compact ? 70 : 90, child: map(BodyView.back)),
      ]);
      // En pantallas angostas el mapa va arriba y el detalle debajo.
      if (c.maxWidth < 380) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: maps),
          const SizedBox(height: AppSpace.s8),
          details,
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        maps,
        const SizedBox(width: AppSpace.s12),
        Expanded(child: details),
      ]);
    });
  }
}

/// Puntaje total de los últimos días (5 a 25).
class WellnessTrend extends StatelessWidget {
  final List<BiomedWellnessDay> days;
  const WellnessTrend({super.key, required this.days});

  @override
  Widget build(BuildContext context) {
    if (days.length < 2) {
      return Text('bio.pocosDatos'.tr, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary));
    }
    final first = days.first.totalScore;
    final last = days.last.totalScore;
    return Semantics(
      label: 'bio.tendenciaDesc'.trParams({'a': '$first', 'b': '$last', 'n': '${days.length}'}),
      excludeSemantics: true,
      child: SizedBox(
        height: 90,
        child: CustomPaint(painter: _TrendPainter(days, AppColors.primary, AppColors.surfaceVariant), size: Size.infinite),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<BiomedWellnessDay> days;
  final Color line;
  final Color grid;
  _TrendPainter(this.days, this.line, this.grid);

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final v in [10, 15, 20]) {
      final y = size.height * (1 - (v - 5) / 20);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    final start = days.first.date;
    final span = days.last.date.difference(start).inDays.clamp(1, 1000);
    Offset at(BiomedWellnessDay d) => Offset(
          size.width * d.date.difference(start).inDays / span,
          size.height * (1 - (d.totalScore.clamp(5, 25) - 5) / 20),
        );
    final path = Path()..moveTo(at(days.first).dx, at(days.first).dy);
    for (final d in days.skip(1)) {
      final p = at(d);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
    for (final d in days) {
      canvas.drawCircle(at(d), 3.5, Paint()..color = readinessColor(d.readinessLevel));
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) => old.days != days || old.line != line;
}

/// Encabezado de una fila «Clave · valor».
class BioKeyValue extends StatelessWidget {
  final String label;
  final String value;
  const BioKeyValue(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s2),
          Text(value, style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w500, color: AppColors.textStrong)),
        ]),
      );
}

/// Fecha corta «23 dic 2026» en el idioma de la app.
String bioDate(DateTime d) => fechaCorta(d);
