import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'brand_art.dart';

/// Pantalla de inicio de marca: las dos piezas del isotipo llegan girando y se
/// unen, y aparece "Boccia Coaching". Dura [duration]; luego se queda quieta.
/// Con "reducir movimiento" se muestra el logo completo de una vez.
class BrandSplash extends StatefulWidget {
  final Duration duration;
  const BrandSplash({super.key, this.duration = const Duration(milliseconds: 1700)});

  @override
  State<BrandSplash> createState() => _BrandSplashState();
}

class _BrandSplashState extends State<BrandSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    const iconW = 64.0;
    return Semantics(
      label: 'Boccia Coaching',
      child: ColoredBox(
        color: BrandArtColors.deep,
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final join = Curves.easeOutCubic.transform(_seg(t, 0.05, 0.58));
              final word = Curves.easeInOutCubic.transform(_seg(t, 0.55, 0.92));
              return Row(mainAxisSize: MainAxisSize.min, children: [
                Opacity(
                  opacity: _seg(t, 0, 0.2),
                  child: CustomPaint(
                    size: const Size(iconW, iconW * 83 / 98),
                    painter: _AssemblePainter(join),
                  ),
                ),
                SizedBox(width: 10 * word),
                ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: word,
                    child: SvgPicture.asset('assets/images/wordmark-crema.svg', height: iconW * 83 / 98),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// Las piezas llegan desde lados opuestos girando y terminan unidas.
class _AssemblePainter extends CustomPainter {
  final double t;
  const _AssemblePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = BrandArtColors.cream;
    final w = size.width;
    final spin = (1 - t) * 140 * math.pi / 180;
    paintBrandLogo(
      canvas,
      center: size.center(Offset.zero),
      width: w,
      paintA: paint,
      paintB: paint,
      offsetA: Offset(-1.3 * w, 1.0 * w) * (1 - t),
      offsetB: Offset(1.3 * w, -1.0 * w) * (1 - t),
      angleA: -spin,
      angleB: spin,
    );
  }

  @override
  bool shouldRepaint(_AssemblePainter old) => old.t != t;
}
