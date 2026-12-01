import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:boccia_coaching_app/core/errors/wellness_exceptions.dart';
import 'package:boccia_coaching_app/core/network/http_logger.dart';
import 'package:boccia_coaching_app/core/services/time_zone_service.dart';
import 'package:boccia_coaching_app/core/services/wellness_service.dart';
import 'package:boccia_coaching_app/data/models/wellness.dart';
import 'package:boccia_coaching_app/data/providers/wellness_provider.dart';

Map<String, dynamic> assessment({String level = 'Green', String day = '2026-11-18'}) => {
      'dailyWellnessId': 'w1',
      'athleteId': 'a1',
      'assessmentDate': '${day}T00:00:00',
      'scaleVersion': 2,
      'fatigue': 4, 'sleep': 4, 'musclePain': 4, 'stress': 4, 'mood': 4,
      'totalScore': 20,
      'averageScore': 4.0,
      'readinessLevel': level,
      'vetoApplied': false,
      'feedback': null,
    };

http.Response ok(Object data, [int status = 200]) => http.Response(
    jsonEncode({'success': true, 'message': 'ok', 'data': data}), status,
    headers: {'content-type': 'application/json'});

http.Response fail(int status, String message, [Object? data]) => http.Response(
    jsonEncode({'success': false, 'message': message, 'data': data}), status,
    headers: {'content-type': 'application/json'});

Map<String, dynamic> today({
  bool required = true,
  bool completed = false,
  bool mustComplete = false,
  Map<String, dynamic>? record,
}) =>
    {
      'date': '2026-11-18T00:00:00',
      'timeZone': 'America/Bogota',
      'required': required,
      'completed': completed,
      'mustComplete': mustComplete,
      'assessment': record,
    };

