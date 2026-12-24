/// Resumen transversal del equipo (GET v1/teams/{id}/overview): entrenamiento,
/// bienestar y pruebas en un período. Porcentajes en escala 0-100.
library;

import 'package:get/get.dart';
import '../i18n/i18n_dates.dart';

double? _d(dynamic v) => v is num ? v.toDouble() : null;
int _i(dynamic v) => v is num ? v.toInt() : 0;
DateTime? _date(dynamic v) {
  final d = v == null ? null : DateTime.tryParse('$v');
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

List<Map<String, dynamic>> _list(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const [];

class OverviewKpis {
  final int athletes, activeAthletes, sessionsDone, sessionsMissed;
  final double? compliance, compliancePrevious, weeklyLoad, wellness, wellnessResponse;
  final double hours;
  final double? strength, strengthPrevious, direction, directionPrevious, saremas, saremasPrevious;

  const OverviewKpis({
    this.athletes = 0,
    this.activeAthletes = 0,
    this.sessionsDone = 0,
    this.sessionsMissed = 0,
    this.compliance,
    this.compliancePrevious,
    this.hours = 0,
    this.weeklyLoad,
    this.wellness,
    this.wellnessResponse,
    this.strength,
    this.strengthPrevious,
    this.direction,
    this.directionPrevious,
    this.saremas,
    this.saremasPrevious,
  });

  factory OverviewKpis.fromJson(Map<String, dynamic> j) => OverviewKpis(
        athletes: _i(j['athletes']),
        activeAthletes: _i(j['activeAthletes']),
        sessionsDone: _i(j['sessionsDone']),
        sessionsMissed: _i(j['sessionsMissed']),
        compliance: _d(j['compliance']),
        compliancePrevious: _d(j['compliancePrevious']),
        hours: _d(j['hours']) ?? 0,
        weeklyLoad: _d(j['weeklyLoad']),
        wellness: _d(j['wellness']),
        wellnessResponse: _d(j['wellnessResponse']),
        strength: _d(j['strength']),
        strengthPrevious: _d(j['strengthPrevious']),
        direction: _d(j['direction']),
        directionPrevious: _d(j['directionPrevious']),
        saremas: _d(j['saremas']),
        saremasPrevious: _d(j['saremasPrevious']),
      );
}

class OverviewAlert {
  /// red | yellow | green
  final String level;
  final String athleteId, athleteName, message;

  /// Código de la alerta (wellnessRisk, loadPeak…) y sus valores con punto decimal; vacíos en servidores viejos.
  final String code;
  final Map<String, String> args;
  const OverviewAlert(this.level, this.athleteId, this.athleteName, this.message, {this.code = '', this.args = const {}});

  factory OverviewAlert.fromJson(Map<String, dynamic> j) => OverviewAlert(
        '${j['level'] ?? 'yellow'}',
        '${j['athleteId'] ?? ''}',
        '${j['athleteName'] ?? ''}',
        '${j['message'] ?? ''}',
        code: '${j['code'] ?? ''}',
        args: {
          if (j['args'] is Map)
            for (final e in (j['args'] as Map).entries) '${e.key}': '${e.value}',
        },
      );

  /// Texto de la alerta en el idioma de la app; si el código no se conoce, el texto del servidor.
  String get text {
    String num(String k) {
      final v = args[k] ?? '';
      return (Get.locale?.languageCode ?? 'es') == 'en' ? v : v.replaceAll('.', ',');
    }

    return switch (code) {
      'wellnessRisk' => 'toa.wellnessRisk'.trParams({'a': num('n')}),
      'loadPeak' => 'toa.loadPeak'.trParams({'a': num('x')}),
      'lowCompliance' => 'toa.lowCompliance'.trParams({'a': num('p')}),
      'noEvaluations' => 'toa.noEvaluations'.tr,
      'staleEvaluation' => 'toa.staleEvaluation'.trParams({'a': num('d')}),
      'improved' => 'toa.improved'.trParams({'a': num('pts'), 'b': (args['test'] == 'strength' ? 'ev.cortoFuerza' : 'ev.cortoDireccion').tr}),
      _ => message,
    };
  }
}

class OverviewAthlete {
  final String athleteId, name;
  final double? compliance, acwr, wellness7, strength, direction, saremas;
  final int sessionsDone, sessionsDue, wellnessRed7;
  final DateTime? lastEvaluation;

  const OverviewAthlete({
    required this.athleteId,
    required this.name,
    this.compliance,
    this.acwr,
    this.wellness7,
    this.strength,
    this.direction,
    this.saremas,
    this.sessionsDone = 0,
    this.sessionsDue = 0,
    this.wellnessRed7 = 0,
    this.lastEvaluation,
  });

  factory OverviewAthlete.fromJson(Map<String, dynamic> j) => OverviewAthlete(
        athleteId: '${j['athleteId'] ?? ''}',
        name: '${j['name'] ?? 'Atleta'}',
        compliance: _d(j['compliance']),
        acwr: _d(j['acwr']),
        wellness7: _d(j['wellness7']),
        strength: _d(j['strength']),
        direction: _d(j['direction']),
        saremas: _d(j['saremas']),
        sessionsDone: _i(j['sessionsDone']),
        sessionsDue: _i(j['sessionsDue']),
        wellnessRed7: _i(j['wellnessRed7']),
        lastEvaluation: _date(j['lastEvaluation']),
      );
}

class OverviewBucket {
  final DateTime? start;
  final String label;
  final int sessionsDone, sessionsMissed, wellnessGreen, wellnessYellow, wellnessRed;
  final double? loadPerAthlete, wellnessResponse, rpePlanned, rpeReported, trainingHits;

  const OverviewBucket({
    this.start,
    this.label = '',
    this.sessionsDone = 0,
    this.sessionsMissed = 0,
    this.wellnessGreen = 0,
    this.wellnessYellow = 0,
    this.wellnessRed = 0,
    this.loadPerAthlete,
    this.wellnessResponse,
    this.rpePlanned,
    this.rpeReported,
    this.trainingHits,
  });

  /// Etiqueta del período en el idioma de la app ("22/12" o "Dic"); [unit] es 'semana' o 'mes'.
  String labelFor(String unit) {
    final s = start;
    if (s == null) return label;
    if (unit == 'semana') {
      final d = s.day.toString().padLeft(2, '0'), m = s.month.toString().padLeft(2, '0');
      return (Get.locale?.languageCode ?? 'es') == 'en' ? '$m/$d' : '$d/$m';
    }
    final m = mesCorto(s.month);
    return m.isEmpty ? label : '${m[0].toUpperCase()}${m.substring(1)}';
  }

  factory OverviewBucket.fromJson(Map<String, dynamic> j) => OverviewBucket(
        start: _date(j['start']),
        label: '${j['label'] ?? ''}',
        sessionsDone: _i(j['sessionsDone']),
        sessionsMissed: _i(j['sessionsMissed']),
        wellnessGreen: _i(j['wellnessGreen']),
        wellnessYellow: _i(j['wellnessYellow']),
        wellnessRed: _i(j['wellnessRed']),
        loadPerAthlete: _d(j['loadPerAthlete']),
        wellnessResponse: _d(j['wellnessResponse']),
        rpePlanned: _d(j['rpePlanned']),
        rpeReported: _d(j['rpeReported']),
        trainingHits: _d(j['trainingHits']),
      );
}

class OverviewMonth {
  final String label;
  final double? strength, direction, saremas;
  final int strengthCount, directionCount, saremasCount;

  const OverviewMonth({
    this.label = '',
    this.strength,
    this.direction,
    this.saremas,
    this.strengthCount = 0,
    this.directionCount = 0,
    this.saremasCount = 0,
  });

  factory OverviewMonth.fromJson(Map<String, dynamic> j) => OverviewMonth(
        label: '${j['label'] ?? ''}',
        strength: _d(j['strength']),
        direction: _d(j['direction']),
        saremas: _d(j['saremas']),
        strengthCount: _i(j['strengthCount']),
        directionCount: _i(j['directionCount']),
        saremasCount: _i(j['saremasCount']),
      );
}

class OverviewImproved {
  final String athleteId, name;
  final double? strength, direction, saremas;
  const OverviewImproved(this.athleteId, this.name, this.strength, this.direction, this.saremas);

  factory OverviewImproved.fromJson(Map<String, dynamic> j) => OverviewImproved('${j['athleteId'] ?? ''}',
      '${j['name'] ?? 'Atleta'}', _d(j['strength']), _d(j['direction']), _d(j['saremas']));
}

class OverviewRecent {
  final DateTime? date;
  final String athleteId, athleteName, test;
  final double value;
  const OverviewRecent(this.date, this.athleteId, this.athleteName, this.test, this.value);

  factory OverviewRecent.fromJson(Map<String, dynamic> j) => OverviewRecent(_date(j['date']),
      '${j['athleteId'] ?? ''}', '${j['athleteName'] ?? ''}', '${j['test'] ?? ''}', _d(j['value']) ?? 0);
}

class TeamOverview {
  final int days;

  /// 'semana' o 'mes'
  final String bucketUnit;
  final OverviewKpis kpis;
  final List<OverviewAlert> alerts;
  final List<OverviewAthlete> athletes;
  final List<OverviewBucket> buckets;
  final List<OverviewMonth> months;
  final List<OverviewImproved> improved;
  final List<OverviewRecent> recent;

  const TeamOverview({
    this.days = 90,
    this.bucketUnit = 'semana',
    this.kpis = const OverviewKpis(),
    this.alerts = const [],
    this.athletes = const [],
    this.buckets = const [],
    this.months = const [],
    this.improved = const [],
    this.recent = const [],
  });

  factory TeamOverview.fromJson(Map<String, dynamic> j) => TeamOverview(
        days: _i(j['days']) == 0 ? 90 : _i(j['days']),
        bucketUnit: '${j['bucketUnit'] ?? 'semana'}',
        kpis: j['kpis'] is Map ? OverviewKpis.fromJson(Map<String, dynamic>.from(j['kpis'] as Map)) : const OverviewKpis(),
        alerts: _list(j['alerts']).map(OverviewAlert.fromJson).toList(),
        athletes: _list(j['athletes']).map(OverviewAthlete.fromJson).toList(),
        buckets: _list(j['buckets']).map(OverviewBucket.fromJson).toList(),
        months: _list(j['months']).map(OverviewMonth.fromJson).toList(),
        improved: _list(j['improved']).map(OverviewImproved.fromJson).toList(),
        recent: _list(j['recent']).map(OverviewRecent.fromJson).toList(),
      );

  bool get hasTraining => buckets.any((b) => b.sessionsDone + b.sessionsMissed > 0);
  bool get hasWellness => buckets.any((b) => b.wellnessGreen + b.wellnessYellow + b.wellnessRed > 0);
  bool get hasRpe => buckets.any((b) => b.rpePlanned != null || b.rpeReported != null);
  bool get hasTrainingHits => buckets.any((b) => b.trainingHits != null);
  bool get hasLoad => buckets.any((b) => b.loadPerAthlete != null);
  bool get hasTests => months.any((m) => m.strength != null || m.direction != null || m.saremas != null);
}

/// Semáforo: 1 = verde, 0 = amarillo, -1 = rojo, null = sin dato.
abstract final class OverviewLights {
  static int? compliance(double? v) => v == null ? null : (v >= 80 ? 1 : (v >= 60 ? 0 : -1));

  /// Carga aguda/crónica: 0,8-1,3 es la zona segura; >1,5 es un pico.
  static int? acwr(double? v) => v == null ? null : (v > 1.5 ? -1 : (v > 1.3 || v < 0.8 ? 0 : 1));

  /// Bienestar 1-5 (más alto, mejor).
  static int? wellness(double? v) => v == null ? null : (v >= 3.5 ? 1 : (v >= 2.5 ? 0 : -1));

  /// Resultado de prueba en %.
  static int? test(double? v) => v == null ? null : (v >= 50 ? 1 : (v >= 35 ? 0 : -1));

  /// Días desde la última evaluación.
  static int? lastEvaluation(DateTime? d, DateTime today) =>
      d == null ? -1 : (today.difference(d).inDays > 60 ? 0 : 1);
}
