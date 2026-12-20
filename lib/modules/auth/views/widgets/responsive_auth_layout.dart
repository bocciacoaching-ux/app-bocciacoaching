import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_dimens.dart';
import '../../../../shared/brand/brand_art.dart';

/// Marco de las pantallas de ingreso, registro y recuperar contraseña.
///
/// El fondo es el logo de la marca en grande ([BrandArtBackground]): en el celular
/// y la tablet ocupa el encabezado, y en escritorio el panel izquierdo. Con
/// [expandedArt] (crear cuenta) el logo gira y crece; al volver al ingreso regresa.
class ResponsiveAuthLayout extends StatelessWidget {
  final Widget logo;
  final Widget content;
  final double mobileHeaderHeight;
  final Widget? mobileHeaderExtra;
  final Animation<double>? fadeIn;
  final Animation<Offset>? slideUp;

  /// true en "Crear cuenta": el logo del fondo gira y crece.
  final bool expandedArt;

  const ResponsiveAuthLayout({
    super.key,
    required this.logo,
    required this.content,
    this.mobileHeaderHeight = 220,
    this.mobileHeaderExtra,
    this.fadeIn,
    this.slideUp,
    this.expandedArt = false,
  });

  @override
  Widget build(BuildContext context) {
    // Mitad y mitad solo en escritorio; en iPad (también horizontal) y móvil,
    // el diseño vertical con el logo arriba y el formulario abajo.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 1200;

    if (isDesktop) {
      return _buildDesktopLayout(context);
    } else {
      return _buildMobileLayout(context);
    }
  }

  Widget _art(BrandArtLayout layout) => BrandArtBackground(layout: layout, expanded: expandedArt);

  Widget _buildDesktopLayout(BuildContext context) {
    Widget innerContent = content;
    if (fadeIn != null && slideUp != null) {
      innerContent = FadeTransition(
        opacity: fadeIn!,
        child: SlideTransition(
          position: slideUp!,
          child: content,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Row(
        children: [
          // Panel izquierdo: el logo grande de la marca y el isologo.
          Expanded(
            flex: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _art(BrandArtLayout.panel),
                Positioned(
                  left: AppSpace.s48,
                  top: AppSpace.s48,
                  child: SvgPicture.asset(
                    'assets/images/isologo-h-crema.svg',
                    semanticsLabel: 'Boccia Coaching',
                    height: 72,
                    fit: BoxFit.contain,
                  ),
                ),
                const Positioned(
                  left: AppSpace.s48,
                  right: AppSpace.s48,
                  bottom: AppSpace.s48,
                  child: Text(
                    'Planea, entrena y evalúa a tu equipo de boccia.',
                    style: TextStyle(
                      color: BrandArtColors.cream,
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Panel derecho: el formulario.
          Expanded(
            flex: 1,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s48, vertical: AppSpace.s48),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: innerContent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final headerHeight = mobileHeaderHeight + topPadding;

    Widget innerContent = ClipPath(
      // Borde superior con la curva suave del diseño (en vez de esquinas rectas).
      clipper: const _CurvedTopClipper(),
      child: Container(
        width: double.infinity,
        color: AppColors.surface,
        padding: const EdgeInsets.only(top: _CurvedTopClipper.depth),
        // En iPad el formulario no se estira: ancho de lectura, centrado.
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: content,
          ),
        ),
      ),
    );

    if (fadeIn != null && slideUp != null) {
      innerContent = FadeTransition(
        opacity: fadeIn!,
        child: SlideTransition(
          position: slideUp!,
          child: innerContent,
        ),
      );
    }

    return Scaffold(
      backgroundColor: BrandArtColors.dark,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // El arte llega un poco por debajo del encabezado para que se vea detrás de la curva.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: headerHeight + _CurvedTopClipper.depth * 2,
            child: _art(BrandArtLayout.header),
          ),
          Column(
            children: [
              SizedBox(
                height: headerHeight,
                child: Stack(
                  children: [
                    if (mobileHeaderExtra != null) mobileHeaderExtra!,
                    // El isologo abajo a la izquierda; el logo grande queda a la derecha.
                    Positioned(
                      left: AppSpace.s24,
                      right: AppSpace.s24,
                      bottom: AppSpace.s16,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          height: 56,
                          child: FittedBox(fit: BoxFit.contain, alignment: Alignment.centerLeft, child: logo),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: innerContent),
            ],
          ),
        ],
      ),
    );
  }
}

/// Recorta el borde superior del formulario con una curva suave.
class _CurvedTopClipper extends CustomClipper<Path> {
  const _CurvedTopClipper();

  /// Alto de la curva.
  static const double depth = 22;

  @override
  Path getClip(Size size) {
    final w = size.width;
    return Path()
      ..moveTo(0, depth * 0.9)
      ..cubicTo(w * 0.32, -depth * 0.4, w * 0.62, depth * 1.4, w, depth * 0.15)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_CurvedTopClipper oldClipper) => false;
}
