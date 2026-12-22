import 'dart:convert';

import 'package:boccia_coaching_app/core/offline/offline_outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    OfflineOutbox.sender = null;
    await OfflineOutbox.instance.resetForTests();
  });

  test('sin conexión, la evaluación se guarda en el teléfono con un id temporal', () async {
    OfflineOutbox.sender = (m, u, h, b) async => throw http.ClientException('sin red');

    final tempId = OfflineOutbox.newTempId();
    expect(OfflineOutbox.isTempId(tempId), isTrue);

    final created = await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessStrength/AddEvaluation',
      body: {'description': 'Martes', 'teamId': 't1', 'coachId': 'c1'},
      groupId: tempId,
      label: 'Fuerza · Martes',
      captureTempId: tempId,
      captureKeys: const ['assessStrengthId'],
    );
    expect(created, isNull, reason: 'queda en cola, no hay respuesta');

    // El lanzamiento usa el id temporal: va directo a la cola (conserva el orden).
    final detail = await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessStrength/AddDeatilsToEvaluation',
      body: {'assessStrengthId': tempId, 'throwOrder': 1, 'scoreObtained': 3},
      groupId: tempId,
      label: 'Fuerza · lanzamientos',
    );
    expect(detail, isNull);
    expect(OfflineOutbox.instance.pendingCount, 2);
    expect(OfflineOutbox.instance.pendingGroups.single.label, 'Fuerza · Martes');
  });

  test('al sincronizar, el id temporal se reemplaza por el real del servidor', () async {
    OfflineOutbox.sender = (m, u, h, b) async => throw http.ClientException('sin red');
    final tempId = OfflineOutbox.newTempId();
    await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessStrength/AddEvaluation',
      body: {'description': 'Martes'},
      groupId: tempId,
      label: 'Fuerza · Martes',
      captureTempId: tempId,
      captureKeys: const ['assessStrengthId'],
    );
    await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessStrength/AddDeatilsToEvaluation',
      body: {'assessStrengthId': tempId, 'throwOrder': 1},
      groupId: tempId,
      label: 'Fuerza · lanzamientos',
    );

    // Vuelve la señal: el servidor crea la evaluación con un id real.
    final sent = <Map<String, dynamic>>[];
    OfflineOutbox.sender = (m, uri, h, body) async {
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      sent.add({'path': uri.path, ...decoded});
      if (uri.path.endsWith('AddEvaluation')) {
        return http.Response(jsonEncode({'data': {'assessStrengthId': 'real-123'}}), 200);
      }
      return http.Response('{}', 200);
    };
    await OfflineOutbox.instance.sync();

    expect(OfflineOutbox.instance.pendingCount, 0);
    expect(OfflineOutbox.instance.failedGroups, isEmpty);
    expect(OfflineOutbox.instance.idMapForTests[tempId], 'real-123');
    expect(sent.last['assessStrengthId'], 'real-123', reason: 'el lanzamiento viaja con el id real');
  });

  test('si el servidor rechaza una operación, el grupo completo queda en fallidos', () async {
    OfflineOutbox.sender = (m, u, h, b) async => throw http.ClientException('sin red');
    final tempId = OfflineOutbox.newTempId();
    await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessSaremas/AddEvaluation',
      body: {'description': 'SAREMAS'},
      groupId: tempId,
      label: 'SAREMAS · prueba',
      captureTempId: tempId,
      captureKeys: const ['saremasEvaluationId'],
    );
    await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessSaremas/AddDetailsToEvaluation',
      body: {'saremasEvalId': tempId},
      groupId: tempId,
      label: 'SAREMAS · lanzamientos',
    );

    OfflineOutbox.sender = (m, u, h, b) async =>
        http.Response(jsonEncode({'message': 'Ya hay una evaluación activa'}), 409);
    await OfflineOutbox.instance.sync();

    expect(OfflineOutbox.instance.pendingCount, 0);
    final failed = OfflineOutbox.instance.failedGroups.single;
    expect(failed.message, 'Ya hay una evaluación activa');

    await OfflineOutbox.instance.discardGroup(failed.groupId);
    expect(OfflineOutbox.instance.failedGroups, isEmpty);
  });

  test('sin conexión durante la sincronización, la cola queda intacta', () async {
    OfflineOutbox.sender = (m, u, h, b) async => throw http.ClientException('sin red');
    final tempId = OfflineOutbox.newTempId();
    await OfflineOutbox.instance.sendOrQueue(
      method: 'POST',
      path: '/AssessDirection/AddEvaluation',
      body: {'description': 'Dirección'},
      groupId: tempId,
      label: 'Dirección · prueba',
      captureTempId: tempId,
      captureKeys: const ['assessDirectionId'],
    );
    await OfflineOutbox.instance.sync();
    expect(OfflineOutbox.instance.pendingCount, 1, reason: 'se reintenta después');

    // La cola sobrevive a un reinicio de la app (se relee del almacenamiento).
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('offline.outbox.v1'), contains('AddEvaluation'));
  });
}
