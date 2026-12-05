import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/section_setup.dart';

/// Cancha de boccia animada que muestra cómo se hace el ejercicio de la tanda:
/// en la salida se lanza la bola blanca y luego la de color; en la aproximación
/// la bola de color se arrima a la blanca; en el golpe saca la bola rival, etc.
///
/// Usa el montaje de la tanda: cajón de lanzamiento, color de la bola, distancia
/// (metros o corta / media / larga) y si es con oponente o en diagonal propia.
///
/// La cancha se dibuja en horizontal: a la izquierda la zona de lanzamiento
/// (6 cajones de 1 m × 2,5 m) y a la derecha el campo de juego (10 m).
class BocciaShotAnimation extends StatefulWidget {
  /// Código del ejercicio ("S", "Ap", "Rb"…) y su nombre.
  final String? code;
  final String name;

  /// Bloque (Propulsión, SAREMAS+, 2x1…): ayuda a elegir la animación.
  final String partName;
  final SectionSetup setup;
  final bool ownDiagonal;

  /// false = cuadro fijo (p. ej. la tarjeta de atrás).
  final bool animate;

  const BocciaShotAnimation({
    super.key,
    required this.code,
    required this.name,
    required this.partName,
    required this.setup,
    required this.ownDiagonal,
    this.animate = true,
  });

  @override
  State<BocciaShotAnimation> createState() => _BocciaShotAnimationState();
}

class _BocciaShotAnimationState extends State<BocciaShotAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late _Play _play;

  @override
  void initState() {
    super.initState();
    _play = _Play.build(widget);
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
    if (widget.animate) {
      _c.repeat();
    } else {
      _c.value = 0.95;
    }
  }

  @override
  void didUpdateWidget(covariant BocciaShotAnimation old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code ||
        old.name != widget.name ||
        old.setup != widget.setup ||
        old.ownDiagonal != widget.ownDiagonal) {
      _play = _Play.build(widget);
      if (widget.animate) {
        // Nueva tanda: la jugada arranca de cero y se sigue repitiendo.
        _c
          ..reset()
          ..repeat();
      }
    }
    if (old.animate != widget.animate) {
      if (widget.animate) {
        _c.repeat();
      } else {
        _c
          ..stop()
          ..value = 0.95;
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // En pantallas bajas se encoge la cancha; si no cabe, se omite el texto.
      if (c.maxHeight.isFinite && c.maxHeight < 36) return const SizedBox.shrink();
      final showCaption = !c.maxHeight.isFinite || c.maxHeight >= 90;
      return Semantics(
        label: _play.caption,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: AspectRatio(
              aspectRatio: _Court.length / _Court.width,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => CustomPaint(painter: _CourtPainter(_play, _c.value)),
                ),
              ),
            ),
          ),
          if (showCaption) ...[
            const SizedBox(height: 6),
            Text(
              _play.caption,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ],
        ]),
      );
    });
  }
}

// ════════════════════════════════════════════════════════════════════
// GUION DE LA JUGADA
// ════════════════════════════════════════════════════════════════════

abstract final class _Court {
  static const length = 12.5; // m (2,5 zona de lanzamiento + 10 campo)
  static const width = 6.0; // m
  static const line = 2.5; // línea de lanzamiento
  static const ballR = 0.2; // radio visual de la bola (m)
}

const _jackColor = Color(0xFFFDFDFD);
const _red = Color(0xFFD32F2F);
const _blue = Color(0xFF1565C0);

/// Un movimiento de una bola entre dos instantes (0..1 del ciclo).
class _Move {
  final double t0;
  final double t1;
  final Offset to;
  final bool aerial;
  final Curve curve;
  const _Move(this.t0, this.t1, this.to, {this.aerial = false, this.curve = Curves.easeOutCubic});
}

class _Ball {
  final Color color;
  final Offset start;

  /// Desde cuándo se ve (antes de lanzarla no está en la cancha).
  final double appearAt;
  final List<_Move> moves;

