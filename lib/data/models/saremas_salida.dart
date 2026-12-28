import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Medidas de la cancha, en metros. `x` va a lo ancho (0-6, box 1 a la derecha)
/// e `y` a lo largo (0-12,5, los boxes ocupan los primeros 2,5).
const double kCourtWidthM = 6;
const double kCourtLengthM = 12.5;
const double kThrowLineM = 2.5;

/// Diámetro de una bola: 270 mm de circunferencia = 8,6 cm.
const double kBallDiameterM = 0.086;

/// Las 18 zonas de la prueba de control de fuerza: de 1,5 a 10 m desde la línea
/// de lanzamiento, cada medio metro.
const int kForceZones = 18;
double forceZoneMeters(int zone) => 1 + zone * 0.5;
double forceZoneY(int zone) => kThrowLineM + forceZoneMeters(zone);
int forceZoneAt(double y) => ((y - kThrowLineM - 1) / 0.5).round().clamp(1, kForceZones).toInt();

/// En individual la roja lanza desde el box 3 y la azul desde el 4.
int ownBox(String diagonal) => diagonal == 'Azul' ? 4 : 3;
int rivalBox(String diagonal) => diagonal == 'Azul' ? 3 : 4;

/// Punto desde el que lanza un box: centrado y cerca de la línea.
Offset boxPoint(int box) => Offset(kCourtWidthM - box + 0.5, 2.3);

/// Las dos esquinas del frente de un box, sobre la línea de lanzamiento.
(Offset, Offset) boxFront(int box) =>
    (Offset(kCourtWidthM - box, kThrowLineM), Offset(kCourtWidthM - box + 1, kThrowLineM));

/// Cono de tiro del rival: desde los bordes de la blanca hasta las dos esquinas
/// del frente de su box. Puntos en orden: borde, esquina, esquina, borde.
List<Offset> rivalCone(Offset white, String diagonal) {
  final (a, b) = boxFront(rivalBox(diagonal));
  Offset edge(Offset corner, double side) {
    final d = white - corner;
    return d.distance == 0 ? white : white + Offset(d.dy, -d.dx) / d.distance * (side * kBallDiameterM / 2);
  }

  return [edge(a, -1), a, b, edge(b, 1)];
}

/// Calificación de la salida según cómo quedaron las dos bolas:
///
/// * La bola de color debe quedar dentro del cono de tiro del rival: tapar más
///   de 2/3 de la blanca vista desde algún punto del frente de su box. Si no,
///   vale 0.
/// * Si bloquea, el puntaje depende de la distancia borde a borde:
///   ≤10 cm = 5, ≤20 = 4, ≤30 = 3, ≤40 = 2, ≤50 = 1, más = 0.
class SalidaResult {
  /// Distancia borde a borde en centímetros (redondeada a un decimal).
  final double gapCm;

  /// Lo máximo que tapa la bola de color a la blanca desde el frente del box
  /// del rival (0-1).
  final double cover;
  final int score;

  const SalidaResult._(this.gapCm, this.cover, this.score);

  static const double fullCover = 2 / 3;

  bool get blocks => cover > fullCover;

  factory SalidaResult.of({required Offset white, required Offset color, required String diagonal}) {
    final gap = math.max(0.0, (white - color).distance - kBallDiameterM) * 100;
    final gapCm = (gap * 10).round() / 10;
    final cover = _cover(_bestEye(white, color, diagonal), white, color);
    final byGap = gapCm > 50 ? 0 : 5 - math.max<int>(0, (gapCm / 10).ceil() - 1);
    return SalidaResult._(gapCm, cover, cover > fullCover ? byGap : 0);
  }

  /// Punto del frente del box rival desde el que las dos bolas quedan más
  /// alineadas: el corte de la recta que las une, o la esquina más cercana.
  static Offset _bestEye(Offset white, Offset color, String diagonal) {
    final (a, b) = boxFront(rivalBox(diagonal));
    final d = color - white;
    if (d.dy >= 0) return d.dx > 0 ? b : a;
    final x = white.dx + d.dx * (kThrowLineM - white.dy) / d.dy;
    return Offset(x.clamp(a.dx, b.dx).toDouble(), kThrowLineM);
  }

  static double _cover(Offset eye, Offset white, Offset color) {
    final w = white - eye, c = color - eye;
    // Detrás de la blanca no tapa nada.
    if (c.distance >= w.distance) return 0;
    const r = kBallDiameterM / 2;
    final hw = math.asin(math.min(1.0, r / w.distance));
    final hc = math.asin(math.min(1.0, r / c.distance));
    final off = (c.direction - w.direction).abs();
    return ((math.min(hw, off + hc) - math.max(-hw, off - hc)) / (2 * hw)).clamp(0.0, 1.0);
  }

  /// Dos bolas no pueden ocupar el mismo sitio: si se tocan en la pantalla, la
  /// de color se deja pegada a la blanca.
  static Offset separate(Offset white, Offset color) {
    final d = color - white;
    if (d.distance >= kBallDiameterM) return color;
    final dir = d.distance == 0 ? const Offset(0, -1) : d / d.distance;
    return white + dir * kBallDiameterM;
  }
}
