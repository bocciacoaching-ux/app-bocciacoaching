import 'package:get/get.dart';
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
            flex: 11,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _art(BrandArtLayout.panel),
                // Mismo lugar y tamaño que en la introducción.
                Positioned(
                  left: 48,
                  top: 40,
                  child: SvgPicture.asset(
                    'assets/images/isologo-h-crema.svg',
                    semanticsLabel: 'Boccia Coaching',
                    height: 40,
                    fit: BoxFit.contain,
                  ),
                ),
                Positioned(
                  left: AppSpace.s48,
                  right: AppSpace.s48,
                  bottom: AppSpace.s48,
                  child: Text(
                    'responsiveAuthLayout.planeaEntrenaEvaluaTu'.tr,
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
            flex: 9,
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
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final hPad = isTablet ? 40.0 : 24.0;

    // Hoja blanca con las esquinas de arriba redondeadas, igual que en la introducción.
    Widget innerContent = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: const EdgeInsets.only(top: AppSpace.s8),
      // En iPad el formulario no se estira: ancho de lectura, centrado.
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: content,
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
      backgroundColor: AppColors.headerGradientTop,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // El arte se extiende por debajo de las esquinas redondeadas de la hoja.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: headerHeight + 28,
            child: _art(BrandArtLayout.header),
          ),
          Column(
            children: [
              SizedBox(
                height: headerHeight,
                child: Stack(
                  children: [
                    if (mobileHeaderExtra != null) mobileHeaderExtra!,
                    // Cabecera como la de la introducción: isologo crema arriba a la izquierda
                    // (después del botón de volver, si lo hay).
                    Positioned(
                      left: hPad + (mobileHeaderExtra != null ? 44 : 0),
                      top: topPadding + AppSpace.s16,
                      height: 40,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          height: 30,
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
