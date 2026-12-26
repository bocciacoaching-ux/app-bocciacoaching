import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/effectiveness.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import '../../shared/widgets/court_drawing.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Colores de las bolas de boccia.
Color get kBallRed => AppColors.teamRed;
Color get kBallBlue => AppColors.teamBlue;

Color ballColorOf(String? c) => c == 'azul' ? kBallBlue : (c == 'roja' ? kBallRed : AppColors.iconMuted);

/// Color según la efectividad: rojo < 40 %, naranja < 70 %, verde ≥ 70 %.
Color effectivenessColor(double? p) {
  if (p == null) return AppColors.iconMuted;
  if (p < 40) return AppColors.error;
  if (p < 70) return AppColors.warning;
  return AppColors.success;
}

String _pct(double v) => v == v.roundToDouble() ? '${v.round()} %' : '${v.toStringAsFixed(1)} %';

// ════════════════════════════════════════════════════════════════════
// EDITOR DEL MONTAJE
// ════════════════════════════════════════════════════════════════════

/// Formulario del montaje de un ejercicio: modalidad, color, cajón,
/// distancia y reparto de lanzamientos por mano.
/// Elige el color al azar, como el sorteo de la cámara de llamadas.
String drawBallColor([math.Random? random]) => (random ?? math.Random()).nextBool() ? 'roja' : 'azul';

/// Cambia el color y, si el cajón era el habitual del otro color, pasa al de este.
/// En individual el cajón va con el color: la roja sale del 3 y la azul del 4.
SectionSetup withBallColor(SectionSetup v, String c) {
  final other = c == 'roja' ? 'azul' : 'roja';
  final swapBox =
      v.modality == 'individual' || v.box == null || v.box == SectionSetup.defaultBox(v.modality, other);
  return withJackMeters(v.copyWith(
    ballColor: c,
    box: swapBox && v.modality != null ? SectionSetup.defaultBox(v.modality, c) : v.box,
  ));
}

/// Resultado de sortear la blanca.
class JackDraw {
  final SectionSetup setup;

  /// Distancia buscada (diagonal, m).
  final double meters;

  /// Rendimiento del atleta en esa distancia (si salió de sus evaluaciones).
  final DistancePoint? point;
  const JackDraw(this.setup, this.meters, this.point);

  bool get fromEvaluations => point != null;
}

/// Ubica la blanca al azar a una distancia diagonal (desde el frente del cajón)
/// en la que el atleta rinde menos según sus evaluaciones: entre sus 3 distancias
/// más débiles, con más probabilidad la peor. Sin evaluaciones, entre 2,5 y 8,5 m.
/// Queda en la cuadrícula de 50 cm.
JackDraw drawJack(SectionSetup v, DistanceProfile? profile, [math.Random? random]) {
  final r = random ?? math.Random();
  final weak = profile?.weakest ?? const <double>[];
  var target = 2.5 + r.nextInt(13) * 0.5;
  DistancePoint? point;
  if (weak.isNotEmpty) {
    final weights = [for (final m in weak) 101 - (profile!.at(m)?.percent ?? 50)];
    var pick = r.nextDouble() * weights.fold<double>(0, (a, b) => a + b);
    var i = 0;
    for (; i < weak.length - 1; i++) {
      pick -= weights[i];
      if (pick <= 0) break;
    }
    target = weak[i];
    point = profile!.at(target);
  }
  final fromX = v.box != null && v.box! >= 1 && v.box! <= 6 ? (v.box! - 0.5) * 100 : SectionSetup.courtWidthCm / 2;
  final cands = <(int, int, double)>[];
  for (var x = 50; x <= SectionSetup.courtWidthCm - 50; x += 50) {
    for (var y = 50; y <= SectionSetup.playLengthCm; y += 50) {
      final d = math.sqrt((x - fromX) * (x - fromX) + y * y) / 100;
      cands.add((x, y, (d - target).abs()));
    }
  }
  cands.sort((a, b) => a.$3.compareTo(b.$3));
  final best = cands.first.$3;
  final pool = cands.where((c) => c.$3 <= best + 0.08).toList();
  final c = pool[r.nextInt(pool.length)];
  return JackDraw(withJackMeters(v.copyWith(jackX: c.$1, jackY: c.$2)), target, point);
}

/// Elige el cajón. En individual el color va con el cajón (3 roja, 4 azul).
SectionSetup withBox(SectionSetup v, int box) {
  if (v.modality == 'individual' && (box == 3 || box == 4)) {
    return withJackMeters(v.copyWith(box: box, ballColor: box == 3 ? 'roja' : 'azul'));
  }
  return withJackMeters(v.copyWith(box: box));
}

