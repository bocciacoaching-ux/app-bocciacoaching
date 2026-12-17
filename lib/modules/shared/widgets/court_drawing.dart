import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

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
          style: TextStyle(fontFamily: AppType.fontFamily, 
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
            style: TextStyle(fontFamily: AppType.fontFamily, color: lines, fontSize: (k * 0.26).clamp(8.0, 10.5), fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset((line + m) * k - tp.width / 2, size.height - tp.height - 2));
      }
    }
  }

  static RRect frame(Size size) => RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.md));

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

  static const coneColor = Color(0xFFF57C00);
  static const obstacleColor = Color(0xFF546E7A);
  static const zoneColor = Color(0xFF2E7D32);
  static const forbiddenColor = Color(0xFFC62828);
  static const arrowColor = Color(0xFF2F5E7E);
  static const textColor = Color(0xFF1F2A33);
  static const measureColor = Color(0xFF6A1B9A);
  static const tapeColor = Color(0xFFE0A100);
  static const landColor = Color(0xFF37474F);

  /// Marca de pique de una bola aérea: una cruz pequeña dentro de un círculo.
  static void paintLanding(Canvas canvas, double k, Offset at, {Color color = landColor, double opacity = 1}) {
    final c = at * k;
    final r = math.max(0.16 * k, 6.0);
    final p = Paint()
      ..color = color.withValues(alpha: 0.75 * opacity)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, r, p);
    final x = r * 0.55;
    canvas.drawLine(c - Offset(x, x), c + Offset(x, x), p);
    canvas.drawLine(c - Offset(x, -x), c + Offset(x, -x), p);
  }

  static void _dashedCircle(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final dash = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), dash);
      }
    }
  }

  static void _text(Canvas canvas, String text, Offset center, Color color, double size, {bool boxed = false}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: AppType.fontFamily, color: color, fontSize: size, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: 160);
    final o = center - Offset(tp.width / 2, tp.height / 2);
    if (boxed) {
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(o.dx - 6, o.dy - 3, tp.width + 12, tp.height + 6), const Radius.circular(AppRadius.sm));
      canvas.drawRRect(r, Paint()..color = Colors.white.withValues(alpha: 0.9));
      canvas.drawRRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.4));
    }
    tp.paint(canvas, o);
  }

  /// Elemento de la jugada: 'cono' en [at], 'obstaculo', 'flecha', 'medida' o 'linea' de [at] a [end], 'zona' o
  /// 'prohibida' de radio [radius] (m) o 'texto' ([label] en [at]). [label] en las demás se
  /// escribe al lado.
  static void paintElement(Canvas canvas, double k, String type, Offset at,
      {Offset? end, double radius = 0.6, bool selected = false, String? label}) {
    final c = at * k;
    final fs = (k * 0.27).clamp(8.0, 11.5).toDouble();
    switch (type) {
      case 'texto':
        _text(canvas, (label ?? '').isEmpty ? 'Texto' : label!, c, textColor, fs + 1, boxed: true);
      case 'flecha':
        final e = (end ?? at + const Offset(1, 0)) * k;
        final d = e - c;
        if (d.distance > 2) {
          final u = d / d.distance;
          final n = Offset(-u.dy, u.dx);
          final paint = Paint()
            ..color = arrowColor
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round;
          final body = e - u * 10;
          for (var t = 0.0; t < (body - c).distance; t += 12) {
            final a = c + u * t;
            final b = c + u * math.min(t + 7, (body - c).distance);
            canvas.drawLine(a, b, paint);
          }
          canvas.drawPath(
              Path()
                ..moveTo(e.dx, e.dy)
                ..lineTo((e - u * 13 + n * 7).dx, (e - u * 13 + n * 7).dy)
                ..lineTo((e - u * 13 - n * 7).dx, (e - u * 13 - n * 7).dy)
                ..close(),
              Paint()..color = arrowColor);
          if ((label ?? '').isNotEmpty) _text(canvas, label!, (c + e) / 2 - n * 12, arrowColor, fs);
        }
      case 'prohibida':
        final r = radius * k;
        canvas.drawCircle(c, r, Paint()..color = forbiddenColor.withValues(alpha: 0.10));
        _dashedCircle(canvas, c, r, forbiddenColor);
        final x = math.min(r * 0.35, 9.0);
        final xp = Paint()
          ..color = forbiddenColor.withValues(alpha: 0.55)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(c - Offset(x, x), c + Offset(x, x), xp);
        canvas.drawLine(c - Offset(x, -x), c + Offset(x, -x), xp);
        if ((label ?? '').isNotEmpty) _text(canvas, label!, c - Offset(0, r + fs), forbiddenColor, fs);
      case 'obstaculo':
        final e = (end ?? at + const Offset(0, 1)) * k;
        canvas.drawLine(c + const Offset(1.5, 2), e + const Offset(1.5, 2), Paint()
          ..color = Colors.black.withValues(alpha: 0.15)
          ..strokeWidth = math.max(0.14 * k, 5)
          ..strokeCap = StrokeCap.round);
        canvas.drawLine(c, e, Paint()
          ..color = obstacleColor
          ..strokeWidth = math.max(0.14 * k, 5)
          ..strokeCap = StrokeCap.round);
        if ((label ?? '').isNotEmpty) _text(canvas, label!, (c.dy < e.dy ? c : e) - Offset(0, fs + 4), obstacleColor, fs);
      case 'medida':
        // Regla: línea con topes en las puntas y la distancia en el medio.
        final e = (end ?? at + const Offset(1, 0)) * k;
        final d = e - c;
        if (d.distance > 2) {
          final u = d / d.distance;
          final n = Offset(-u.dy, u.dx);
          final p = Paint()
            ..color = measureColor
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(c, e, p);
          for (final q in [c, e]) {
            canvas.drawLine(q - n * 6, q + n * 6, p);
          }
          _text(canvas, (label ?? '').isEmpty ? 'Medida' : label!, (c + e) / 2 - n * (fs + 2), measureColor, fs,
              boxed: true);
        }
      case 'linea':
        // Cinta en el piso: línea gruesa punteada, con su nombre al lado.
        final e = (end ?? at + const Offset(1, 0)) * k;
        final d = e - c;
        if (d.distance > 2) {
          final u = d / d.distance;
          final n = Offset(-u.dy, u.dx);
          final p = Paint()
            ..color = tapeColor
            ..strokeWidth = math.max(0.06 * k, 3)
            ..strokeCap = StrokeCap.butt;
          for (var t = 0.0; t < d.distance; t += 14) {
            canvas.drawLine(c + u * t, c + u * math.min(t + 9, d.distance), p);
          }
          if ((label ?? '').isNotEmpty) _text(canvas, label!, (c + e) / 2 + n * (fs + 2), tapeColor.withValues(alpha: 1), fs);
        }
      case 'zona':
        final r = radius * k;
        canvas.drawCircle(c, r, Paint()..color = zoneColor.withValues(alpha: 0.10));
        _dashedCircle(canvas, c, r, zoneColor);
        if ((label ?? '').isNotEmpty) _text(canvas, label!, c - Offset(0, r + fs), zoneColor, fs);
      default:
        final r = math.max(0.17 * k, 6.0);
        final tri = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.9, c.dy + r * 0.7)
          ..lineTo(c.dx - r * 0.9, c.dy + r * 0.7)
          ..close();
        canvas.drawPath(tri.shift(const Offset(1.5, 2)), Paint()..color = Colors.black.withValues(alpha: 0.15));
        canvas.drawPath(tri, Paint()..color = coneColor);
        canvas.drawRect(Rect.fromLTWH(c.dx - r * 0.45, c.dy - r * 0.05, r * 0.9, r * 0.22),
            Paint()..color = Colors.white.withValues(alpha: 0.85));
        if ((label ?? '').isNotEmpty) _text(canvas, label!, c + Offset(0, r + fs * 0.6), coneColor, fs);
    }
    if (selected) {
      canvas.drawCircle(c, (type == 'zona' || type == 'prohibida' ? radius * k : math.max(0.25 * k, 9)) + 5, Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5);
    }
  }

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
