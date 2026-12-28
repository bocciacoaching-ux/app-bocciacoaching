import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/saremas_salida.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/saremas_level_animation.dart';

/// Cancha de boccia a escala. De pie en celular y acostada ([horizontal], con los
/// boxes a la izquierda) en pantallas anchas. Informa los toques en metros.
class SaremasCourtView extends StatelessWidget {
  final bool horizontal;

  /// Centro del acercamiento; null = cancha completa.
  final Offset? zoomAt;

  /// Muestra las 18 zonas de la prueba de fuerza.
  final bool showZones;
  final Offset? marker;
  final Offset? white;
  final Offset? color;
  final String diagonal;
  final ValueChanged<Offset> onTap;
  final String semanticLabel;

  const SaremasCourtView({
    super.key,
    required this.diagonal,
    required this.onTap,
    required this.semanticLabel,
    this.horizontal = false,
    this.zoomAt,
    this.showZones = false,
    this.marker,
    this.white,
    this.color,
  });

  /// Lado (m) de la vista acercada: caben los círculos de 25 y 50 cm.
  static const double zoomSideM = 1.24;
  static const double _margin = 0.1;

  /// Parte visible, en metros y ya girada si va acostada.
  Rect get _window {
    final z = zoomAt;
    if (z != null) return Rect.fromCenter(center: _turn(z), width: zoomSideM, height: zoomSideM);
    return horizontal
        ? const Rect.fromLTRB(-_margin, -_margin, kCourtLengthM + _margin, kCourtWidthM + _margin)
        : const Rect.fromLTRB(-_margin, -_margin, kCourtWidthM + _margin, kCourtLengthM + _margin);
  }

  Offset _turn(Offset m) => horizontal ? Offset(m.dy, kCourtWidthM - m.dx) : m;
  Offset _unturn(Offset v) => horizontal ? Offset(kCourtWidthM - v.dy, v.dx) : v;