/// Cambia la modalidad; en individual alinea cajón y color (3 roja, 4 azul).
SectionSetup withModalityRule(SectionSetup v, String modality) {
  final next = v.withModality(modality);
  if (modality != 'individual') return withJackMeters(next);
  if (next.ballColor != null) return withBallColor(next, next.ballColor!);
  return withBox(next, next.box ?? 3);
}

/// Con la blanca ubicada, la distancia de trabajo es la diagonal (recorrido real).
SectionSetup withJackMeters(SectionSetup v) {
  final d = v.diagonalMeters;
  return d == null ? v : v.copyWith(meters: d.clamp(0.5, 12.5).toDouble());
}

class SectionSetupEditor extends StatelessWidget {
  final SectionSetup value;
  final ValueChanged<SectionSetup> onChanged;

  /// Lanzamientos del ejercicio (para mostrar cuántos van con cada mano).
  final int throws;

  /// Rendimiento del atleta por distancia: el sorteo ubica la blanca donde rinde menos.
  final DistanceProfile? profile;

  const SectionSetupEditor({super.key, required this.value, required this.onChanged, this.throws = 0, this.profile});

  @override
  Widget build(BuildContext context) {
    final v = value;
    final validBoxes = SectionSetup.boxesFor(v.modality);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Label('comp.modalidad'.tr, Symbols.groups_rounded),
      SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'individual', label: Text('comp.individual'.tr)),
          ButtonSegment(value: 'pares', label: Text('sectionSetup.pares'.tr)),
          ButtonSegment(value: 'equipos', label: Text('menu.equipos'.tr)),
        ],
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        selected: {if (v.modality != null) v.modality!},
        onSelectionChanged: (s) =>
            onChanged(s.isEmpty ? v.copyWith(clearModality: true, clearBox: true) : withModalityRule(v, s.first)),
      ),
      const SizedBox(height: AppSpace.s16),
      _Label('sectionSetup.colorBolas'.tr, Symbols.circle_rounded),
      Wrap(spacing: AppSpace.s8, children: [
        for (final c in SectionSetup.colors)
          ChoiceChip(
            avatar: CircleAvatar(radius: 8, backgroundColor: ballColorOf(c)),
            label: Text(SectionSetup.colorLabel(c)),
            selected: v.ballColor == c,
            onSelected: (sel) => onChanged(sel ? withBallColor(v, c) : v.copyWith(clearColor: true)),
          ),
        ActionChip(
          avatar: Icon(Symbols.casino_rounded, size: 18, color: AppColors.primary),
          label: Text('sectionSetup.sortear'.tr),
          tooltip: 'sectionSetup.colorAzarBlancaDistancia'.tr,
          onPressed: () {
            final c = drawBallColor();
            final colored = withBallColor(v, c);
            final jack = drawJack(colored.box == null && colored.modality == null
                ? colored.copyWith(box: SectionSetup.defaultBox('individual', c))
                : colored, profile);
            onChanged(jack.setup);
            final where = SectionSetup.metersLabel(jack.setup.diagonalMeters ?? jack.meters);
            final why = jack.fromEvaluations
                ? 'sectionSetup.rindeEsaDistanciaSus'.trParams({'a': '${jack.point!.percent.round()}'})
                : profile == null
                    ? 'sectionSetup.distanciaAzar'.tr
                    : 'sectionSetup.sinEvaluacionesFuerzaDireccion'.tr;
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
              content: Text('sectionSetup.sorteoBlanca'.trParams({'a': '${SectionSetup.colorLabel(c).toLowerCase()}', 'b': '$where', 'c': '$why'})),
              duration: const Duration(seconds: 3),
            ));
          },
        ),
      ]),
      if (profile != null && profile!.hasData) ...[
        const SizedBox(height: AppSpace.s6),
        Text(
          'sw.debiles'.trParams({'a': profile!.weakest.map((m) => '${SectionSetup.metersLabel(m)} (${profile!.at(m)?.percent.round() ?? '—'} %)').join(' · ')}),
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary),
        ),
      ],
      const SizedBox(height: AppSpace.s16),
      _Label(
        'sectionSetup.posicionCanchaCajon'.tr,
        Symbols.grid_view_rounded,
        hint: switch (v.modality) {
          'pares' => 'sw.paresCajones'.tr,
          'equipos' => 'sw.equiposCajones'.tr,
          'individual' => 'sectionSetup.individualRoja3Azul'.tr,
          _ => 'sectionSetup.eligeModalidadPrimero'.tr,
        },
      ),
      _BoxStrip(
        selected: v.box,
        valid: v.modality == null ? const [] : validBoxes,
        color: ballColorOf(v.ballColor),
        onTap: (b) => onChanged(v.box == b ? withJackMeters(v.copyWith(clearBox: true)) : withBox(v, b)),
      ),
      const SizedBox(height: AppSpace.s16),
      _Label('sectionSetup.cajonBlanca'.tr, Symbols.place_rounded, hint: 'sectionSetup.tocaCajonCanchaCuadros'.tr),
      CourtPicker(value: v, onChanged: onChanged),
      const SizedBox(height: AppSpace.s16),
      _Label('sa.distancia'.tr, Symbols.straighten_rounded),
      Wrap(spacing: AppSpace.s8, children: [
        for (final d in SectionSetup.distances)
          ChoiceChip(
            label: Text(SectionSetup.distanceLabel(d)),
            selected: v.distance == d,
            onSelected: (sel) => onChanged(sel ? v.copyWith(distance: d) : v.copyWith(clearDistance: true)),
          ),
      ]),
      const SizedBox(height: AppSpace.s8),
      MetersField(value: v.meters, onChanged: (m) => onChanged(m == null ? v.copyWith(clearMeters: true) : v.copyWith(meters: m))),
      const SizedBox(height: AppSpace.s16),
      _HandSplitEditor(value: v, throws: throws, onChanged: onChanged),
    ]);
  }
}

