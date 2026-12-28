/// Mano con la que se hace una evaluación (fuerza, dirección o SAREMAS+).
///
/// * **Una mano**: todos los lanzamientos con la derecha o con la izquierda.
/// * **Ambas (simultánea)**: el atleta lanza dos veces en cada zona, primero
///   con la mano derecha y luego con la izquierda, así que hace el doble de
///   lanzamientos. Cada lanzamiento conserva el número de la zona y se
///   distingue por la mano.
/// * **Ambas, eligiendo** (solo SAREMAS+): la prueba no se duplica; antes de cada
///   lanzamiento el entrenador elige con qué mano se hace.
library;

import 'package:get/get.dart';

class EvaluationHandSetup {
  static const single = 'una';
  static const both = 'ambas';
  static const perThrow = 'elegir';
  static const right = 'derecha';
  static const left = 'izquierda';

  /// una | ambas | elegir
  final String mode;

  /// derecha | izquierda (solo con una mano; null en evaluaciones anteriores).
  final String? hand;

  const EvaluationHandSetup({this.mode = single, this.hand = right});

  static const rightOnly = EvaluationHandSetup(mode: single, hand: right);
  static const leftOnly = EvaluationHandSetup(mode: single, hand: left);
  static const bothHands = EvaluationHandSetup(mode: both, hand: null);
  static const bothPerThrow = EvaluationHandSetup(mode: perThrow, hand: null);

  /// Lo que guarda la API (`handMode`, `hand`). Sin datos = una mano sin especificar.
  factory EvaluationHandSetup.fromApi(Object? mode, Object? hand) {
    final m = mode?.toString().trim().toLowerCase();
    final h = hand?.toString().trim().toLowerCase();
    if (m == both) return bothHands;
    if (m == perThrow) return bothPerThrow;
    return EvaluationHandSetup(mode: single, hand: h == right || h == left ? h : null);
  }

  /// Simultánea: dos lanzamientos por zona, uno con cada mano.
  bool get isBoth => mode == both;

  /// La mano se elige antes de cada lanzamiento (no duplica la prueba).
  bool get choosesHand => mode == perThrow;

  /// Participan las dos manos, sea cual sea la modalidad.
  bool get usesBothHands => isBoth || choosesHand;

  /// Lanzamientos por zona: 2 con ambas manos.
  int get perZone => isBoth ? 2 : 1;

  /// Total de pasos de la prueba para [zones] zonas (36 → 72 con ambas).
  int totalSteps(int zones) => zones * perZone;

  /// Zona (índice 0..zones-1) del paso [step].
  int zoneOf(int step) => step ~/ perZone;

  /// Mano del paso [step] (null si se elige en cada lanzamiento): con ambas, derecha en los pares e izquierda en los impares.
  String? handOf(int step) => isBoth ? (step.isEven ? right : left) : hand;

  /// Paso que corresponde a una zona (índice) y una mano.
  int stepOf(int zoneIndex, String? throwHand) => isBoth ? zoneIndex * 2 + (throwHand == left ? 1 : 0) : zoneIndex;

  /// Para enviar al crear la evaluación.
  String get apiMode => mode;
  String? get apiHand => usesBothHands ? null : hand;

  String get label => isBoth
      ? 'eh.ambasSimultanea'.tr
      : choosesHand
          ? 'eh.ambas'.tr
          : handLabel(hand);

  static String handLabel(String? h) => switch (h) {
        right => 'eh.manoDerecha'.tr,
        left => 'eh.manoIzquierda'.tr,
        _ => 'eh.unaMano'.tr,
      };

  static String shortHand(String? h) => switch (h) {
        right => 'eh.derecha'.tr,
        left => 'eh.izquierda'.tr,
        _ => '—',
      };

  @override
  bool operator ==(Object other) => other is EvaluationHandSetup && other.mode == mode && other.hand == hand;

  @override
  int get hashCode => Object.hash(mode, hand);
}