  /// Bola montada sobre otra: se dibuja encima con sombra.
  final bool mountedAtEnd;
  const _Ball(this.color, this.start, {this.appearAt = 0, this.moves = const [], this.mountedAtEnd = false});

  /// Posición y altura (0..1, para las bolas aéreas) en el instante [t].
  (Offset, double)? at(double t) {
    if (t < appearAt) return null;
    var pos = start;
    for (final m in moves) {
      if (t >= m.t1) {
        pos = m.to;
        continue;
      }
      if (t <= m.t0) break;
      final u = ((t - m.t0) / (m.t1 - m.t0)).clamp(0.0, 1.0);
      final k = m.curve.transform(u);
      final p = Offset.lerp(pos, m.to, k)!;
      return (p, m.aerial ? math.sin(math.pi * u) : 0);
    }
    return (pos, 0);
  }
}

class _Play {
  final List<_Ball> balls;
  final String caption;
  final int box;

  /// Punto objetivo (para marcar la distancia).
  final Offset target;
  final double meters;
  const _Play(this.balls, this.caption, this.box, this.target, this.meters, this.ownColor,
      {this.penaltyBox = false, this.ballScale = 1});

  /// Penal: cuadro de 35 × 35 cm en el centro de la cancha (cruz).
  final bool penaltyBox;

  /// Escala de las bolas dibujadas (en el penal más pequeñas para que quepan en el cuadro).
  final double ballScale;

  /// Centro de la cancha, donde va el cuadro de penal.
  static const penaltyCenter = Offset(_Court.line + 5, 3);
  static const penaltySide = 0.35;

  /// Color de la camiseta del atleta (el de sus bolas).
  final Color ownColor;

  /// Lanzamientos del atleta: instante en que suelta la bola y su color.
  List<(double, Color)> get throws => [
        for (final b in balls)
          if (b.moves.isNotEmpty && (b.start - Offset(_Court.line, box - 0.5)).distance < 0.01)
            (b.moves.first.t0, b.color),
      ];

  static double _distance(SectionSetup s) {
    if (s.meters != null) return s.meters!.clamp(1.0, 9.6);
    return switch (s.distance) {
      'corta' => 3.5,
      'larga' => 8.5,
      _ => 6.0,
    };
  }