/// Cancha del montaje, dibujada igual que la animación que ve el atleta
/// (acostada, cajones a la izquierda, piso de madera). Se toca un cajón para
/// elegir la salida y el campo para ubicar la blanca (cuadros de 50 cm).
/// Muestra la distancia lineal (desde la línea de lanzamiento) y la diagonal
/// (recorrido real desde el frente del cajón).
class CourtPicker extends StatelessWidget {
  final SectionSetup value;
  final ValueChanged<SectionSetup> onChanged;
  final double maxWidth;

  const CourtPicker({super.key, required this.value, required this.onChanged, this.maxWidth = 760});

  void _tap(Offset p, double w) {
    final k = w / BocciaCourt.length;
    final xm = p.dx / k; // a lo largo
    final ym = p.dy / k; // a lo ancho
    final v = value;
    if (xm < BocciaCourt.line) {
      // Zona de cajones: 1 arriba, 6 abajo.
      final b = (ym.floor() + 1).clamp(1, 6);
      final valid = v.modality == null || SectionSetup.boxesFor(v.modality).contains(b);
      if (valid) onChanged(withBox(v, b));
      return;
    }
    final jy = (((xm - BocciaCourt.line) * 2).round() * 50).clamp(50, SectionSetup.playLengthCm);
    final jx = ((ym * 2).round() * 50).clamp(0, SectionSetup.courtWidthCm);
    onChanged(withJackMeters(v.copyWith(jackX: jx, jackY: jy)));
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    return LayoutBuilder(builder: (context, constraints) {
      final w = math.min(constraints.maxWidth, maxWidth);
      final h = w * BocciaCourt.width / BocciaCourt.length;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: GestureDetector(
            onTapUp: (d) => _tap(d.localPosition, w),
            child: CustomPaint(
              size: Size(w, h),
              painter: _SetupCourtPainter(
                setup: v,
                valid: v.modality == null ? const [1, 2, 3, 4, 5, 6] : SectionSetup.boxesFor(v.modality),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Row(children: [
          _CourtStat(label: 'salida', value: v.box == null ? '—' : 'sectionSetup.cajon'.trParams({'a': '${v.box}'}), color: AppColors.textPrimary),
          const SizedBox(width: AppSpace.s6),
          _CourtStat(
              label: 'lineal',
              value: v.hasJack ? SectionSetup.metersLabel(v.linearMeters!) : '—',
              color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
          _CourtStat(
              label: 'sectionSetup.diagonalReal'.tr,
              value: v.hasJack ? SectionSetup.metersLabel(v.diagonalMeters!) : '—',
              color: _diagonalColor),
        ]),
        const SizedBox(height: AppSpace.s4),
        Row(children: [
          Expanded(
            child: Text('sectionSetup.diagonalEsRecorridoReal'.tr,
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
          ),
          if (v.hasJack)
            TextButton(
              onPressed: () => onChanged(v.copyWith(clearJack: true, clearMeters: true)),
              child: Text('sectionSetup.quitarBlanca'.tr),
            ),
        ]),
      ]);
    });
  }
}

const _diagonalColor = Color(0xFFE0592A);

class _CourtStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _CourtStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Column(children: [
            Text(value, style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w900, fontSize: AppType.body, color: color)),
            Text(label, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
        ),
      );
}

class _SetupCourtPainter extends CustomPainter {
  final SectionSetup setup;
  final List<int> valid;
  _SetupCourtPainter({required this.setup, required this.valid});

  /// Color de la camiseta y de las bolas del atleta (roja si no se eligió).
  Color get _own => setup.ballColor == 'azul' ? AppColors.chart1 : AppColors.error;

  void _pill(Canvas canvas, Offset center, String text, Color color, double k) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: AppType.fontFamily, color: color, fontSize: (k * 0.24).clamp(9.0, 11.5), fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: tp.width + 12, height: tp.height + 4),
      const Radius.circular(8),
    );
    canvas.drawRRect(r, Paint()..color = Colors.white.withValues(alpha: 0.92));
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / BocciaCourt.length;
    Offset p(Offset m) => Offset(m.dx * k, m.dy * k);
    BocciaCourt.clip(canvas, size);
    BocciaCourt.paintBase(
      canvas,
      size,
      box: setup.box,
      highlight: setup.ballColor == null ? null : _own,
      enabledBoxes: valid,
      grid: true,
      meterStep: size.width >= 500 ? 1 : 2,
    );

