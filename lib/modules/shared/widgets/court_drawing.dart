import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Dibujo de la cancha de boccia acostada, compartido por la animación que ve
/// el atleta y la cancha del montaje que usa el entrenador: los dos ven lo mismo.
///
/// Coordenadas en metros: x a lo largo (0 = fondo de los cajones, 2,5 = línea
/// de lanzamiento, 12,5 = fondo de la cancha) e y a lo ancho (0..6). El cajón
/// `i` ocupa y = i-1 .. i (cajón 1 arriba, 6 abajo).
abstract final class BocciaCourt {
  static const length = 12.5;
  static const width = 6.0;
  static const line = 2.5;

  static const floor = Color(0xFFF1E4CC);
  static const lines = Color(0xFF9C8466);

  /// Centro de la cancha (la cruz): 5 m de la línea de lanzamiento.
  static const cross = Offset(line + 5, 3);

  /// Frente del cajón (por donde sale la bola).
  static Offset launch(int box) => Offset(line, box - 0.5);

  /// Fondo, cuadrícula opcional, cajones (el elegido resaltado), línea de
  /// lanzamiento, línea en V y cruz central. Quien llama recorta con
  /// [clip] antes y dibuja el borde con [paintBorder] al final.
  static void paintBase(
    Canvas canvas,
    Size size, {
    int? box,
    Color? highlight,
    List<int>? enabledBoxes,
    bool grid = false,
    int meterStep = 0,
  }) {
    final k = size.width / length;
    Offset p(Offset m) => Offset(m.dx * k, m.dy * k);
    canvas.drawRect(Offset.zero & size, Paint()..color = floor);

    // Cuadrícula de 50 cm en el campo (más marcada cada metro).
    if (grid) {
      for (var i = 1; i < 20; i++) {
        final x = (line + i * 0.5) * k;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height),
            Paint()..color = lines.withValues(alpha: i.isEven ? 0.28 : 0.15)..strokeWidth = 1);
      }
      for (var j = 1; j < 12; j++) {
        final y = j * 0.5 * k;
        canvas.drawLine(Offset(line * k, y), Offset(size.width, y),
            Paint()..color = lines.withValues(alpha: j.isEven ? 0.28 : 0.15)..strokeWidth = 1);
      }
    }

    final stroke = Paint()
      ..color = lines
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    // Zona de lanzamiento: cajones 1-6.
    for (var i = 1; i <= 6; i++) {
      final r = Rect.fromLTWH(0, (i - 1) * k, line * k, k);
      final enabled = enabledBoxes == null || enabledBoxes.contains(i);
      if (i == box) {
        canvas.drawRect(r, Paint()..color = (highlight ?? AppColors.primary).withValues(alpha: 0.18));
      } else if (!enabled) {
        canvas.drawRect(r, Paint()..color = Colors.black.withValues(alpha: 0.07));
      }
      canvas.drawRect(r, stroke);
      final tp = TextPainter(
        text: TextSpan(
          text: '$i',
          style: TextStyle(
            color: i == box ? (highlight ?? AppColors.primary) : (enabled ? lines : lines.withValues(alpha: 0.4)),
            fontSize: (k * 0.42).clamp(8.0, 14.0),
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // A la izquierda del cajón, para no taparlo con el atleta.
      tp.paint(canvas, Offset(r.left + k * 0.3, r.center.dy - tp.height / 2));
    }

    // Línea de lanzamiento.
    canvas.drawLine(p(const Offset(line, 0)), p(const Offset(line, width)), Paint()
      ..color = lines
      ..strokeWidth = 2);

    // Línea en V: vértice a 1,5 m de la línea de lanzamiento, en el centro, y
    // brazos que llegan a las bandas a 3 m de la línea.
    stroke.strokeWidth = 1.2;
    final v = Path()
      ..moveTo(p(const Offset(line + 3, 0)).dx, 0)
      ..lineTo(p(const Offset(line + 1.5, 3)).dx, p(const Offset(0, 3)).dy)
      ..lineTo(p(const Offset(line + 3, 0)).dx, size.height);
    canvas.drawPath(v, stroke);

    // Cruz central.
    final c = p(cross);
    canvas.drawLine(c - Offset(k * 0.25, 0), c + Offset(k * 0.25, 0), stroke);
    canvas.drawLine(c - Offset(0, k * 0.25), c + Offset(0, k * 0.25), stroke);

    // Metros desde la línea de lanzamiento.
    if (meterStep > 0) {
      for (var m = meterStep; m < 10; m += meterStep) {
        final tp = TextPainter(
          text: TextSpan(
            text: '$m m',
            style: TextStyle(color: lines, fontSize: (k * 0.26).clamp(8.0, 10.5), fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset((line + m) * k - tp.width / 2, size.height - tp.height - 2));
      }
    }
  }

  static RRect frame(Size size) => RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));

  static void clip(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(frame(size));
  }

  /// Cierra el recorte de [clip] y dibuja el borde de la cancha.
  static void paintBorder(Canvas canvas, Size size) {
    canvas.restore();
    canvas.drawRRect(
      frame(size),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = lines,
    );
  }

  /// Bola vista desde arriba (con sombra y brillo). [height] 0..1 la separa del
  /// piso (bola aérea); [mounted] la dibuja un poco más grande (montada).
  static void paintBall(Canvas canvas, Offset c, double radius, Color color,
      {double height = 0, bool mounted = false, double baseRadius = 0}) {
    final base = baseRadius == 0 ? radius : baseRadius;
    canvas.drawCircle(
      c + Offset(radius * 0.25 + height * radius * 1.2, radius * 0.35 + height * radius * 1.6),
      base,
      Paint()..color = Colors.black.withValues(alpha: 0.18 - height * 0.08),
    );
    canvas.drawCircle(c, radius, Paint()..color = color);
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color == jackColor ? const Color(0xFF9E9E9E) : Colors.black.withValues(alpha: 0.25),
    );
    canvas.drawCircle(c - Offset(radius * 0.35, radius * 0.35), radius * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.55));
  }

  static const jackColor = Color(0xFFFDFDFD);

  /// Atleta en silla de ruedas visto desde arriba, en su [box], mirando a la
  /// cancha, con la camiseta del color de sus bolas. [armAngle] en radianes
  /// (0.75 = brazo apoyado hacia adelante); [inHand] dibuja la bola en la mano.
  static void paintAthlete(Canvas canvas, double k,
      {required int box, required Color shirt, double armAngle = 0.75, Color? inHand}) {
    final c = Offset(1.55, box - 0.5);
    Offset p(Offset m) => Offset(m.dx * k, m.dy * k);
    RRect rr(double l, double t, double r, double b, double rad) =>
        RRect.fromLTRBR((c.dx + l) * k, (c.dy + t) * k, (c.dx + r) * k, (c.dy + b) * k, Radius.circular(rad * k));

    const frameColor = Color(0xFF455A64);
    const wheel = Color(0xFF263238);
    const skin = Color(0xFFE0AC86);

    final shadow = Paint()..color = Colors.black.withValues(alpha: 0.12);
    canvas.drawRRect(rr(-0.42, -0.42, 0.42, 0.46, 0.12).shift(Offset(k * 0.05, k * 0.06)), shadow);

    // Ruedas grandes (a los lados) y ruedas pequeñas delanteras.
    final wheelPaint = Paint()..color = wheel;
    canvas.drawRRect(rr(-0.38, -0.47, 0.22, -0.35, 0.05), wheelPaint);
    canvas.drawRRect(rr(-0.38, 0.35, 0.22, 0.47, 0.05), wheelPaint);
    canvas.drawCircle(p(c + const Offset(0.38, -0.25)), 0.06 * k, wheelPaint);
    canvas.drawCircle(p(c + const Offset(0.38, 0.25)), 0.06 * k, wheelPaint);

    // Silla: asiento y espaldar.
    canvas.drawRRect(rr(-0.36, -0.33, 0.3, 0.33, 0.08), Paint()..color = frameColor);
    canvas.drawRRect(rr(-0.42, -0.3, -0.3, 0.3, 0.05), Paint()..color = const Color(0xFF37474F));

    // Torso con la camiseta del color de sus bolas.
    canvas.drawOval(
      Rect.fromCenter(center: p(c + const Offset(-0.06, 0)), width: 0.34 * k, height: 0.5 * k),
      Paint()..color = shirt,
    );

    // Brazo izquierdo apoyado y brazo de lanzamiento.
    final armPaint = Paint()
      ..color = skin
      ..strokeWidth = 0.09 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p(c + const Offset(0.0, -0.2)), p(c + const Offset(0.22, -0.28)), armPaint);
    final shoulder = c + const Offset(0.0, 0.2);
    final hand = shoulder + Offset(math.cos(armAngle), math.sin(armAngle)) * 0.5;
    canvas.drawLine(p(shoulder), p(hand), armPaint);
    if (inHand != null) {
      canvas.drawCircle(p(hand), 0.16 * k, Paint()..color = inHand);
      canvas.drawCircle(
        p(hand),
        0.16 * k,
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
}
