/// Montaje de un ejercicio en la cancha: modalidad, cajón de lanzamiento,
/// color de las bolas, distancia del objetivo y reparto de los lanzamientos
/// entre la mano derecha y la izquierda (p. ej. 60-40).
///
/// Viaja "plano" en el JSON de la API (`modality`, `box`, `ballColor`,
/// `distance`, `rightHandPercent`).
library;

import 'package:get/get.dart';

import 'dart:math' as math;

class SectionSetup {
  /// individual | pares | equipos
  final String? modality;

  /// Cajón 1-6 (individual 3-4, pares 2-5, equipos 1-6).
  final int? box;

  /// roja | azul
  final String? ballColor;

  /// corta | media | larga
  final String? distance;

  /// % de lanzamientos con la mano derecha (el resto con la izquierda).
  final int? rightHandPercent;

  /// Distancia de trabajo en metros (0,5 a 12,5), además de corta/media/larga.
  final double? meters;

  /// Bola blanca en cm, en la cuadrícula de 50 cm: X a lo ancho (0–600, desde
  /// el cajón 1) y Y desde la línea de lanzamiento (0–1000).
  final int? jackX;
  final int? jackY;

  const SectionSetup(
      {this.modality, this.box, this.ballColor, this.distance, this.rightHandPercent, this.meters, this.jackX, this.jackY});

  static const courtWidthCm = 600;
  static const playLengthCm = 1000;

  bool get hasJack => jackX != null && jackY != null;

  /// Distancia lineal a la blanca (su coordenada desde la línea de lanzamiento), en m.
  double? get linearMeters => hasJack ? (jackY! / 10).round() / 10 : null;

  /// Distancia diagonal: el recorrido real desde el centro del cajón (o del
  /// centro de la cancha) hasta la blanca, en m. Igual que la API.
  double? get diagonalMeters {
    if (!hasJack) return null;
    final fromX = box != null && box! >= 1 && box! <= 6 ? (box! - 0.5) * 100 : courtWidthCm / 2;
    final dx = jackX! - fromX;
    final d = math.sqrt(dx * dx + jackY! * jackY!) / 100;
    return (d * 10).round() / 10;
  }

  static const empty = SectionSetup();

  /// Montaje por defecto del planificador: individual, bolas rojas, cajón 3.
  static const individualRed = SectionSetup(modality: 'individual', box: 3, ballColor: 'roja');

  static const modalities = ['individual', 'pares', 'equipos'];
  static const colors = ['roja', 'azul'];
  static const distances = ['corta', 'media', 'larga'];

  bool get isEmpty =>
      modality == null &&
      box == null &&
      ballColor == null &&
      distance == null &&
      rightHandPercent == null &&
      meters == null &&
      !hasJack;

  /// Cajones permitidos por modalidad (reglamento BISFed).
  static List<int> boxesFor(String? modality) => switch (modality) {
        'pares' => const [2, 3, 4, 5],
        'equipos' => const [1, 2, 3, 4, 5, 6],
        _ => const [3, 4],
      };

  /// Cajón habitual según modalidad y color (individual: roja 3, azul 4).
  static int defaultBox(String? modality, String? color) {
    final blue = color == 'azul';
    return switch (modality) {
      'pares' => blue ? 3 : 2,
      'equipos' => blue ? 2 : 1,
      _ => blue ? 4 : 3,
    };
  }

  /// Copia; los parámetros `clearX` dejan ese valor sin definir.
  SectionSetup copyWith({
    String? modality,
    int? box,
    String? ballColor,
    String? distance,
    int? rightHandPercent,
    double? meters,
    int? jackX,
    int? jackY,
    bool clearJack = false,
    bool clearMeters = false,
    bool clearBox = false,
    bool clearColor = false,
    bool clearDistance = false,
    bool clearHand = false,
    bool clearModality = false,
  }) =>
      SectionSetup(
        modality: clearModality ? null : (modality ?? this.modality),
        box: clearBox ? null : (box ?? this.box),
        ballColor: clearColor ? null : (ballColor ?? this.ballColor),
        distance: clearDistance ? null : (distance ?? this.distance),
        rightHandPercent: clearHand ? null : (rightHandPercent ?? this.rightHandPercent),
        meters: clearMeters ? null : (meters ?? this.meters),
        jackX: clearJack ? null : (jackX ?? this.jackX),
        jackY: clearJack ? null : (jackY ?? this.jackY),
      );