    if (setup.box != null) {
      BocciaCourt.paintAthlete(canvas, k, box: setup.box!, shirt: _own, inHand: _own);
    }

    if (setup.hasJack) {
      // jackX: a lo ancho (cm); jackY: distancia desde la línea de lanzamiento (cm).
      final jackM = Offset(BocciaCourt.line + setup.jackY! / 100, setup.jackX! / 100);
      final jack = p(jackM);
      final lineStart = p(Offset(BocciaCourt.line, jackM.dy));
      final from = p(BocciaCourt.launch(setup.box ?? 3).translate(0, setup.box == null ? 0.5 : 0));

      // Lineal: perpendicular a la línea de lanzamiento.
      canvas.drawLine(lineStart, jack, Paint()
        ..color = AppColors.primary
        ..strokeWidth = 2.5);
      // Diagonal: desde el frente del cajón (punteada).
      final dash = Paint()
        ..color = _diagonalColor
        ..strokeWidth = 2.5;
      final total = (jack - from).distance;
      final dir = (jack - from) / (total == 0 ? 1 : total);
      for (var d = 0.0; d < total; d += 12) {
        canvas.drawLine(from + dir * d, from + dir * math.min(d + 7, total), dash);
      }

      // Etiquetas: la lineal del lado contrario a la diagonal.
      final below = jack.dy > from.dy;
      _pill(canvas, Offset((lineStart.dx + jack.dx) / 2, jack.dy + (below ? 12 : -12)),
          SectionSetup.metersLabel(setup.linearMeters!), AppColors.primary, k);
      if (total > k * 0.8 && (jack.dy - from.dy).abs() > k * 0.3) {
        _pill(canvas, (from + jack) / 2 + Offset(0, below ? -12 : 12), SectionSetup.metersLabel(setup.diagonalMeters!),
            _diagonalColor, k);
      }

      BocciaCourt.paintBall(canvas, jack, math.max(0.2 * k, 6), BocciaCourt.jackColor);
    }
    BocciaCourt.paintBorder(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _SetupCourtPainter old) => old.setup != setup || old.valid.join() != valid.join();
}

/// Distancia de trabajo en metros: pasos de 0,5 m entre 0,5 y 12,5 m (vacío = sin definir).
class MetersField extends StatelessWidget {
  final double? value;
  final ValueChanged<double?> onChanged;
  const MetersField({super.key, required this.value, required this.onChanged});

  static const min = 0.5;
  static const max = 12.5;

  Future<void> _type(BuildContext context) async {
    final ctrl = TextEditingController(text: value == null ? '' : SectionSetup.metersLabel(value!).replaceAll(' m', ''));
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('sectionSetup.distanciaMetros'.tr),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: 'm', hintText: 'sectionSetup.ej45'.tr, border: OutlineInputBorder()),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text('myOrganizations.aceptar'.tr)),
        ],
      ),
    );
    ctrl.dispose();
    if (r == null) return;
    final m = double.tryParse(r.trim().replaceAll(',', '.'));
    if (m == null || r.trim().isEmpty) {
      onChanged(null);
      return;
    }
    onChanged((m.clamp(min, max) * 10).round() / 10);
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    Widget btn(IconData i, VoidCallback? onTap) => SizedBox(
          width: 34,
          height: 34,
          child: IconButton(
            padding: EdgeInsets.zero,
            iconSize: 18,
            onPressed: onTap,
            tooltip: i == Symbols.add_rounded ? 'teamTrainingSettings.sumar'.tr : 'teamTrainingSettings.restar'.tr,
            icon: Icon(i, color: onTap == null ? AppColors.border : AppColors.primary),
          ),
        );
    return Row(children: [
      Text('sectionSetup.metros'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, color: AppColors.textSecondary)),
      const SizedBox(width: AppSpace.s8),
      btn(Symbols.remove_rounded, v == null || v <= min ? null : () => onChanged(((v - 0.5).clamp(min, max) * 10).round() / 10)),
      InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: () => _type(context),
        child: Container(
          constraints: const BoxConstraints(minWidth: 70),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: v == null ? AppColors.background : AppColors.primary10,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Text(v == null ? 'editProfile.sinDefinir'.tr : SectionSetup.metersLabel(v),
              style: TextStyle(fontFamily: AppType.fontFamily, 
                fontWeight: FontWeight.w800,
                fontSize: AppType.bodySm,
                color: v == null ? AppColors.textSecondary : AppColors.primary,
              )),
        ),
      ),
      btn(Symbols.add_rounded, v != null && v >= max ? null : () => onChanged(v == null ? 3 : ((v + 0.5).clamp(min, max) * 10).round() / 10)),
      if (v != null)
        TextButton(onPressed: () => onChanged(null), child: Text('eq.quitar'.tr)),
    ]);
  }
}

