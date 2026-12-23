/// Resultados de las evaluaciones terminadas del atleta autenticado
/// (`GET /api/v1/me/evaluations`).
library;

import 'package:get/get.dart';

import 'evaluation_hands.dart';

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// Tipo de evaluación.
enum MyEvalKind {
  fuerza,
  direccion,
  saremas;

  /// Nombre corto y título en el idioma de la app.
  String get short => switch (this) {
        MyEvalKind.fuerza => 'tablero.fuerza'.tr,
        MyEvalKind.direccion => 'tablero.direccion'.tr,
        MyEvalKind.saremas => 'SAREMAS+',
      };
  String get title => switch (this) {
        MyEvalKind.fuerza => 'ev.tituloFuerza'.tr,
        MyEvalKind.direccion => 'ev.tituloDireccion'.tr,
        MyEvalKind.saremas => 'ev.tituloSaremas'.tr,
      };
}

/// Datos comunes de cualquier resultado.
abstract class MyEvaluationResult {
  String get evaluationId;
  DateTime? get date;
  String get description;
  String get coachName;
  MyEvalKind get kind;

  /// Valor principal para comparar (efectividad % o promedio SAREMAS+ en %).
  double get headline;

  /// Mano de la evaluación: una (derecha / izquierda) o ambas (simultánea).
  EvaluationHandSetup get handSetup;

  /// Resultado con cada mano (con ambas manos trae derecha e izquierda).
  List<MyHandResult> get hands;
}

/// Resultado de una evaluación con una mano.
class MyHandResult {
  /// derecha | izquierda
  final String hand;
  final int throws;
  final double effectiveness;
  final double accuracy;
  final double averageScore;
  final double? shortEffectiveness;
  final double? mediumEffectiveness;
  final double? longEffectiveness;

  const MyHandResult({
    required this.hand,
    this.throws = 0,
    this.effectiveness = 0,
    this.accuracy = 0,
    this.averageScore = 0,
    this.shortEffectiveness,
    this.mediumEffectiveness,
    this.longEffectiveness,
  });

  factory MyHandResult.fromJson(Map<String, dynamic> j) => MyHandResult(
        hand: _s(j['hand']),
        throws: _i(j['throws']),
        effectiveness: _d(j['effectiveness']),
        accuracy: _d(j['accuracy']),
        averageScore: _d(j['averageScore']),
        shortEffectiveness: j['shortEffectiveness'] == null ? null : _d(j['shortEffectiveness']),
        mediumEffectiveness: j['mediumEffectiveness'] == null ? null : _d(j['mediumEffectiveness']),
        longEffectiveness: j['longEffectiveness'] == null ? null : _d(j['longEffectiveness']),
      );

  static List<MyHandResult> listFrom(Object? v) => _list(v).map(MyHandResult.fromJson).toList();
}

class MyStrengthResult implements MyEvaluationResult {
  @override
  final String evaluationId;
  @override
  final DateTime? date;
  @override
  final String description;
  @override
  final String coachName;
  @override
  final EvaluationHandSetup handSetup;
  @override
  final List<MyHandResult> hands;
  final double effectiveness;
  final double accuracy;
  final int effectiveThrows;
  final int failedThrows;
  final double shortEffectiveness;
  final double mediumEffectiveness;
  final double longEffectiveness;
  final double shortAccuracy;
  final double mediumAccuracy;
  final double longAccuracy;

  const MyStrengthResult({
    required this.evaluationId,
    this.date,
    this.description = '',
    this.coachName = '',
    this.handSetup = const EvaluationHandSetup(hand: null),
    this.hands = const [],
    this.effectiveness = 0,
    this.accuracy = 0,
    this.effectiveThrows = 0,
    this.failedThrows = 0,
    this.shortEffectiveness = 0,
    this.mediumEffectiveness = 0,
    this.longEffectiveness = 0,
    this.shortAccuracy = 0,
    this.mediumAccuracy = 0,
    this.longAccuracy = 0,
  });

  @override
  MyEvalKind get kind => MyEvalKind.fuerza;
  @override
  double get headline => effectiveness;

  factory MyStrengthResult.fromJson(Map<String, dynamic> j) => MyStrengthResult(
        evaluationId: _s(j['evaluationId']),
        date: _date(j['evaluationDate']),
        description: _s(j['description']),
        coachName: _s(j['coachName']),
        handSetup: EvaluationHandSetup.fromApi(j['handMode'], j['hand']),
        hands: MyHandResult.listFrom(j['hands']),
        effectiveness: _d(j['effectiveness']),
        accuracy: _d(j['accuracy']),
        effectiveThrows: _i(j['effectiveThrows']),
        failedThrows: _i(j['failedThrows']),
        shortEffectiveness: _d(j['shortEffectiveness']),
        mediumEffectiveness: _d(j['mediumEffectiveness']),
        longEffectiveness: _d(j['longEffectiveness']),
        shortAccuracy: _d(j['shortAccuracy']),
        mediumAccuracy: _d(j['mediumAccuracy']),
        longAccuracy: _d(j['longAccuracy']),
      );
}

class MyDirectionResult implements MyEvaluationResult {
  @override
  final String evaluationId;
  @override
  final DateTime? date;
  @override
  final String description;
  @override
  final String coachName;
  @override
  final EvaluationHandSetup handSetup;
  @override
  final List<MyHandResult> hands;
  final double effectiveness;
  final double accuracy;
  final int effectiveThrows;
  final int failedThrows;
  final double shortEffectiveness;
  final double mediumEffectiveness;
  final double longEffectiveness;
  final double deviatedLeft;
  final double deviatedRight;

