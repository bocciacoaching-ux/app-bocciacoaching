import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:boccia_coaching_app/core/network/api_response.dart';
import 'package:boccia_coaching_app/core/services/time_zone_service.dart';
import 'package:boccia_coaching_app/data/models/wellness.dart';

// Ejemplos del contrato de la API.
const questionnaireJson = '''
{
  "scaleVersion": 2,
  "name": "Cuestionario de Bienestar de McLean (2010)",
  "source": "McLean, B. D., et al. (2010).",
  "minScore": 1, "maxScore": 5,
  "items": [
    { "field": "fatigue", "dimension": "Fatiga", "question": "¿Qué tan fatigado te sientes hoy?",
      "options": ["Siempre cansado", "Muy cansado", "Normal", "Fresco", "Muy fresco"] },
    { "field": "sleep", "dimension": "Calidad de Sueño", "question": "¿Cómo dormiste anoche?",
      "options": ["Insomnio / Pésimo", "Sueño agitado", "Dificultad media", "Buen sueño", "Muy reparador"] },
    { "field": "musclePain", "dimension": "Dolor Muscular", "question": "¿Sientes dolor muscular general?",
      "options": ["Muy adolorido", "Adolorido", "Normal", "Poco dolor", "Sin dolor / Genial"] },
    { "field": "stress", "dimension": "Niveles de Estrés", "question": "¿Qué tan estresado te sientes?",
      "options": ["Muy estresado", "Estresado", "Normal", "Relajado", "Muy relajado"] },
    { "field": "mood", "dimension": "Estado de Ánimo", "question": "¿Cuál es tu estado de ánimo?",
      "options": ["Muy molesto/Irritable", "Molesto", "Normal", "Buen humor", "Muy positivo"] }
  ]
}''';

/// Respuesta del POST con 5,5,1,5,5: amarillo por veto + alerta.
const vetoAssessmentJson = '''
{
  "dailyWellnessId": "w1", "athleteId": "a1", "athleteName": "Ana Pérez",
  "teamId": null, "assessmentDate": "2026-11-18T00:00:00", "scaleVersion": 2,
  "fatigue": 5, "sleep": 5, "musclePain": 1, "stress": 5, "mood": 5,
  "totalScore": 21, "averageScore": 4.2, "readinessLevel": "Yellow",
  "vetoApplied": true, "observations": null,
  "createdAt": "2026-11-18T20:35:00.123Z", "updatedAt": null,
  "feedback": {
    "level": "Yellow", "status": "Precaución", "title": "Modificación Inteligente",
    "diagnosis": "Tu puntaje general es bueno, pero reportaste un indicador crítico.",
    "trainingActions": ["Reduce la intensidad de tu sesión de hoy un 20%."],
    "lifestyleActions": ["Intenta dormir 30 minutos extra esta noche."],
    "itemAlerts": [ { "item": "MusclePain", "score": 1, "message": "Atención: dolor muscular agudo." } ]
  }
}''';

/// Registro antiguo (escala anterior).
const legacyAssessmentJson = '''
{
  "dailyWellnessId": "old1", "athleteId": "a1", "athleteName": "Ana Pérez",
  "assessmentDate": "2025-03-02T00:00:00", "scaleVersion": 1,
  "fatigue": 4, "sleep": 6, "musclePain": 3, "stress": 5, "mood": 0,
  "totalScore": 18, "averageScore": 4.5, "readinessLevel": null,
  "vetoApplied": false, "observations": "x", "createdAt": "2025-03-02T13:00:00Z",
  "updatedAt": null, "feedback": null
}''';

Map<String, dynamic> j(String s) => jsonDecode(s) as Map<String, dynamic>;