/// Contra quién se trabaja: con oponente o en la diagonal propia.
class TargetModeSelector extends StatelessWidget {
  final bool ownDiagonal;
  final ValueChanged<bool> onChanged;
  final bool dense;
  const TargetModeSelector({super.key, required this.ownDiagonal, required this.onChanged, this.dense = false});

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
        style: dense ? const ButtonStyle(visualDensity: VisualDensity.compact) : null,
        segments: [
          ButtonSegment(value: false, icon: Icon(Symbols.people_outline_rounded, size: 16), label: Text('sectionSetup.conOponente'.tr)),
          ButtonSegment(value: true, icon: Icon(Symbols.person_outline_rounded, size: 16), label: Text('sectionSetup.diagonalPropia'.tr)),
        ],
        selected: {ownDiagonal},
        showSelectedIcon: false,
        onSelectionChanged: (v) => onChanged(v.first),
      );
}

/// Dónde se lanza, según lo definido en la cancha: "Cajón 3 · blanca 6,5 m (diag. 6,7 m)".
/// Null si el ejercicio no tiene montaje de cancha ni distancia.
String? targetLabel(SectionSetup setup) {
  final parts = [
    if (setup.box != null) 'sectionSetup.cajon'.trParams({'a': '${setup.box}'}),
    if (setup.hasJack)
      'sw.blancaDiag'.trParams({'a': SectionSetup.metersLabel(setup.linearMeters!), 'b': SectionSetup.metersLabel(setup.diagonalMeters!)})
    else if (setup.distanceText != null)
      setup.distanceText!,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

class _Label extends StatelessWidget {
  final String text;
  final IconData icon;
  final String? hint;
  const _Label(this.text, this.icon, {this.hint});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s8),
        child: Row(children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
          Text(text, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
          if (hint != null) ...[
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(hint!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
            ),
          ],
        ]),
      );
}

/// Los 6 cajones de lanzamiento, como se ven desde la cancha.
class _BoxStrip extends StatelessWidget {
  final int? selected;
  final List<int> valid;
  final Color color;
  final ValueChanged<int> onTap;
  const _BoxStrip({required this.selected, required this.valid, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        for (var b = 1; b <= 6; b++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
              child: () {
                final enabled = valid.contains(b);
                final isSel = selected == b;
                return Material(
                  color: isSel ? color : (enabled ? AppColors.surface : AppColors.surfaceVariant),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: enabled ? () => onTap(b) : null,
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: isSel ? color : (enabled ? AppColors.border : Colors.transparent)),
                      ),
                      child: Text('$b',
                          style: TextStyle(fontFamily: AppType.fontFamily, 
                            fontSize: AppType.bodyLg,
                            fontWeight: FontWeight.bold,
                            color: isSel ? AppColors.white : (enabled ? AppColors.textPrimary : AppColors.iconMuted),
                          )),
                    ),
                  ),
                );
              }(),
            ),
          ),
      ]),
    );
  }
}