  @override
  Widget build(BuildContext context) {
    final window = _window;
    return AspectRatio(
      aspectRatio: window.width / window.height,
      child: LayoutBuilder(builder: (context, c) {
        final k = c.maxWidth / window.width;
        return Semantics(
          label: semanticLabel,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final m = _unturn(window.topLeft + d.localPosition / k);
              onTap(Offset(m.dx.clamp(0.0, kCourtWidthM), m.dy.clamp(0.0, kCourtLengthM)));
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: CustomPaint(
                size: Size.infinite,
                painter: _CourtPainter(
                  horizontal: horizontal,
                  window: window,
                  zoomed: zoomAt != null,
                  showZones: showZones,
                  marker: marker,
                  white: white,
                  color: color,
                  diagonal: diagonal,
                  red: AppColors.teamRed,
                  blue: AppColors.teamBlue,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _CourtPainter extends CustomPainter {
  final bool horizontal;
  final Rect window;
  final bool zoomed;
  final bool showZones;
  final Offset? marker;
  final Offset? white;
  final Offset? color;
  final String diagonal;
  final Color red;
  final Color blue;

  _CourtPainter({
    required this.horizontal,
    required this.window,
    required this.zoomed,
    required this.showZones,
    required this.marker,
    required this.white,
    required this.color,
    required this.diagonal,
    required this.red,
    required this.blue,
  });

  // La cancha es clara en los dos temas, como en las demás pruebas.
  static const _floor = Color(0xFFF7F9FB);
  static const _ink = Color(0xFF1D2733);
  static const _grey = Color(0xFF818890);
  static const _mark = Color(0xFF0B7468);

  /// Círculos de la prueba de fuerza alrededor de la blanca.
  static const _outer = Color(0xFFC2D6A8);
  static const _inner = Color(0xFF4E9A3D);

  Color get _own => diagonal == 'Azul' ? blue : red;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / window.width;
    canvas.save();
    canvas.scale(k);
    canvas.translate(-window.left, -window.top);
    if (horizontal) {
      // (x, y) → (y, 6 - x)
      canvas.translate(0, kCourtWidthM);
      canvas.rotate(-math.pi / 2);
    }
    _paintCourt(canvas);
    _paintBalls(canvas, k);
    canvas.restore();
    _paintLabels(canvas, k);
  }

  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  void _paintCourt(Canvas canvas) {
    const court = Rect.fromLTWH(0, 0, kCourtWidthM, kCourtLengthM);
    canvas.drawRect(court, Paint()..color = _floor);
    final own = ownBox(diagonal);
    for (var box = 1; box <= 6; box++) {
      final r = Rect.fromLTWH(kCourtWidthM - box, 0, 1, kThrowLineM);
      canvas.drawRect(r, Paint()..color = const Color(0xFFE9EDF0));
      if (box == own) canvas.drawRect(r, Paint()..color = _own.withValues(alpha: 0.18));
      canvas.drawRect(r, _line(_grey, zoomed ? 0.01 : 0.03));
    }
    final v = Path()
      ..moveTo(0, 5.5)
      ..lineTo(3, 4)
      ..lineTo(6, 5.5);
    canvas.drawPath(
      Path.from(v)
        ..lineTo(6, kThrowLineM)
        ..lineTo(0, kThrowLineM)
        ..close(),
      Paint()..color = const Color(0x1F3F6F8D),
    );
    if (showZones) {
      final p = _line(_grey.withValues(alpha: 0.45), 0.015);
      for (var z = 1; z <= kForceZones; z++) {
        canvas.drawLine(Offset(0.42, forceZoneY(z)), Offset(kCourtWidthM, forceZoneY(z)), p);
      }
    }
    final ink = _line(_ink, zoomed ? 0.02 : 0.05);
    canvas.drawPath(v, ink);
    if (!zoomed) {
      canvas.drawLine(const Offset(2.75, 7.5), const Offset(3.25, 7.5), ink);
      canvas.drawLine(const Offset(3, 7.25), const Offset(3, 7.75), ink);
      canvas.drawRect(Rect.fromCenter(center: const Offset(3, 7.5), width: 0.35, height: 0.35), _line(_grey, 0.02));
    }
    canvas.drawRect(court, ink);
  }

  void _paintBalls(Canvas canvas, double k) {
    // Al acercar solo quedan las bolas y sus zonas.
    final m = zoomed ? null : marker;
    if (m != null) {
      if (showZones) {
        canvas.drawLine(Offset(0.42, m.dy), Offset(kCourtWidthM, m.dy), _line(_mark, 0.06));
        _dashed(canvas, boxPoint(ownBox(diagonal)), m, _line(const Color(0xFF3F6F8D), 0.04), 0.14, 0.1);
      }
      canvas.drawCircle(m, 0.45, Paint()..color = _mark.withValues(alpha: 0.16));
      canvas.drawCircle(m, 0.45, _line(_mark, 0.05));
      if (showZones) {
        canvas.drawCircle(m, 0.12, Paint()..color = Colors.white);
        canvas.drawCircle(m, 0.12, _line(_ink, 0.05));
      }
    }

    final w = white;
    if (w == null) return;
    canvas.drawCircle(w, 0.5, Paint()..color = _outer);
    canvas.drawCircle(w, 0.5, _line(const Color(0xFF8FB37A), zoomed ? 0.005 : 0.02));
    canvas.drawCircle(w, 0.25, Paint()..color = _inner.withValues(alpha: 0.85));
    if (zoomed) {
      // Cono de tiro del rival: hasta las dos esquinas del frente de su box.
      final cone = rivalCone(w, diagonal);
      canvas.drawPath(Path()..addPolygon(cone, true), Paint()..color = Colors.white.withValues(alpha: 0.5));
      final edge = _line(const Color(0xFF123F87), 0.007);
      _dashed(canvas, cone[0], cone[1], edge, 0.03, 0.02);
      _dashed(canvas, cone[3], cone[2], edge, 0.03, 0.02);
    }
    // A escala real al acercar; en la cancha completa, un mínimo para que se vean.
    final r = zoomed ? kBallDiameterM / 2 : math.max(kBallDiameterM / 2, 4.5 / k);
    _ball(canvas, w, r, Colors.white, _ink);
    final c = color;
    if (c != null) _ball(canvas, c, r, _own, Color.lerp(_own, Colors.black, 0.4)!);
  }

  void _ball(Canvas canvas, Offset at, double r, Color fill, Color edge) {
    canvas.drawCircle(at, r, Paint()..color = fill);
    canvas.drawCircle(at, r, _line(edge, r * 0.18));
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint p, double on, double off) {
    final len = (b - a).distance;
    if (len == 0) return;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += on + off) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + on, len), p);
    }
  }

  /// Los textos van fuera del giro para que siempre se lean derechos.
  void _paintLabels(Canvas canvas, double k) {
    void text(String t, Offset meters, double px, Color c) {
      final v = horizontal ? Offset(meters.dy, kCourtWidthM - meters.dx) : meters;
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: px, fontWeight: FontWeight.w700, color: c),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, (v - window.topLeft) * k - Offset(tp.width / 2, tp.height / 2));
    }

    if (!zoomed) {
      final own = ownBox(diagonal);
      for (var box = 1; box <= 6; box++) {
        text('$box', Offset(kCourtWidthM - box + 0.5, 1.25), (0.42 * k).clamp(11, 26).toDouble(),
            box == own ? Color.lerp(_own, Colors.black, 0.15)! : const Color(0xFF2F536A));
      }
      if (showZones) {
        for (var z = 1; z <= kForceZones; z++) {
          final last = z == kForceZones ? 0.15 : 0.0;
          text('$z', Offset(0.21, forceZoneY(z) - last), (0.25 * k).clamp(9, 16).toDouble(), const Color(0xFF4A5561));
        }
      }
      return;
    }
    final w = white;
    if (w == null) return;
    // Hacia abajo en pantalla, esté la cancha de pie o acostada.
    final down = horizontal ? const Offset(-1, 0) : const Offset(0, 1);
    text('25 cm', w + down * 0.21, (0.046 * k).clamp(10, 20).toDouble(), Colors.white);
    text('50 cm', w + down * 0.46, (0.046 * k).clamp(10, 20).toDouble(), const Color(0xFF2F5222));
  }

  @override
  bool shouldRepaint(covariant _CourtPainter old) =>
      old.horizontal != horizontal ||
      old.window != window ||
      old.showZones != showZones ||
      old.marker != marker ||
      old.white != white ||
      old.color != color ||
      old.diagonal != diagonal ||
      old.red != red ||
      old.blue != blue;
}

String _meters(Offset p) => forceZoneMeters(forceZoneAt(p.dy)).toStringAsFixed(1);

/// Antes de cada grupo de 6 lanzamientos: marcar en qué posición se harán.
class CourtPositionPicker extends StatefulWidget {
  final Offset? initial;
  final String diagonal;