  static _Play build(BocciaShotAnimation w) {
    final s = w.setup;
    final box = (s.box ?? 3).clamp(1, 6);
    final own = s.ballColor == 'azul' ? _blue : _red;
    final rival = s.ballColor == 'azul' ? _red : _blue;
    final ownName = s.ballColor == 'azul' ? 'azul' : 'roja';
    final meters = _distance(s);

    // Punto de salida: el frente del cajón.
    final launch = Offset(_Court.line, box - 0.5);
    // Objetivo: en diagonal propia va hacia el lado de la cancha de mi cajón;
    // con oponente (diagonal contraria) va hacia el lado del cajón del rival.
    final mySideUp = box <= 3; // cajones 1-3 arriba, 4-6 abajo
    final ty = w.ownDiagonal == mySideUp ? 1.8 : 4.2;
    final jack = Offset((_Court.line + meters).clamp(4.8, 12.0), ty);
    // La bola del oponente se queda delante del objetivo; la nuestra se arrima.
    final rivalPos = jack + const Offset(-0.45, 0.18);
    final near = jack + const Offset(-0.32, -0.2);
    final dir = (jack - launch) / (jack - launch).distance;

    final balls = <_Ball>[];
    String caption;

    void jackStatic() => balls.add(_Ball(_jackColor, jack));
    void rivalStatic([Offset? at]) => balls.add(_Ball(rival, at ?? rivalPos));

    final code = (w.code ?? '').trim();
    final name = w.name.toLowerCase();
    final part = w.partName.toLowerCase();

    // Penal: bola de color al cuadro de 35 × 35 cm del centro; válida si queda
    // dentro sin tocar las líneas. No hay blanca.
    if (code == '+' || name.contains('penal') || part.contains('penal')) {
      balls.add(_Ball(own, launch,
          appearAt: 0.04, moves: [_Move(0.06, 0.50, _Play.penaltyCenter, curve: Curves.easeOutQuart)]));
      return _Play(
        balls,
        'Penal: lanza la bola $ownName al cuadro de 35 × 35 cm del centro; vale si queda dentro sin tocar las líneas',
        box,
        _Play.penaltyCenter,
        5,
        own,
        penaltyBox: true,
        ballScale: 0.42,
      );
    }

    switch (code) {
      case 'S': // Salida / apertura: primero la blanca y luego la de color.
        balls
          ..add(_Ball(_jackColor, launch, moves: [_Move(0.05, 0.33, jack, curve: Curves.easeOutQuart)]))
          ..add(_Ball(own, launch, appearAt: 0.40, moves: [_Move(0.42, 0.70, near, curve: Curves.easeOutQuart)]));
        caption = 'Salida: lanza la bola blanca y luego la $ownName cerca de ella';
      case 'Rb': // Golpe / abrir por abajo: saca la bola rival.
        jackStatic();
        rivalStatic();
        final out = rivalPos + Offset(1.1, ty >= 3 ? 1.3 : -1.3);
        balls
          ..removeLast()
          ..add(_Ball(rival, rivalPos, moves: [_Move(0.40, 0.62, out, curve: Curves.easeOutCubic)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [
            _Move(0.08, 0.40, rivalPos - dir * 0.4, curve: Curves.easeInQuad),
            _Move(0.40, 0.50, rivalPos, curve: Curves.easeOut),
          ]));
        caption = 'Golpe: abre por abajo y saca la bola del rival';
      case 'Ra': // Bola aérea por encima de la que tapa.
        jackStatic();
        rivalStatic(jack - dir * 1.0);
        balls.add(_Ball(own, launch,
            appearAt: 0.06, moves: [_Move(0.08, 0.50, near, aerial: true, curve: Curves.easeInOutSine)]));
        caption = 'Bola aérea: pasa por encima de la que tapa y cae junto a la blanca';
      case 'Rr': // Rastrera: rodando pegada al piso.
        jackStatic();
        if (!w.ownDiagonal) rivalStatic();
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.62, near, curve: Curves.linear)]));
        caption = 'Rastrera: la bola rueda despacio hasta la blanca';
      case 'Ez': // Empujar la blanca hacia adentro.
        balls
          ..add(_Ball(_jackColor, jack, moves: [_Move(0.40, 0.62, jack + dir * 0.9)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.40, jack - dir * 0.4, curve: Curves.easeInQuad)]));
        caption = 'Empujar hacia adentro: la $ownName lleva la blanca más al fondo';
      case 'Ef': // Empujar hacia afuera.
        final side = Offset(0.7, ty >= 3 ? 1.2 : -1.2);
        balls
          ..add(_Ball(_jackColor, jack, moves: [_Move(0.40, 0.62, jack + side)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.40, jack - dir * 0.4, curve: Curves.easeInQuad)]));
        caption = 'Empujar hacia afuera: desplaza la blanca hacia la banda';
      case 'El': // Empujar en la zona blanca.
        rivalStatic(jack + const Offset(1.0, 0.15));
        balls
          ..add(_Ball(_jackColor, jack, moves: [_Move(0.40, 0.62, jack + dir * 0.75)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.40, jack - dir * 0.4, curve: Curves.easeInQuad)]));
        caption = 'Empujar en la zona blanca: acerca la blanca a tus bolas';
      case 'M': // Bola montada encima de otra.
        jackStatic();
        rivalStatic(jack - const Offset(0.4, 0));
        balls.add(_Ball(own, launch,
            appearAt: 0.06,
            mountedAtEnd: true,
            moves: [_Move(0.08, 0.52, jack - const Offset(0.4, 0.14), aerial: true, curve: Curves.easeInOutSine)]));
        caption = 'Bola montada: la $ownName queda encima de la otra bola';
      case 'At': // Tabla: rebota en la banda.
        jackStatic();
        rivalStatic(jack - dir * 0.9);
        final wall = Offset((launch.dx + jack.dx) / 2 + 0.6, ty >= 3 ? 5.8 : 0.2);
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [
          _Move(0.08, 0.32, wall, curve: Curves.easeInSine),
          _Move(0.32, 0.58, near, curve: Curves.easeOutCubic),
        ]));
        caption = 'Tabla: la bola rebota en la banda y llega a la blanca';
      case 'Sa': // Pique aéreo.
        jackStatic();
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [
          _Move(0.08, 0.34, jack - dir * 1.3, aerial: true, curve: Curves.easeInOutSine),
          _Move(0.34, 0.55, near),
        ]));
        caption = 'Pique aéreo: la bola cae antes y rueda hasta la blanca';
      case 'Sb': // Pique por abajo.
        jackStatic();
        rivalStatic(jack - dir * 0.8);
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [
          _Move(0.08, 0.36, jack - dir * 1.1, curve: Curves.easeInQuad),
          _Move(0.36, 0.52, near, aerial: true, curve: Curves.easeOutSine),
        ]));
        caption = 'Pique por abajo: salta sobre la bola que tapa y queda junto a la blanca';
      case 'C4': // Defender / cerrar el juego: tapar delante.
        jackStatic();
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.50, jack - dir * 1.1)]));
        caption = 'Cerrar el juego: deja la bola delante para tapar el camino';
      default:
        if (part.contains('propul') || name.contains('fuerza') || name.contains('direcci')) {
          // Propulsión: lanzar a la distancia pedida.
          balls.add(_Ball(own, launch, appearAt: 0.04, moves: [_Move(0.06, 0.46, jack, curve: Curves.easeOutQuart)]));
          caption = 'Lanza la bola $ownName a ${_distLabel(s, meters)}';
        } else {
          // Aproximación y demás: arrimarse a la blanca.
          jackStatic();
          if (!w.ownDiagonal) rivalStatic();
          balls.add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.48, near, curve: Curves.easeOutQuart)]));
          caption = code == 'Ap' || name.contains('aproxim')
              ? 'Aproximación: arrima la bola $ownName a la blanca'
              : 'Lanza la bola $ownName lo más cerca de la blanca';
        }
    }
    return _Play(balls, caption, box, jack, meters, own);
  }

  static String _distLabel(SectionSetup s, double m) =>
      s.meters != null ? SectionSetup.metersLabel(s.meters!) : '${SectionSetup.distanceLabel(s.distance).toLowerCase()} distancia';
}

