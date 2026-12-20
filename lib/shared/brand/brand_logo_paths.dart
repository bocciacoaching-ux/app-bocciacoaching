import 'dart:ui';

/// Las dos piezas del isotipo de Boccia Coaching (`assets/images/isotipo-azul.svg`),
/// en su espacio original de 98 × 83. Se dibujan con [Canvas] para animarlas por separado.
/// Generado desde el SVG: si cambia el logo, hay que regenerarlo.
abstract final class BrandLogoPaths {
  static const Size size = Size(98, 83);

  /// Centro visual del isotipo (para girar y escalar alrededor de él).
  static const Offset center = Offset(49, 41.5);

  /// Pieza izquierda (la mayor).
  static final Path pieceA = Path()
      ..moveTo(37.41, 50.09)
      ..lineTo(37.41, 50.09)
      ..cubicTo(37.41, 50.09, 33.51, 48.78, 33.51, 48.78)
      ..lineTo(29.09, 47.30)
      ..lineTo(34.03, 46.54)
      ..lineTo(34.44, 44.79)
      ..lineTo(34.44, 44.79)
      ..cubicTo(34.44, 44.79, 40.94, 16.88, 40.94, 16.88)
      ..lineTo(11.59, 18.35)
      ..cubicTo(0.06, 31.53, -5.58, 48.41, 7.67, 55.05)
      ..cubicTo(25.35, 63.91, 34.49, 80.01, 48.49, 82.61)
      ..lineTo(64.58, 59.18)
      ..lineTo(37.41, 50.09)
      ..close();

  /// Pieza derecha (la curva con la punta).
  static final Path pieceB = Path()
      ..moveTo(34.19, 2.14)
      ..cubicTo(29.06, 3.85, 23.75, 7.09, 18.88, 11.19)
      ..cubicTo(28.20, 7.58, 38.25, 7.66, 47.21, 10.91)
      ..lineTo(38.64, 45.92)
      ..lineTo(72.94, 56.96)
      ..cubicTo(70.81, 67.29, 64.67, 76.74, 55.22, 82.79)
      ..cubicTo(56.92, 82.58, 58.69, 82.19, 60.57, 81.57)
      ..cubicTo(82.50, 74.29, 94.38, 50.60, 87.09, 28.67)
      ..cubicTo(79.81, 6.73, 56.12, -5.14, 34.19, 2.14)
      ..close()
      ..moveTo(71.13, 33.87)
      ..lineTo(71.03, 34.18)
      ..lineTo(71.03, 34.18)
      ..cubicTo(71.88, 36.36, 72.54, 38.59, 72.99, 40.83)
      ..cubicTo(72.99, 40.85, 72.99, 40.86, 72.99, 40.88)
      ..cubicTo(73.14, 41.60, 73.26, 42.33, 73.37, 43.06)
      ..cubicTo(73.37, 43.08, 73.37, 43.10, 73.37, 43.12)
      ..cubicTo(73.47, 43.83, 73.55, 44.54, 73.61, 45.24)
      ..cubicTo(73.61, 45.34, 73.63, 45.44, 73.63, 45.54)
      ..cubicTo(73.68, 46.20, 73.72, 46.87, 73.75, 47.53)
      ..cubicTo(73.75, 47.57, 73.75, 47.61, 73.75, 47.65)
      ..cubicTo(73.77, 48.32, 73.77, 49.00, 73.75, 49.67)
      ..cubicTo(73.75, 49.82, 73.75, 49.97, 73.74, 50.12)
      ..cubicTo(73.72, 50.79, 73.69, 51.46, 73.63, 52.13)
      ..lineTo(64.39, 35.60)
      ..lineTo(59.26, 34.38)
      ..lineTo(57.27, 33.98)
      ..lineTo(55.28, 33.58)
      ..lineTo(62.06, 31.64)
      ..lineTo(60.91, 29.40)
      ..lineTo(51.67, 12.84)
      ..cubicTo(52.53, 13.28, 53.38, 13.75, 54.22, 14.25)
      ..cubicTo(55.89, 15.25, 57.49, 16.38, 59.01, 17.62)
      ..cubicTo(62.05, 20.11, 64.76, 23.08, 67.03, 26.50)
      ..cubicTo(67.60, 27.35, 68.13, 28.24, 68.64, 29.15)
      ..cubicTo(68.78, 29.40, 68.91, 29.64, 69.04, 29.89)
      ..cubicTo(69.12, 30.05, 69.21, 30.21, 69.29, 30.37)
      ..lineTo(72.05, 31.03)
      ..lineTo(77.35, 32.10)
      ..lineTo(71.11, 33.89)
      ..close();
}