  /// Lanzamientos que usan la posición, p. ej. «1–6».
  final String throwsLabel;

  /// Primer lanzamiento que necesitará otra posición (null = no hay más).
  final int? nextAt;
  final bool hasPenalty;
  final ValueChanged<Offset> onConfirm;

  /// Botón secundario: cancelar el cambio o volver al lanzamiento anterior.
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const CourtPositionPicker({
    super.key,
    required this.diagonal,
    required this.throwsLabel,
    required this.onConfirm,
    this.initial,
    this.nextAt,
    this.hasPenalty = false,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  State<CourtPositionPicker> createState() => _CourtPositionPickerState();
}

class _CourtPositionPickerState extends State<CourtPositionPicker> {
  late Offset? _position = widget.initial;

  @override
  Widget build(BuildContext context) {
    final p = _position;
    final info = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            p == null ? 'sx.sinMarcar'.tr : 'sx.zonaMetros'.trParams({'z': '${forceZoneAt(p.dy)}', 'd': _meters(p)}),
            style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            [
              'sx.posicionSirve'.trParams({'l': widget.throwsLabel}),
              if (widget.hasPenalty) 'sx.posicionPenal'.tr,
              if (widget.nextAt != null) 'sx.posicionSiguiente'.trParams({'n': '${widget.nextAt}'}),
            ].join(' '),
            style: TextStyle(fontSize: AppType.bodySm, height: 1.45, color: AppColors.textSecondary),
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.s12),
      AppButton.primary(
        onPressed: p == null ? null : () => widget.onConfirm(p),
        expand: true,
        child: Text('sx.confirmarPosicion'.tr),
      ),
      if (widget.onSecondary != null) ...[
        const SizedBox(height: AppSpace.s8),
        AppButton.secondary(onPressed: widget.onSecondary, expand: true, child: Text(widget.secondaryLabel ?? '')),
      ],
    ]);

