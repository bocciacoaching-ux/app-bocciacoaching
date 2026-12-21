import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

import 'brand_logo_paths.dart';

/// Colores de la marca para el arte del logo (fijos: no cambian con el tema).
abstract final class BrandArtColors {
  static const dark = Color(0xFF1F3A4C);
  static const deep = Color(0xFF2F536A);
  static const mid = Color(0xFF3F6F8D);
  static const brand = Color(0xFF477D9E);
  static const light = Color(0xFF7FB0CC);
  static const teal = Color(0xFFA9D9DB);
  static const cream = Color(0xFFF2F7ED);
}

/// Dibuja el isotipo (dos piezas) centrado en [center], con el ancho [width],
/// girado [angle] radianes. Cada pieza puede llevar su propio desplazamiento y giro
/// (para armar el logo) y su propia pintura.
void paintBrandLogo(
  Canvas canvas, {
  required Offset center,
  required double width,
  double angle = 0,
  required Paint paintA,
  required Paint paintB,
  Offset offsetA = Offset.zero,
  Offset offsetB = Offset.zero,
  double angleA = 0,
  double angleB = 0,
}) {
  final scale = width / BrandLogoPaths.size.width;
  void piece(Path path, Paint paint, Offset offset, double extra) {
    canvas.save();
    canvas.translate(center.dx + offset.dx, center.dy + offset.dy);
    canvas.rotate(angle + extra);
    canvas.scale(scale);
    canvas.translate(-BrandLogoPaths.center.dx, -BrandLogoPaths.center.dy);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  piece(BrandLogoPaths.pieceA, paintA, offsetA, angleA);
  piece(BrandLogoPaths.pieceB, paintB, offsetB, angleB);
}

/// Dónde va el arte.
enum BrandArtLayout {
  /// Encabezado del celular o tablet: el logo grande a la derecha.
  header,

  /// Panel izquierdo de escritorio: el logo grande llena el panel.
  panel,
}

/// Fondo de las pantallas de ingreso: el isotipo grande con dos copias detrás
/// (como capas de olas) que se mueven despacio. Con [expanded] (crear cuenta)
/// el logo gira y crece un poco. Si se acaba de ver la pantalla de inicio
/// ([BrandIntro.pending]), el logo crece desde el centro.
///
/// Respeta "reducir movimiento" del sistema: se dibuja quieto.
class BrandArtBackground extends StatefulWidget {
  final BrandArtLayout layout;
  final bool expanded;

  const BrandArtBackground({super.key, this.layout = BrandArtLayout.header, this.expanded = false});

  @override
  State<BrandArtBackground> createState() => _BrandArtBackgroundState();
}

/// La pantalla de inicio la activa justo antes de ir al ingreso: el primer
/// fondo que se dibuje hace la entrada del logo.
abstract final class BrandIntro {
  static bool pending = false;

  /// Cómo quedó el logo en la última pantalla (0 = ingresar, 1 = crear cuenta).
  static double lastExpand = 0;
}

class _BrandArtBackgroundState extends State<BrandArtBackground> with TickerProviderStateMixin {
  // Movimiento lento y continuo (un ciclo de 24 s).
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    if (BrandIntro.pending) {
      BrandIntro.pending = false;
      _intro.forward();
    } else {
      _intro.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _drift.stop();
      _intro.value = 1;
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          // Al abrir "Crear cuenta" el logo gira y crece; al volver, regresa.
          // Empieza donde quedó la pantalla anterior: al pasar de ingresar a crear
          // cuenta (o volver) el logo se transforma en vez de saltar.
          tween: Tween(begin: BrandIntro.lastExpand, end: widget.expanded ? 1.0 : 0.0),
          onEnd: () => BrandIntro.lastExpand = widget.expanded ? 1 : 0,
          duration: _reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
          curve: Curves.easeInOutCubic,
          builder: (context, expand, _) => AnimatedBuilder(
            animation: Listenable.merge([_drift, _intro]),
            builder: (context, _) => CustomPaint(
              size: Size.infinite,
              painter: BrandArtPainter(
                // Mismo degradado que la introducción (onboarding), también en modo oscuro.
                top: AppColors.headerGradientTop,
                bottom: AppColors.headerGradientBottom,
                layout: widget.layout,
                clock: _drift.value * 24,
                expand: expand,
                intro: Curves.easeOutCubic.transform(_intro.value),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pinta el fondo oscuro, las dos copias del logo y el logo principal.
class BrandArtPainter extends CustomPainter {
  final BrandArtLayout layout;

  /// Segundos del movimiento lento (0–24).
  final double clock;

  /// 0 = ingresar, 1 = crear cuenta.
  final double expand;

  /// 0 = logo pequeño en el centro, 1 = en su lugar.
  final double intro;

  /// Degradado de fondo (arriba → abajo), el de la introducción.
  final Color top;
  final Color bottom;

  const BrandArtPainter({
    required this.layout,
    required this.clock,
    required this.expand,
    required this.intro,
    this.top = BrandArtColors.deep,
    this.bottom = BrandArtColors.brand,
  });

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Offset.zero & size),
    );

    // Movimiento lento (ciclo de 24 s, sin saltos al reiniciar).
    final phase = clock / 24 * 2 * math.pi;
    final drift = math.sin(phase * 2) * 3 * math.pi / 180;
    final sway = math.sin(phase) * 5;

    final header = layout == BrandArtLayout.header;
    // Ancho del logo y su posición final.
    final logoW = header ? math.min(w * 0.62, h * 0.95) : math.min(w * 0.62, h * 0.78);
    final target = header
        ? Offset(w - logoW * 0.24 + sway, h * _lerp(0.46, 0.40, expand))
        : Offset(w * 0.66 + sway, h * _lerp(0.42, 0.40, expand));
    final start = Offset(w / 2, h / 2);
    final width = _lerp(logoW * 0.25, logoW * _lerp(1, 1.16, expand), intro);
    final center = Offset.lerp(start, target, intro)!;
    final angle = _lerp(0, (-14 * math.pi / 180) + drift - expand * 22 * math.pi / 180, intro);

    // Copias detrás, más grandes y desplazadas, como capas de olas.
    final echo = intro.clamp(0.0, 1.0);
    if (echo > 0) {
      for (final (k, dx, dy, extra, color, alpha) in [
        // Copias en blanco muy suave, como los velos de las fotos de la introducción.
        (1.9, -0.16, 0.29, 12.0, Colors.white, 0.05),
        (1.4, -0.08, 0.16, 6.0, Colors.white, 0.08),
      ]) {
        final p = Paint()..color = color.withValues(alpha: alpha * echo);
        paintBrandLogo(
          canvas,
          center: center + Offset(dx * logoW, dy * logoW),
          width: width * k,
          angle: angle + extra * math.pi / 180 * intro,
          paintA: p,
          paintB: p,
        );
      }
    }

    final bounds = Rect.fromCenter(center: center, width: width, height: width * 83 / 98);
    final paintA = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [BrandArtColors.light.withValues(alpha: 0.55), BrandArtColors.teal.withValues(alpha: 0.8)],
      ).createShader(bounds);
    // Mientras entra, el logo se ve crema (como en la pantalla de inicio) y pasa a los azules.
    final cream = Paint()..color = BrandArtColors.cream.withValues(alpha: 1 - intro);
    final paintB = Paint()..color = Color.lerp(BrandArtColors.cream, BrandArtColors.cream.withValues(alpha: 0.22), intro)!;
    paintBrandLogo(canvas, center: center, width: width, angle: angle, paintA: paintA, paintB: paintB);
    if (intro < 1) paintBrandLogo(canvas, center: center, width: width, angle: angle, paintA: cream, paintB: cream);
  }

  @override
  bool shouldRepaint(BrandArtPainter old) =>
      old.clock != clock ||
      old.expand != expand ||
      old.intro != intro ||
      old.layout != layout ||
      old.top != top ||
      old.bottom != bottom;
}
