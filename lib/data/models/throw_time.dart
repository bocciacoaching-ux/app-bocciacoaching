/// Prueba de tiempo de 10 bolas y cálculo del VPM del atleta
/// (`/api/v1/athletes/{id}/throw-time`).
///
/// Cada bola se cronometra en tres momentos: acomodarse en el box, hacer el
/// gesto y recoger la bola. El promedio es lo que tarda el atleta en una bola,
/// y con eso: VPM = minutos de lanzamiento × 60 ÷ segundos por bola, donde
/// minutos de lanzamiento = sesión − (física general + teórica + psicológica).
library;

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
double? _dn(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// Tiempos de una bola, en segundos.
class ThrowTime {
  double setup;
  double gesture;
  double collect;

  ThrowTime({this.setup = 0, this.gesture = 0, this.collect = 0});

  double get total => setup + gesture + collect;
  bool get isComplete => setup > 0 && gesture > 0 && collect > 0;

  factory ThrowTime.fromJson(Map<String, dynamic> j) =>
      ThrowTime(setup: _d(j['setup']), gesture: _d(j['gesture']), collect: _d(j['collect']));

  Map<String, dynamic> toJson() => {
        'setup': double.parse(setup.toStringAsFixed(2)),
        'gesture': double.parse(gesture.toStringAsFixed(2)),
        'collect': double.parse(collect.toStringAsFixed(2)),
      };
}

class ThrowTimeTest {
  final String id;
  final DateTime? date;
  final List<ThrowTime> throws;
  final double setupAverage;
  final double gestureAverage;
  final double collectAverage;
  final double secondsPerBall;
  final String? notes;

  const ThrowTimeTest({
    required this.id,
    this.date,
    this.throws = const [],
    this.setupAverage = 0,
    this.gestureAverage = 0,
    this.collectAverage = 0,
    this.secondsPerBall = 0,
    this.notes,
  });

  factory ThrowTimeTest.fromJson(Map<String, dynamic> j) => ThrowTimeTest(
        id: _s(j['testId']),
        date: _date(j['testDate']),
        throws: _list(j['throws']).map(ThrowTime.fromJson).toList(),
        setupAverage: _d(j['setupAverage']),
        gestureAverage: _d(j['gestureAverage']),
        collectAverage: _d(j['collectAverage']),
        secondsPerBall: _d(j['secondsPerBall']),
        notes: j['notes']?.toString(),
      );
}

class AthleteThrowTime {
  final String athleteId;
  final String athleteName;
  final String? category;
  final double? secondsPerBall;
  final int sessionMinutes;
  final int physicalMinutes;
  final int theoryMinutes;
  final int psychologyMinutes;
  final int throwMinutes;
  final int? calculatedVpm;

  /// VPM base que usa hoy la planificación y de dónde sale.
  final int baseVpm;
  final String baseSource;
  final bool baseIsSuggested;

  final ThrowTimeTest? lastTest;
  final List<ThrowTimeTest> history;

  const AthleteThrowTime({
    required this.athleteId,
    this.athleteName = '',
    this.category,
    this.secondsPerBall,
    this.sessionMinutes = 120,
    this.physicalMinutes = 0,
    this.theoryMinutes = 0,
    this.psychologyMinutes = 0,
    this.throwMinutes = 0,
    this.calculatedVpm,
    this.baseVpm = 0,
    this.baseSource = '',
    this.baseIsSuggested = true,
    this.lastTest,
    this.history = const [],
  });

  factory AthleteThrowTime.fromJson(Map<String, dynamic> j) {
    final vpm = j['vpm'] is Map<String, dynamic> ? j['vpm'] as Map<String, dynamic> : const <String, dynamic>{};
    return AthleteThrowTime(
      athleteId: _s(j['athleteId']),
      athleteName: _s(j['athleteName']),
      category: j['category']?.toString(),
      secondsPerBall: _dn(j['secondsPerBall']),
      sessionMinutes: _i(j['sessionMinutes']),
      physicalMinutes: _i(j['physicalMinutes']),
      theoryMinutes: _i(j['theoryMinutes']),
      psychologyMinutes: _i(j['psychologyMinutes']),
      throwMinutes: _i(j['throwMinutes']),
      calculatedVpm: j['calculatedVpm'] == null ? null : _i(j['calculatedVpm']),
      baseVpm: _i(vpm['baseVpm']),
      baseSource: _s(vpm['source']),
      baseIsSuggested: vpm['isSuggested'] == true,
      lastTest: j['lastTest'] is Map<String, dynamic> ? ThrowTimeTest.fromJson(j['lastTest'] as Map<String, dynamic>) : null,
      history: _list(j['history']).map(ThrowTimeTest.fromJson).toList(),
    );
  }

  /// VPM con otra sesión de referencia (para previsualizar antes de guardar).
  static int? vpmFor(double? secondsPerBall, int session, int physical, int theory, int psychology) {
    final minutes = session - physical - theory - psychology;
    if (secondsPerBall == null || secondsPerBall <= 0 || minutes <= 0) return null;
    return (minutes * 60 / secondsPerBall).floor();
  }

  /// Minutos de una sesión con [throws] lanzamientos.
  static int sessionMinutesFor(int throws, double secondsPerBall, int nonThrowMinutes) =>
      (throws * secondsPerBall / 60 + nonThrowMinutes).round();
}