class _HandSplitEditor extends StatelessWidget {
  final SectionSetup value;
  final int throws;
  final ValueChanged<SectionSetup> onChanged;
  const _HandSplitEditor({required this.value, required this.throws, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final r = value.rightHandPercent;
    final (right, left) = value.handSplit(throws);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Symbols.back_hand_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: AppSpace.s6),
        Expanded(
          child: Text('sectionSetup.volumenPorMano'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
        ),
        Switch(
          value: r != null,
          onChanged: (v) => onChanged(v ? value.copyWith(rightHandPercent: 60) : value.copyWith(clearHand: true)),
        ),
      ]),
      if (r != null) ...[
        Wrap(spacing: AppSpace.s6, children: [
          for (final p in const [50, 60, 70, 80, 100, 0])
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(p == 100 ? 'sectionSetup.soloDer'.tr : (p == 0 ? 'sw.soloIzq'.tr : '$p-${100 - p}')),
              selected: r == p,
              onSelected: (_) => onChanged(value.copyWith(rightHandPercent: p)),
            ),
        ]),
        Row(children: [
          Text('sectionSetup.izq'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
          Expanded(
            child: Slider(
              value: r.toDouble(),
              min: 0,
              max: 100,
              divisions: 20,
              label: 'sectionSetup.derIzq'.trParams({'a': '$r', 'b': '${100 - r}'}),
              onChanged: (v) => onChanged(value.copyWith(rightHandPercent: v.round())),
            ),
          ),
          Text('sectionSetup.der'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        Row(children: [
          Expanded(child: _HandBox(label: 'eh.manoDerecha'.tr, percent: r, throws: right, showThrows: throws > 0)),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: _HandBox(label: 'eh.manoIzquierda'.tr, percent: 100 - r, throws: left, showThrows: throws > 0)),
        ]),
      ] else
        Text('sectionSetup.sinRepartoAtletaLanza'.tr,
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
    ]);
  }
}

class _HandBox extends StatelessWidget {
  final String label;
  final int percent;
  final int throws;
  final bool showThrows;
  const _HandBox({required this.label, required this.percent, required this.throws, required this.showThrows});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
          Text(showThrows ? 'sectionSetup.lanz'.trParams({'a': '$percent', 'b': '$throws'}) : '$percent %',
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.primary)),
        ]),
      );
}

/// Hoja inferior para editar el montaje. Devuelve null si se cancela.
Future<SectionSetup?> showSectionSetupSheet(
  BuildContext context, {
  required String title,
  required SectionSetup initial,
  int throws = 0,
  String? applyLabel,
  DistanceProfile? profile,
  PlayScript? play,
}) {
  var current = initial;
  return showAppModal<SectionSetup>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
              if (throws > 0)
                Text('sectionSetup.lanzamientos'.trParams({'a': '$throws'}), style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s16),
              SectionSetupEditor(
                value: current,
                throws: throws,
                profile: profile,
                onChanged: (v) => setSheet(() => current = v),
              ),
              if (play != null && !play.isEmpty) ...[
                const SizedBox(height: AppSpace.s16),
                _Label('sectionSetup.asiVeAtletaJugada'.tr, Symbols.play_circle_rounded),
                Text(
                  'sectionSetup.jugadaAcomodaCajonColor'.tr,
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpace.s8),
                BocciaShotAnimation(
                  code: null,
                  name: '',
                  partName: '',
                  setup: current,
                  ownDiagonal: true,
                  script: play,
                ),
              ],
              const SizedBox(height: AppSpace.s20),
              Row(children: [
                TextButton(
                  onPressed: () => setSheet(() => current = SectionSetup.empty),
                  child: Text('bodyMap.limpiar'.tr),
                ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
                const SizedBox(width: AppSpace.s8),
                AppButton.primary(onPressed: () => Navigator.pop(ctx, current), child: Text(applyLabel ?? 'sl.aplicar'.tr)),
              ]),
            ]),
          ),
        ),
      ),
    ),
  );
}

// ════════════════════════════════════════════════════════════════════
// RESUMEN (chips)
// ════════════════════════════════════════════════════════════════════

/// Chips compactos con el montaje: modalidad, cajón, color, distancia y manos.
class SectionSetupChips extends StatelessWidget {
  final SectionSetup setup;
  final int throws;
  final bool dense;
  final Color? onDark;

  const SectionSetupChips({super.key, required this.setup, this.throws = 0, this.dense = true, this.onDark});

  @override
  Widget build(BuildContext context) {
    if (setup.isEmpty) return const SizedBox.shrink();
    final s = setup;
    final fs = dense ? 11.0 : 12.5;
    Widget chip(Widget leading, String text) => Container(
          padding: EdgeInsets.symmetric(horizontal: dense ? AppSpace.s6 : AppSpace.s8, vertical: dense ? AppSpace.s2 : AppSpace.s4),
          decoration: BoxDecoration(
            color: onDark != null ? Colors.white.withValues(alpha: 0.18) : AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: onDark != null ? null : Border.all(color: AppColors.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            leading,
            const SizedBox(width: AppSpace.s4),
            Text(text,
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: fs, fontWeight: FontWeight.w600, color: onDark ?? AppColors.textPrimary)),
          ]),
        );
    Icon icon(IconData i) => Icon(i, size: fs + 2, color: onDark ?? AppColors.iconMuted);