  /// Cambia la modalidad y ajusta el cajón si ya no es válido.
  SectionSetup withModality(String value) {
    final valid = boxesFor(value);
    final nextBox = box != null && valid.contains(box) ? box : defaultBox(value, ballColor);
    return SectionSetup(
      modality: value,
      box: nextBox,
      ballColor: ballColor,
      distance: distance,
      rightHandPercent: rightHandPercent,
      meters: meters,
      jackX: jackX,
      jackY: jackY,
    );
  }

  /// Lanzamientos con cada mano para [throws] (derecha, izquierda).
  (int, int) handSplit(int throws) {
    final right = ((throws * (rightHandPercent ?? 100)) / 100).round();
    return (right, throws - right);
  }

  factory SectionSetup.fromJson(Map<String, dynamic> j) {
    String? str(Object? v) {
      final s = v?.toString().trim().toLowerCase();
      return s == null || s.isEmpty ? null : s;
    }

    int? integer(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

    return SectionSetup(
      modality: str(j['modality']),
      box: integer(j['box']),
      ballColor: str(j['ballColor']),
      distance: str(j['distance']),
      rightHandPercent: integer(j['rightHandPercent']),
      meters: j['meters'] is num ? (j['meters'] as num).toDouble() : double.tryParse('${j['meters'] ?? ''}'),
      jackX: integer(j['jackX']),
      jackY: integer(j['jackY']),
    );
  }

  Map<String, dynamic> toJson() => {
        'modality': modality,
        'box': box,
        'ballColor': ballColor,
        'distance': distance,
        'rightHandPercent': rightHandPercent,
        'meters': meters,
        'jackX': jackX,
        'jackY': jackY,
      };

  /// "4,5 m" / "3 m".
  static String metersLabel(double m) {
    final s = m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1);
    return '${s.replaceAll('.', ',')} m';
  }

  /// "Media · 4,5 m", "4,5 m" o "Media".
  String? get distanceText {
    final parts = [
      if (distance != null) distanceLabel(distance),
      if (meters != null) metersLabel(meters!),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  // ── Textos ───────────────────────────────────────────────────────

  static String modalityLabel(String? m) => switch (m) {
        'pares' => 'sectionSetup.pares'.tr,
        'equipos' => 'menu.equipos'.tr,
        'individual' => 'comp.individual'.tr,
        _ => 'sectionSetup.sinModalidad'.tr,
      };

  static String colorLabel(String? c) => switch (c) {
        'azul' => 'bocciaCalibration.azul'.tr,
        'roja' => 'bocciaCalibration.roja'.tr,
        _ => 'sectionSetup.sinColor'.tr,
      };

  static String distanceLabel(String? d) => switch (d) {
        'corta' => 'eh.corta'.tr,
        'media' => 'eh.media'.tr,
        'larga' => 'eh.larga'.tr,
        _ => 'sectionSetup.sinDistancia'.tr,
      };

  /// Texto del reparto de manos: "Der 60 % · Izq 40 %".
  String? get handLabel {
    final r = rightHandPercent;
    if (r == null) return null;
    if (r == 100) return 'ss.soloDer'.tr;
    if (r == 0) return 'ss.soloIzq'.tr;
    return 'sectionSetup.derIzq'.trParams({'a': '$r', 'b': '${100 - r}'});
  }

  /// Resumen corto para listas: "Individual · Cajón 3 · Roja · Media · D60/I40".
  String summary() => [
        if (modality != null) modalityLabel(modality),
        if (box != null) 'sectionSetup.cajon'.trParams({'a': '$box'}),
        if (ballColor != null) colorLabel(ballColor),
        if (distanceText != null) distanceText!,
        if (hasJack) 'sw.blancaCap'.trParams({'a': metersLabel(linearMeters!), 'b': metersLabel(diagonalMeters!)}),
        if (rightHandPercent != null) 'ss.manosCorto'.trParams({'a': '$rightHandPercent', 'b': '${100 - rightHandPercent!}'}),
      ].join(' · ');

  @override
  bool operator ==(Object other) =>
      other is SectionSetup &&
      other.modality == modality &&
      other.box == box &&
      other.ballColor == ballColor &&
      other.distance == distance &&
      other.rightHandPercent == rightHandPercent &&
      other.meters == meters &&
      other.jackX == jackX &&
      other.jackY == jackY;

  @override
  int get hashCode => Object.hash(modality, box, ballColor, distance, rightHandPercent, meters, jackX, jackY);
}
