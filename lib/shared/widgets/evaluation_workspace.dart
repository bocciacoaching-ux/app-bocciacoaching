import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Disposición de las pantallas de evaluación (fuerza, dirección y SAREMAS+)
/// según el ancho disponible:
///
/// - **Celular** (< 720): todo en una columna; estadísticas en el panel lateral.
/// - **Tablet** (≥ 720): diana / animaciones a la izquierda y la calificación
///   (causas, observación y botones) a la derecha; estadísticas en el panel lateral.
/// - **Computador / tablet horizontal** (≥ [statsBreakpoint]): además, las
///   estadísticas en vivo quedan fijas a la derecha.
class EvaluationWorkspace extends StatelessWidget {
  /// Desde este ancho las estadísticas van fijas a la derecha.
  static const double statsBreakpoint = 1100;
  static const double statsWidth = 390;

  /// Ancho del área principal desde el que se usan dos columnas.
  static const double twoColumnBreakpoint = 720;

  /// Ancho máximo del contenido principal (en pantallas muy grandes se centra).
  static const double maxMainWidth = 1180;

  /// `true` si con este ancho de pantalla las estadísticas van fijas al lado
  /// (entonces no hace falta el panel lateral ni su botón).
  static bool showsStatsPanel(BuildContext context) => MediaQuery.sizeOf(context).width >= statsBreakpoint;

  /// Progreso 0..1 (barra superior). null = sin barra.
  final double? progress;
  final Color progressColor;

  /// Va arriba, a todo el ancho del área principal (mano, componente…).
  final Widget? banner;

  /// Diana o animaciones; recibe el ancho disponible para dimensionarse.
  final Widget Function(double width) lead;

  /// Calificación: causas, observación, botones…
  final List<Widget> controls;

  /// Estadísticas en vivo (fijas a la derecha en pantallas anchas).
  final Widget stats;

  /// Proporción izquierda / derecha en dos columnas.
  final int leadFlex;
  final int controlsFlex;

  EvaluationWorkspace({
    super.key,
    this.progress,
    Color? progressColor,
    this.banner,
    required this.lead,
    required this.controls,
    required this.stats,
    this.leadFlex = 11,
    this.controlsFlex = 9,
  }) : progressColor = progressColor ?? AppColors.primary;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return LayoutBuilder(builder: (context, c) {
      final showStats = showsStatsPanel(context);
      final mainWidth = c.maxWidth - (showStats ? statsWidth + 1 : 0);
      final twoCols = mainWidth >= twoColumnBreakpoint;
      final hPad = twoCols ? 24.0 : 16.0;

      final content = twoCols
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: leadFlex,
                  child: LayoutBuilder(builder: (context, k) => lead(k.maxWidth)),
                ),
                const SizedBox(width: AppSpace.s24),
                Expanded(
                  flex: controlsFlex,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: controls),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(builder: (context, k) => lead(k.maxWidth)),
                const SizedBox(height: AppSpace.s20),
                ...controls,
              ],
            );

      final main = Column(children: [
        if (progress != null)
          LinearProgressIndicator(
            value: progress!.clamp(0.0, 1.0),
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            minHeight: 5,
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(hPad, AppSpace.s16, hPad, AppSpace.s16 + bottom),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxMainWidth),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (banner != null) ...[banner!, SizedBox(height: twoCols ? 18 : 12)],
                  content,
                ]),
              ),
            ),
          ),
        ),
      ]);

      if (!showStats) return main;
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: main),
        VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
        SizedBox(width: statsWidth, child: stats),
      ]);
    });
  }
}