    String? hands;
    if (s.rightHandPercent != null) {
      final (r, l) = s.handSplit(throws);
      hands = throws > 0
          ? 'sw.manosN'.trParams({'a': '${s.rightHandPercent}', 'b': '$r', 'c': '${100 - s.rightHandPercent!}', 'd': '$l'})
          : 'sw.manos'.trParams({'a': '${s.rightHandPercent}', 'b': '${100 - s.rightHandPercent!}'});
    }

    return Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
      if (s.modality != null) chip(icon(Symbols.groups_rounded), SectionSetup.modalityLabel(s.modality)),
      if (s.box != null) chip(icon(Symbols.grid_view_rounded), 'sectionSetup.cajon'.trParams({'a': '${s.box}'})),
      if (s.ballColor != null)
        chip(CircleAvatar(radius: fs / 2, backgroundColor: ballColorOf(s.ballColor)), SectionSetup.colorLabel(s.ballColor)),
      if (s.distanceText != null) chip(icon(Symbols.straighten_rounded), s.distanceText!),
      if (s.hasJack)
        chip(icon(Symbols.place_rounded),
            'sw.blancaCap'.trParams({'a': SectionSetup.metersLabel(s.linearMeters!), 'b': SectionSetup.metersLabel(s.diagonalMeters!)})),
      if (hands != null) chip(icon(Symbols.back_hand_rounded), hands),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════
// EFECTIVIDAD
// ════════════════════════════════════════════════════════════════════

/// Píldora con la efectividad actual ("50 %"); al tocarla abre el popup.
class EffectivenessBadge extends StatelessWidget {
  final CodeEffectiveness? item;
  final String? distance;
  final bool loading;
  final VoidCallback? onTap;
  final bool large;

  const EffectivenessBadge({super.key, this.item, this.distance, this.loading = false, this.onTap, this.large = false});

  @override
  Widget build(BuildContext context) {
    final p = item?.atDistance(distance) ?? item?.percent;
    final color = effectivenessColor(p);
    final text = loading ? '…' : (p == null ? 'S/E' : '${p.round()} %');
    return Tooltip(
      message: 'sectionSetup.efectividadActualAtleta'.tr,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: large ? AppSpace.s12 : AppSpace.s6, vertical: large ? AppSpace.s6 : AppSpace.s2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Symbols.insights_rounded, size: large ? 16 : 13, color: color),
            const SizedBox(width: AppSpace.s2),
            Text(text,
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: large ? 13.5 : 11.5, fontWeight: FontWeight.w700, color: color)),
          ]),
        ),
      ),
    );
  }
}

/// Popup con la efectividad actual del atleta en el ejercicio que se está
/// programando (p. ej. "Control de fuerza 50 %").
Future<void> showEffectivenessPopup(
  BuildContext context, {
  required String title,
  required AthleteEffectiveness? data,
  CodeEffectiveness? item,
  String? componentKey,
  String? distance,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s20, vertical: AppSpace.s24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s12),
          child: _EffectivenessContent(
            title: title,
            data: data,
            item: item,
            componentKey: componentKey,
            distance: distance,
          ),
        ),
      ),
    ),
  );
}

class _EffectivenessContent extends StatelessWidget {
  final String title;
  final AthleteEffectiveness? data;
  final CodeEffectiveness? item;
  final String? componentKey;
  final String? distance;

  const _EffectivenessContent({
    required this.title,
    required this.data,
    required this.item,
    required this.componentKey,
    required this.distance,
  });