  const MyDirectionResult({
    required this.evaluationId,
    this.date,
    this.description = '',
    this.coachName = '',
    this.handSetup = const EvaluationHandSetup(hand: null),
    this.hands = const [],
    this.effectiveness = 0,
    this.accuracy = 0,
    this.effectiveThrows = 0,
    this.failedThrows = 0,
    this.shortEffectiveness = 0,
    this.mediumEffectiveness = 0,
    this.longEffectiveness = 0,
    this.deviatedLeft = 0,
    this.deviatedRight = 0,
  });

  @override
  MyEvalKind get kind => MyEvalKind.direccion;
  @override
  double get headline => effectiveness;

  /// Hacia dónde tiende a desviar ("Izquierda", "Derecha" o "Centrado").
  String get tendency {
    final diff = deviatedLeft - deviatedRight;
    if (diff.abs() < 5) return 'Centrado';
    return diff > 0 ? 'Izquierda' : 'Derecha';
  }

  factory MyDirectionResult.fromJson(Map<String, dynamic> j) => MyDirectionResult(
        evaluationId: _s(j['evaluationId']),
        date: _date(j['evaluationDate']),
        description: _s(j['description']),
        coachName: _s(j['coachName']),
        handSetup: EvaluationHandSetup.fromApi(j['handMode'], j['hand']),
        hands: MyHandResult.listFrom(j['hands']),
        effectiveness: _d(j['effectiveness']),
        accuracy: _d(j['accuracy']),
        effectiveThrows: _i(j['effectiveThrows']),
        failedThrows: _i(j['failedThrows']),
        shortEffectiveness: _d(j['shortEffectiveness']),
        mediumEffectiveness: _d(j['mediumEffectiveness']),
        longEffectiveness: _d(j['longEffectiveness']),
        deviatedLeft: _d(j['deviatedLeftPercentage']),
        deviatedRight: _d(j['deviatedRightPercentage']),
      );
}

class MySaremasResult implements MyEvaluationResult {
  @override
  final String evaluationId;
  @override
  final DateTime? date;
  @override
  final String description;
  @override
  final String coachName;
  @override
  final EvaluationHandSetup handSetup;
  @override
  final List<MyHandResult> hands;
  final int totalScore;
  final int throws;
  final double averageScore;
  final int maxScore;

  const MySaremasResult({
    required this.evaluationId,
    this.date,
    this.description = '',
    this.coachName = '',
    this.handSetup = const EvaluationHandSetup(hand: null),
    this.hands = const [],
    this.totalScore = 0,
    this.throws = 0,
    this.averageScore = 0,
    this.maxScore = 140,
  });

  @override
  MyEvalKind get kind => MyEvalKind.saremas;

  /// Puntaje sobre el máximo, en %.
  @override
  double get headline => maxScore <= 0 ? 0 : totalScore * 100 / maxScore;

  factory MySaremasResult.fromJson(Map<String, dynamic> j) => MySaremasResult(
        evaluationId: _s(j['evaluationId']),
        date: _date(j['evaluationDate']),
        description: _s(j['description']),
        coachName: _s(j['coachName']),
        handSetup: EvaluationHandSetup.fromApi(j['handMode'], j['hand']),
        hands: MyHandResult.listFrom(j['hands']),
        totalScore: _i(j['totalScore']),
        throws: _i(j['throws']),
        averageScore: _d(j['averageScore']),
        maxScore: _i(j['maxScore']) == 0 ? 140 : _i(j['maxScore']),
      );
}

class MySaremasComponent {
  final String component;
  final double average;
  final int throws;
  const MySaremasComponent(this.component, this.average, this.throws);
}

class MyEvaluations {
  final String athleteName;
  final List<MyStrengthResult> strength;
  final List<MyDirectionResult> direction;
  final List<MySaremasResult> saremas;
  final List<MySaremasComponent> saremasComponents;

  const MyEvaluations({
    this.athleteName = '',
    this.strength = const [],
    this.direction = const [],
    this.saremas = const [],
    this.saremasComponents = const [],
  });

  bool get isEmpty => strength.isEmpty && direction.isEmpty && saremas.isEmpty;
  int get total => strength.length + direction.length + saremas.length;

  /// Todas las evaluaciones, de la más reciente a la más antigua.
  List<MyEvaluationResult> get all => <MyEvaluationResult>[...strength, ...direction, ...saremas]
    ..sort((a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)));

  DateTime? get lastDate => all.isEmpty ? null : all.first.date;

  static double? _avg(Iterable<double> v) => v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;

  double? get strengthAverage => _avg(strength.map((e) => e.effectiveness));
  double? get directionAverage => _avg(direction.map((e) => e.effectiveness));
  double? get saremasAverage => _avg(saremas.map((e) => e.totalScore.toDouble()));

  /// Diferencia entre la última y la primera evaluación (puntos).
  static double? trendOf(List<MyEvaluationResult> list) =>
      list.length < 2 ? null : list.last.headline - list.first.headline;

  factory MyEvaluations.fromJson(Map<String, dynamic> j) {
    int byDate(MyEvaluationResult a, MyEvaluationResult b) =>
        (a.date ?? DateTime(0)).compareTo(b.date ?? DateTime(0));
    return MyEvaluations(
      athleteName: _s(j['athleteName']),
      strength: _list(j['strength']).map(MyStrengthResult.fromJson).toList()..sort(byDate),
      direction: _list(j['direction']).map(MyDirectionResult.fromJson).toList()..sort(byDate),
      saremas: _list(j['saremas']).map(MySaremasResult.fromJson).toList()..sort(byDate),
      saremasComponents: _list(j['saremasComponents'])
          .map((c) => MySaremasComponent(_s(c['component']), _d(c['average']), _i(c['throws'])))
          .toList(),
    );
  }
}