    return LayoutBuilder(builder: (context, c) {
      final horizontal = c.maxWidth >= 600;
      final wide = c.maxWidth >= 1000;
      final court = SaremasCourtView(
        horizontal: horizontal,
        showZones: true,
        marker: p,
        diagonal: widget.diagonal,
        semanticLabel: 'sx.marcaPosicion'.tr,
        onTap: (m) {
          if (m.dy < kThrowLineM) return; // los boxes no son una zona
          setState(() => _position = Offset(m.dx, forceZoneY(forceZoneAt(m.dy))));
        },
      );
      return SingleChildScrollView(
        padding: EdgeInsets.all(horizontal ? AppSpace.s24 : AppSpace.s16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1400),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('sx.marcaPosicion'.tr,
                  style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: AppSpace.s4),
              Text('sx.marcaPosicionAyuda'.trParams({'l': widget.throwsLabel}),
                  style: TextStyle(fontSize: AppType.body, height: 1.45, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s16),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 7, child: court),
                  const SizedBox(width: AppSpace.s24),
                  Expanded(flex: 3, child: info),
                ])
              else ...[
                if (horizontal)
                  court
                else
                  Center(child: SizedBox(width: math.min(c.maxWidth - AppSpace.s32, 280), child: court)),
                const SizedBox(height: AppSpace.s16),
                info,
              ],
            ]),
          ),
        ),
      );
    });
  }
}

/// Posición vigente del grupo, con la opción de cambiarla.
class CourtPositionChip extends StatelessWidget {
  final Offset position;
  final String throwsLabel;
  final VoidCallback onChange;

  const CourtPositionChip({super.key, required this.position, required this.throwsLabel, required this.onChange});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.only(left: AppSpace.s12, right: AppSpace.s4),
        decoration: BoxDecoration(color: AppColors.chart2Bg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Expanded(
            child: Text(
              'sx.posicionActual'.trParams({
                'z': '${forceZoneAt(position.dy)}',
                'd': _meters(position),
                'l': throwsLabel,
              }),
              style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
          TextButton(onPressed: onChange, child: Text('sx.cambiar'.tr)),
        ]),
      );
}

/// Ubicar cómo quedó la salida: la blanca en la cancha completa y luego, con la
/// vista acercada a ella, la bola de color.
class SalidaCourt extends StatefulWidget {
  final Offset? white;
  final Offset? color;
  final Offset? position;
  final String diagonal;
  final ValueChanged<Offset> onWhite;
  final ValueChanged<Offset> onColor;

  const SalidaCourt({
    super.key,
    required this.diagonal,
    required this.onWhite,
    required this.onColor,
    this.white,
    this.color,
    this.position,
  });

  @override
  State<SalidaCourt> createState() => _SalidaCourtState();
}

class _SalidaCourtState extends State<SalidaCourt> {
  late bool _moveWhite = widget.white == null;
  bool _wholeCourt = false;