  @override
  Widget build(BuildContext context) {
    final it = item;
    final atDistance = it?.atDistance(distance);
    final main = atDistance ?? it?.percent;
    final color = effectivenessColor(main);

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('sectionSetup.efectividadActual'.tr,
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s2),
            Text(title, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
            if ((data?.athleteName ?? '').isNotEmpty)
              Text(data!.athleteName, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        IconButton(tooltip: 'comun.cerrar'.tr,
          visualDensity: VisualDensity.compact,
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Symbols.close_rounded),
        ),
      ]),
      const SizedBox(height: AppSpace.s16),
      if (data == null)
        _Empty('sectionSetup.noPudoConsultarEfectividad'.tr)
      else if (it == null || !it.hasData) ...[
        _Empty(it?.note ??
            'sectionSetup.atletaAunNoTiene'.trParams({'a': '${_suggestedTest(componentKey, it?.code)}'})),
        const SizedBox(height: AppSpace.s12),
        _Overview(data: data!),
      ] else ...[
        Row(children: [
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: (main! / 100).clamp(0.0, 1.0),
                  strokeWidth: 9,
                  backgroundColor: AppColors.surfaceVariant,
                  color: color,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Text(_pct(main), style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.title, fontWeight: FontWeight.bold, color: color)),
            ]),
          ),
          const SizedBox(width: AppSpace.s16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                atDistance != null
                    ? 'sectionSetup.distancia'.trParams({'a': '${SectionSetup.distanceLabel(distance).toLowerCase()}'})
                    : 'sectionSetup.efectividadGeneral'.tr,
                style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w600),
              ),
              if (atDistance != null && it.percent != null)
                Text('sectionSetup.general'.trParams({'a': '${_pct(it.percent!)}'}),
                    style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
              if (it.change != null) ...[
                const SizedBox(height: AppSpace.s4),
                _ChangeChip(change: it.change!),
              ],
              const SizedBox(height: AppSpace.s4),
              Text(_levelText(main), style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: color, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        if (it.hasDistances) ...[
          const SizedBox(height: AppSpace.s16),
          Text('ep.porDistancia'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.s6),
          for (final d in SectionSetup.distances)
            if (it.atDistance(d) != null)
              _Bar(
                label: SectionSetup.distanceLabel(d),
                percent: it.atDistance(d)!,
                highlight: d == distance,
              ),
        ],
        if (it.items.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s16),
          Text(it.componentKey == 'propulsion' ? 'sectionSetup.calculaCon'.tr : 'sectionSetup.gestosEvaluados'.tr,
              style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.s6),
          for (final g in it.items)
            _Bar(label: g.throws > 0 ? 'sectionSetup.lanz2'.trParams({'a': '${g.name}', 'b': '${g.throws}'}) : g.name, percent: g.percent),
        ],
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Icon(Symbols.fact_check_rounded, size: 15, color: AppColors.textSecondary),
          const SizedBox(width: AppSpace.s6),
          Expanded(
            child: Text(
              [it.source, if (it.lastDate != null) _date(it.lastDate!)].where((s) => s.isNotEmpty).join(' · '),
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ),
        ]),
        if (it.note != null) ...[
          const SizedBox(height: AppSpace.s6),
          Text(it.note!, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
        ],
      ],
      const SizedBox(height: AppSpace.s8),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(onPressed: () => Navigator.pop(context), child: Text('register.entendido'.tr)),
      ),
    ]);
  }

  static String _levelText(double p) {
    if (p < 40) return 'sectionSetup.necesitaTrabajoDalePrioridad'.tr;
    if (p < 70) return 'sectionSetup.desarrolloMantenVolumenAjusta'.tr;
    return 'sectionSetup.dominadoPuedesSubirExigencia'.tr;
  }

  static String _suggestedTest(String? componentKey, String? code) {
    if (componentKey == 'propulsion') {
      return switch ((code ?? '').toUpperCase()) {
        'FUE' => 'sectionSetup.controlFuerza'.tr,
        'DIR' => 'sectionSetup.controlDireccion'.tr,
        _ => 'sectionSetup.controlFuerzaDireccion'.tr,
      };
    }
    return 'SAREMAS+';
  }

  static String _date(DateTime d) {
    const m = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Symbols.info_rounded, size: 18, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary))),
        ]),
      );
}

/// Resumen de las tres evaluaciones cuando el ejercicio no tiene dato propio.
class _Overview extends StatelessWidget {
  final AthleteEffectiveness data;
  const _Overview({required this.data});

  @override
  Widget build(BuildContext context) {
    final areas = [data.strength, data.direction, data.saremas].whereType<EffectivenessArea>().toList();
    if (areas.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('sectionSetup.ultimasEvaluaciones'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.s6),
      for (final a in areas) _Bar(label: a.name, percent: a.percent),
    ]);
  }
}

class _ChangeChip extends StatelessWidget {
  final double change;
  const _ChangeChip({required this.change});

  @override
  Widget build(BuildContext context) {
    final up = change >= 0;
    final c = change == 0 ? AppColors.iconMuted : (up ? AppColors.trendUp : AppColors.trendDown);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(change == 0 ? Symbols.trending_flat_rounded : (up ? Symbols.trending_up_rounded : Symbols.trending_down_rounded),
          size: 16, color: c),
      const SizedBox(width: AppSpace.s4),
      Text('sw.vsAnterior'.trParams({'a': '${up ? '+' : ''}${change.toStringAsFixed(1)}'}),
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: c, fontWeight: FontWeight.w600)),
    ]);
  }
}

class _Bar extends StatelessWidget {
  final String label;
  final double percent;
  final bool highlight;
  const _Bar({required this.label, required this.percent, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final color = effectivenessColor(percent);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
      child: Row(children: [
        SizedBox(
          width: 130,
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: highlight ? FontWeight.bold : FontWeight.normal)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0.0, 1.0),
              minHeight: highlight ? 10 : 7,
              backgroundColor: AppColors.surfaceVariant,
              color: color,
            ),
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(_pct(percent),
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }
}