void main() {
  final requests = <http.Request>[];
  late Future<http.Response> Function(http.Request) handler;
  // Reloj controlable: 18/11/2026 a las 8 p. m. (hora local).
  var now = DateTime(2026, 11, 18, 20);

  setUp(() {
    requests.clear();
    now = DateTime(2026, 11, 18, 20);
    HttpLogger.enabled = false;
    TimeZoneService.instance.debugTimeZone = 'America/Bogota';
    HttpLogger.client = MockClient((r) async {
      requests.add(r);
      return handler(r);
    });
  });

  WellnessProvider newProvider() =>
      WellnessProvider(service: WellnessService(), clock: () => now);

  group('decideGate', () {
    test('mustComplete true → cuestionario obligatorio', () {
      expect(
        WellnessProvider.decideGate(
            WellnessTodayStatus.fromJson(today(mustComplete: true))),
        WellnessGateStatus.mustComplete,
      );
    });

    test('mustComplete false y completed → resultado del día', () {
      expect(
        WellnessProvider.decideGate(WellnessTodayStatus.fromJson(
            today(completed: true, record: assessment()))),
        WellnessGateStatus.completed,
      );
    });

    test('required false (entrenador) → sin gate', () {
      expect(
        WellnessProvider.decideGate(
            WellnessTodayStatus.fromJson(today(required: false))),
        WellnessGateStatus.notRequired,
      );
    });
  });

  group('checkToday', () {
    test('mustComplete true: el gate exige el cuestionario', () async {
      handler = (_) async => ok(today(mustComplete: true));
      final provider = newProvider();

      final status = await provider.checkToday();

      expect(status, WellnessGateStatus.mustComplete);
      expect(provider.todayAssessment, isNull);
      expect(requests.single.url.path, endsWith('/v1/wellness/me/today'));
    });

    test('mustComplete false: guarda el registro de hoy', () async {
      handler = (_) async =>
          ok(today(completed: true, record: assessment(level: 'Red')));
      final provider = newProvider();

      final status = await provider.checkToday();

      expect(status, WellnessGateStatus.completed);
      expect(provider.todayAssessment!.readinessLevel, ReadinessLevel.red);
    });

    test('todas las peticiones llevan X-Time-Zone', () async {
      handler = (_) async => ok(today(mustComplete: true));
      await newProvider().checkToday();
      expect(requests.single.headers['X-Time-Zone'], 'America/Bogota');
    });

    test('mismo día: no repite la consulta; día siguiente: sí', () async {
      handler = (_) async =>
          ok(today(completed: true, record: assessment()));
      final provider = newProvider();
      await provider.checkToday();
      await provider.checkToday();
      expect(requests, hasLength(1));
      expect(provider.needsCheck, isFalse);

      // Vuelve del segundo plano al día siguiente.
      now = DateTime(2026, 11, 19, 7);
      expect(provider.needsCheck, isTrue);
      handler = (_) async => ok(today(mustComplete: true));
      expect(await provider.checkToday(), WellnessGateStatus.mustComplete);
      expect(requests, hasLength(2));
    });

    test('error de red → estado error con reintento posible', () async {
      handler = (_) async => throw const SocketLikeException();
      final provider = newProvider();
      expect(await provider.checkToday(), WellnessGateStatus.error);
      expect(provider.errorMessage, isNotNull);
      expect(provider.needsCheck, isTrue); // se puede reintentar
    });
  });

  group('submitToday', () {
    const answers = WellnessAnswers(scores: {
      'fatigue': 5, 'sleep': 5, 'musclePain': 1, 'stress': 5, 'mood': 5,
    });

    test('201 → guarda el resultado como el de hoy', () async {
      handler = (r) async {
        expect(r.method, 'POST');
        expect(jsonDecode(r.body)['musclePain'], 1);
        return ok(assessment(level: 'Yellow'), 201);
      };
      final provider = newProvider();
      final result = await provider.submitToday(answers);
      expect(result.alreadyExisted, isFalse);
      expect(provider.gateStatus, WellnessGateStatus.completed);
      expect(provider.todayAssessment!.readinessLevel, ReadinessLevel.yellow);
    });

    test('409 → vuelve a pedir me/today y devuelve el existente', () async {
      handler = (r) async => r.method == 'POST'
          ? fail(409, 'Ya respondiste el cuestionario de hoy.')
          : ok(today(completed: true, record: assessment(level: 'Green')));
      final provider = newProvider();

      final result = await provider.submitToday(answers);

      expect(result.alreadyExisted, isTrue);
      expect(result.message, 'Ya respondiste el cuestionario de hoy.');
      expect(result.assessment.readinessLevel, ReadinessLevel.green);
      expect(requests.map((r) => r.method), ['POST', 'GET']);
    });

    test('400 → WellnessValidation con errores por campo', () async {
      handler = (_) async => fail(400, 'Datos inválidos', {
            'MusclePain': ['Debe estar entre 1 y 5']
          });
      final provider = newProvider();
      await expectLater(
        provider.submitToday(answers),
        throwsA(isA<WellnessValidation>()
            .having((e) => e.message, 'message', 'Datos inválidos')
            .having((e) => e.errorsFor('musclePain'), 'campo',
                ['Debe estar entre 1 y 5'])),
      );
    });
  });

  test('403 y 404 conservan el message del backend', () async {
    final service = WellnessService();
    handler = (_) async =>
        fail(403, 'Solo el entrenador del equipo puede ver este resumen.');
    await expectLater(
      service.getTeamSummary('t1'),
      throwsA(isA<WellnessForbidden>().having((e) => e.message, 'message',
          'Solo el entrenador del equipo puede ver este resumen.')),
    );
    handler = (_) async => fail(404, 'El atleta no ha respondido hoy.');
    await expectLater(
      service.getAthleteToday('a1'),
      throwsA(isA<WellnessNotFound>()),
    );
    expect(requests.first.url.queryParameters.containsKey('date'), isFalse);
  });
}

/// Simula un fallo de conexion del cliente HTTP.
class SocketLikeException implements Exception {
  const SocketLikeException();
}