  @override
  Widget build(BuildContext context) {
    final white = widget.white;
    final whole = white == null || _wholeCourt;
    Widget option(String label, bool whiteBall) {
      final on = _moveWhite == whiteBall;
      final c = whiteBall ? AppColors.primary : (widget.diagonal == 'Azul' ? AppColors.teamBlue : AppColors.teamRed);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => setState(() => _moveWhite = whiteBall),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(AppSpace.s8),
              decoration: BoxDecoration(
                color: on ? c.withValues(alpha: 0.12) : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: on ? c : AppColors.border, width: 2),
              ),
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(builder: (context, c) {
      // Ancho de pantalla, no de la columna: igual que al marcar la posición.
      final horizontal = MediaQuery.sizeOf(context).width >= 600;
      final court = SaremasCourtView(
        horizontal: horizontal,
        zoomAt: whole ? null : white,
        marker: widget.position,
        white: white,
        color: widget.color,
        diagonal: widget.diagonal,
        semanticLabel: 'sx.comoQuedoSalida'.tr,
        onTap: (m) {
          if (_moveWhite) {
            widget.onWhite(m);
          } else {
            widget.onColor(m);
          }
          setState(() {
            _wholeCourt = false;
            if (widget.color == null) _moveWhite = false;
          });
        },
      );
      final width = math.min(c.maxWidth, whole ? (horizontal ? 560.0 : 280.0) : 440.0);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_moveWhite ? 'sx.tocaBlanca'.tr : 'sx.tocaColor'.tr,
            style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        Center(child: SizedBox(width: width, child: court)),
        if (white != null) ...[
          const SizedBox(height: AppSpace.s12),
          Row(children: [
            option('sx.moverBlanca'.tr, true),
            const SizedBox(width: AppSpace.s8),
            option('sx.moverColor'.tr, false),
          ]),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _wholeCourt = !_wholeCourt),
              icon: Icon(_wholeCourt ? Symbols.zoom_in_rounded : Symbols.zoom_out_map_rounded, size: 18),
              label: Text(_wholeCourt ? 'sx.acercar'.tr : 'sx.verTodaCancha'.tr),
            ),
          ),
        ],
      ]);
    });
  }
}

/// Calificación de la salida calculada con la posición de las bolas.
class SalidaScoreCard extends StatelessWidget {
  final SalidaResult? result;

  /// Puntaje guardado (evaluaciones anteriores lo tienen sin las bolas).
  final int? score;
  final String diagonal;

  /// Distancia (m) de la blanca a la posición marcada.
  final double? offset;

  const SalidaScoreCard({super.key, required this.result, required this.score, required this.diagonal, this.offset});

  @override
  Widget build(BuildContext context) {
    final r = result;
    final s = score;
    final String why;
    if (r != null) {
      why = r.blocks ? 'sx.salidaN${r.score}'.tr : 'sx.salidaNoBloquea'.tr;
    } else {
      why = s == null ? 'sx.salidaPendiente'.tr : 'sx.salidaAnterior'.tr;
    }
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.s6),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))),
            const SizedBox(width: AppSpace.s8),
            Text(value,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: s == null ? AppColors.border : saremasLevelColor(s), width: s == null ? 1 : 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s == null ? AppColors.surfaceVariant : saremasLevelColor(s),
              shape: BoxShape.circle,
            ),
            child: Text(s == null ? '–' : '$s',
                style: TextStyle(
                    fontSize: AppType.headline,
                    fontWeight: FontWeight.w800,
                    color: s == null ? AppColors.textSecondary : AppColors.white)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('sx.calificacionAuto'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              Text(why,
                  style: TextStyle(
                      fontSize: AppType.body, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            ]),
          ),
        ]),
        if (r != null) ...[
          const SizedBox(height: AppSpace.s6),
          row('sx.distBolas'.tr, '${r.gapCm.toStringAsFixed(1)} cm'),
          row(
            'sx.lineaRival'.trParams({'b': '${rivalBox(diagonal)}'}),
            r.cover == 0
                ? 'sx.lineaLibre'.tr
                : (r.blocks ? 'sx.lineaBloqueada' : 'sx.lineaParcial').tr,
          ),
          if (offset != null) row('sx.blancaPosicion'.tr, '${(offset! * 100).round()} cm'),
        ],
      ]),
    );
  }
}