// ════════════════════════════════════════════════════════════════════
// DIBUJO
// ════════════════════════════════════════════════════════════════════

class _CourtPainter extends CustomPainter {
  final _Play play;
  final double t;
  _CourtPainter(this.play, this.t);

  static const _floor = Color(0xFFF1E4CC);
  static const _line = Color(0xFF9C8466);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / _Court.length;
    Offset p(Offset m) => Offset(m.dx * k, m.dy * k);

    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRRect(rr, Paint()..color = _floor);

    final line = Paint()
      ..color = _line
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    // Zona de lanzamiento: cajones 1-6 (el del atleta resaltado).
    for (var i = 1; i <= 6; i++) {
      final r = Rect.fromLTWH(0, (i - 1) * k, _Court.line * k, k);
      if (i == play.box) {
        canvas.drawRect(r, Paint()..color = AppColors.primary.withValues(alpha: 0.16));
      }
      canvas.drawRect(r, line);
      final tp = TextPainter(
        text: TextSpan(
          text: '$i',
          style: TextStyle(
            color: i == play.box ? AppColors.primary : _line,
            fontSize: (k * 0.42).clamp(8.0, 14.0),
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
    }

    // Línea de lanzamiento, línea en V y cruz central.
    canvas.drawLine(p(const Offset(_Court.line, 0)), p(const Offset(_Court.line, _Court.width)), line..strokeWidth = 2);
    line.strokeWidth = 1.2;
    // Línea en V: vértice hacia la zona de lanzamiento (1,5 m de la línea) y
    // brazos que llegan a las bandas a 3 m.
    final v = Path()
      ..moveTo(p(const Offset(_Court.line + 3, 0)).dx, 0)
      ..lineTo(p(const Offset(_Court.line + 1.5, 3)).dx, p(const Offset(0, 3)).dy)
      ..lineTo(p(const Offset(_Court.line + 3, 0)).dx, size.height);
    canvas.drawPath(v, line);
    final cross = p(const Offset(_Court.line + 5, 3));
    canvas.drawLine(cross - Offset(k * 0.25, 0), cross + Offset(k * 0.25, 0), line);
    canvas.drawLine(cross - Offset(0, k * 0.25), cross + Offset(0, k * 0.25), line);

    // Marca de la distancia pedida.
    final mx = p(Offset(_Court.line + play.meters, 0)).dx;
    final dash = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var y = 0.0; y < size.height; y += 6) {
      canvas.drawLine(Offset(mx, y), Offset(mx, math.min(y + 3, size.height)), dash);
    }

    // Cuadro de penal en el centro (35 × 35 cm): el borde se pone verde
    // cuando la bola queda dentro sin tocar las líneas.
    if (play.penaltyBox) {
      final c = p(_Play.penaltyCenter);
      final side = _Play.penaltySide * k;
      final sq = Rect.fromCenter(center: c, width: side, height: side);
      canvas.drawRect(sq, Paint()..color = Colors.white.withValues(alpha: 0.8));
      final done = t >= 0.52;
      canvas.drawRect(
        sq,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = done ? 2.2 : 1.4
          ..color = done ? const Color(0xFF2E7D32) : _line,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '35 × 35 cm',
          style: TextStyle(color: _line, fontSize: (k * 0.26).clamp(7.0, 11.0), fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx - tp.width / 2, sq.bottom + 3));
    }

    _paintAthlete(canvas, k);

    // Bolas: primero las del piso, luego las aéreas o montadas (encima).
    final drawn = <(Offset, double, Color, bool)>[];
    for (final b in play.balls) {
      final s = b.at(t);
      if (s == null) continue;
      final mounted = b.mountedAtEnd && t >= b.moves.last.t1;
      drawn.add((s.$1, s.$2, b.color, mounted));
    }
    drawn.sort((a, b) => (a.$2 + (a.$4 ? 1 : 0)).compareTo(b.$2 + (b.$4 ? 1 : 0)));
    for (final (pos, h, color, mounted) in drawn) {
      final c = p(pos);
      final r = _Court.ballR * play.ballScale * k * (1 + 0.55 * h + (mounted ? 0.12 : 0));
      // Sombra (se separa cuando la bola va por el aire).
      canvas.drawCircle(
        c + Offset(r * 0.25 + h * r * 1.2, r * 0.35 + h * r * 1.6),
        _Court.ballR * play.ballScale * k,
        Paint()..color = Colors.black.withValues(alpha: 0.18 - h * 0.08),
      );
      canvas.drawCircle(c, r, Paint()..color = color);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color == _jackColor ? const Color(0xFF9E9E9E) : Colors.black.withValues(alpha: 0.25),
      );
      // Brillo.
      canvas.drawCircle(c - Offset(r * 0.35, r * 0.35), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.55));
    }
    canvas.restore();
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _line,
    );
  }

  /// Atleta en silla de ruedas visto desde arriba, en su cajón, mirando a la cancha.
  /// Antes de cada lanzamiento lleva el brazo atrás y lo suelta hacia adelante.
  void _paintAthlete(Canvas canvas, double k) {
    final c = Offset(1.55, play.box - 0.5);
    Offset p(Offset m) => Offset(m.dx * k, m.dy * k);
    RRect box(double l, double t, double r, double b, double rad) =>
        RRect.fromLTRBR((c.dx + l) * k, (c.dy + t) * k, (c.dx + r) * k, (c.dy + b) * k, Radius.circular(rad * k));

    const frame = Color(0xFF455A64);
    const wheel = Color(0xFF263238);
    const skin = Color(0xFFE0AC86);

    // Brazo de lanzamiento (derecho: hacia abajo en la vista) según el instante.
    const rest = 0.75; // rad: brazo apoyado hacia adelante
    var angle = rest;
    Color? inHand;
    for (final (t0, color) in play.throws) {
      const wind = 0.14; // duración del gesto antes de soltar
      // El ciclo se repite: el gesto del primer lanzamiento empieza al final del ciclo anterior.
      final t = (t0 - 0.3 < 0 && this.t > 1 + t0 - 0.3) ? this.t - 1 : this.t;
      if (t >= t0 - wind && t < t0) {
        final u = (t - (t0 - wind)) / wind;
        // Atrás (≈170°) y luego adelante hacia la cancha (≈ -5°).
        angle = u < 0.45
            ? _lerp(rest, 2.95, Curves.easeOut.transform(u / 0.45))
            : _lerp(2.95, -0.1, Curves.easeIn.transform((u - 0.45) / 0.55));
        inHand = color;
        break;
      }
      if (t >= t0 && t < t0 + 0.06) {
        // Termina el gesto con el brazo estirado y vuelve a reposo.
        angle = _lerp(-0.1, rest, (t - t0) / 0.06);
        break;
      }
      if (t < t0 - 0.14 && t >= t0 - 0.3) {
        inHand = color; // ya tiene la bola en la mano esperando
      }
    }

    final shadow = Paint()..color = Colors.black.withValues(alpha: 0.12);
    canvas.drawRRect(box(-0.42, -0.42, 0.42, 0.46, 0.12).shift(Offset(k * 0.05, k * 0.06)), shadow);

    // Ruedas grandes (a los lados) y ruedas pequeñas delanteras.
    final wheelPaint = Paint()..color = wheel;
    canvas.drawRRect(box(-0.38, -0.47, 0.22, -0.35, 0.05), wheelPaint);
    canvas.drawRRect(box(-0.38, 0.35, 0.22, 0.47, 0.05), wheelPaint);
    canvas.drawCircle(p(c + const Offset(0.38, -0.25)), 0.06 * k, wheelPaint);
    canvas.drawCircle(p(c + const Offset(0.38, 0.25)), 0.06 * k, wheelPaint);

    // Silla: asiento y espaldar.
    canvas.drawRRect(box(-0.36, -0.33, 0.3, 0.33, 0.08), Paint()..color = frame);
    canvas.drawRRect(box(-0.42, -0.3, -0.3, 0.3, 0.05), Paint()..color = const Color(0xFF37474F));

    // Torso con la camiseta del color de sus bolas.
    canvas.drawOval(
      Rect.fromCenter(center: p(c + const Offset(-0.06, 0)), width: 0.34 * k, height: 0.5 * k),
      Paint()..color = play.ownColor,
    );

    // Brazo izquierdo apoyado y brazo de lanzamiento.
    final armPaint = Paint()
      ..color = skin
      ..strokeWidth = 0.09 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p(c + const Offset(0.0, -0.2)), p(c + const Offset(0.22, -0.28)), armPaint);
    final shoulder = c + const Offset(0.0, 0.2);
    final hand = shoulder + Offset(math.cos(angle), math.sin(angle)) * 0.5;
    canvas.drawLine(p(shoulder), p(hand), armPaint);
    if (inHand != null) {
      canvas.drawCircle(p(hand), _Court.ballR * 0.8 * k, Paint()..color = inHand);
      canvas.drawCircle(
        p(hand),
        _Court.ballR * 0.8 * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.black.withValues(alpha: 0.3),
      );
    }

    // Cabeza.
    canvas.drawCircle(p(c + const Offset(0.02, 0)), 0.15 * k, Paint()..color = const Color(0xFF4E342E));
    canvas.drawCircle(p(c + const Offset(0.07, 0)), 0.1 * k, Paint()..color = skin);
  }

  static double _lerp(double a, double b, double u) => a + (b - a) * u.clamp(0.0, 1.0);

  @override
  bool shouldRepaint(covariant _CourtPainter old) => old.t != t || old.play != play;
}