void main() {
  group('ReadinessLevel', () {
    test('convierte desde string (null o desconocido → unknown)', () {
      expect(ReadinessLevel.fromString('Green'), ReadinessLevel.green);
      expect(ReadinessLevel.fromString('yellow'), ReadinessLevel.yellow);
      expect(ReadinessLevel.fromString('RED'), ReadinessLevel.red);
      expect(ReadinessLevel.fromString(null), ReadinessLevel.unknown);
      expect(ReadinessLevel.fromString('Blue'), ReadinessLevel.unknown);
      expect(ReadinessLevel.red.toJson(), 'Red');
      expect(ReadinessLevel.unknown.toJson(), isNull);
    });
  });

  group('WellnessQuestionnaire', () {
    test('parsea items y etiquetas (options[0] = valor 1)', () {
      final q = WellnessQuestionnaire.fromJson(j(questionnaireJson));
      expect(q.scaleVersion, 2);
      expect(q.items, hasLength(5));
      expect(q.maxTotal, 25);
      final pain = q.questionFor('MusclePain')!;
      expect(pain.field, 'musclePain');
      expect(pain.dimension, 'Dolor Muscular');
      expect(pain.labelFor(1), 'Muy adolorido');
      expect(pain.labelFor(5), 'Sin dolor / Genial');
      expect(pain.labelFor(6), isNull);
      // ida y vuelta
      expect(WellnessQuestionnaire.fromJson(q.toJson()).items.last.field,
          'mood');
    });
  });

  group('WellnessAssessment', () {
    test('5,5,1,5,5 → amarillo con veto y alerta de dolor muscular', () {
      final a = WellnessAssessment.fromJson(j(vetoAssessmentJson));
      expect(a.readinessLevel, ReadinessLevel.yellow);
      expect(a.vetoApplied, isTrue);
      expect(a.hasReadiness, isTrue);
      expect(a.isLegacyScale, isFalse);
      expect(a.totalScore, 21);
      expect(a.scoreFor('musclePain'), 1);
      expect(a.feedback!.status, 'Precaución');
      expect(a.feedback!.itemAlerts.single.item, 'MusclePain');
      // La alerta se empareja con el campo del cuestionario.
      final q = WellnessQuestionnaire.fromJson(j(questionnaireJson));
      expect(q.questionFor(a.feedback!.itemAlerts.single.item)!.dimension,
          'Dolor Muscular');
    });

    test('scaleVersion 1: sin semáforo ni feedback, sin errores', () {
      final a = WellnessAssessment.fromJson(j(legacyAssessmentJson));
      expect(a.isLegacyScale, isTrue);
      expect(a.hasReadiness, isFalse);
      expect(a.readinessLevel, ReadinessLevel.unknown);
      expect(a.feedback, isNull);
      expect(a.mood, 0);
      // mood = 0 no se muestra como respuesta.
      final q = WellnessQuestionnaire.fromJson(j(questionnaireJson));
      expect(a.scoresFor(q).containsKey('mood'), isFalse);
    });

    test('assessmentDate es un día local: no se convierte de zona', () {
      final a = WellnessAssessment.fromJson(j(vetoAssessmentJson));
      expect(a.assessmentDate, DateTime(2026, 11, 18));
      expect(a.assessmentDate!.isUtc, isFalse);
      // Aunque llegara con 'Z', se toma solo la fecha.
      expect(WellnessDates.parseLocalDay('2026-11-18T00:00:00Z'),
          DateTime(2026, 11, 18));
      expect(a.isOnDay(DateTime(2026, 11, 18, 20)), isTrue);
      // createdAt sí es UTC.
      expect(a.createdAt!.isUtc, isTrue);
      expect(a.createdAt!.hour, 20);
    });

    test('toJson / fromJson conserva los datos', () {
      final a = WellnessAssessment.fromJson(j(vetoAssessmentJson));
      final b = WellnessAssessment.fromJson(a.toJson());
      expect(b.assessmentDate, a.assessmentDate);
      expect(b.readinessLevel, a.readinessLevel);
      expect(b.feedback!.itemAlerts.single.message,
          a.feedback!.itemAlerts.single.message);
    });
  });

  group('Otros modelos', () {
    test('WellnessTodayStatus con y sin assessment', () {
      final pending = WellnessTodayStatus.fromJson(j('''
        {"date":"2026-11-18T00:00:00","timeZone":"America/Bogota",
         "required":true,"completed":false,"mustComplete":true,"assessment":null}'''));
      expect(pending.mustComplete, isTrue);
      expect(pending.assessment, isNull);
      expect(pending.date, DateTime(2026, 11, 18));

      final done = WellnessTodayStatus.fromJson({
        'required': true,
        'completed': true,
        'mustComplete': false,
        'assessment': j(vetoAssessmentJson),
      });
      expect(done.assessment!.dailyWellnessId, 'w1');
    });

    test('TeamWellnessSummary conserva el orden (rojos primero)', () {
      final red = j(vetoAssessmentJson)
        ..['readinessLevel'] = 'Red'
        ..['dailyWellnessId'] = 'r';
      final s = TeamWellnessSummary.fromJson({
        'teamId': 't1',
        'date': '2026-11-18T00:00:00',
        'totalAthletes': 3,
        'completed': 2,
        'pending': 1,
        'green': 0,
        'yellow': 1,
        'red': 1,
        'assessments': [red, j(vetoAssessmentJson)],
        'pendingAthletes': [
          {'athleteId': 'p1', 'athleteName': 'Luis Gómez'}
        ],
      });
      expect(s.assessments.first.readinessLevel, ReadinessLevel.red);
      expect(s.pendingAthletes.single.athleteName, 'Luis Gómez');
      expect(s.progress, closeTo(2 / 3, 0.001));
    });

    test('WellnessHistory con registros antiguos y nuevos', () {
      final h = WellnessHistory.fromJson({
        'athleteId': 'a1',
        'athleteName': 'Ana Pérez',
        'totalRecords': 2,
        'averageTotalScore': 19.5,
        'overallAverageScore': 3.9,
        'greenDays': 0,
        'yellowDays': 1,
        'redDays': 0,
        'records': [j(vetoAssessmentJson), j(legacyAssessmentJson)],
      });
      expect(h.records, hasLength(2));
      expect(h.records.last.isLegacyScale, isTrue);
    });

    test('WellnessAnswers usa los campos del cuestionario', () {
      const answers = WellnessAnswers(
          scores: {'fatigue': 5, 'musclePain': 1}, observations: '  ');
      final body = answers.toJson(teamId: 't1');
      expect(body['musclePain'], 1);
      expect(body['observations'], isNull);
      expect(body['teamId'], 't1');
      expect(answers.toJson(includeTeam: false).containsKey('teamId'), isFalse);
    });

    test('ApiResponse lee el envoltorio', () {
      final r = ApiResponse<int>.fromJson(
          {'success': true, 'message': 'ok', 'data': 3}, (d) => d as int);
      expect(r.success, isTrue);
      expect(r.data, 3);
      final empty =
          ApiResponse<int>.fromJson({'success': false, 'data': null}, (d) => 0);
      expect(empty.data, isNull);
    });
  });

  test('Zona horaria de respaldo Etc/GMT (signo inverso)', () {
    expect(TimeZoneService.fallbackFor(const Duration(hours: -5)),
        'Etc/GMT+5');
    expect(TimeZoneService.fallbackFor(const Duration(hours: 2)), 'Etc/GMT-2');
    expect(TimeZoneService.fallbackFor(Duration.zero), 'UTC');
  });
}
