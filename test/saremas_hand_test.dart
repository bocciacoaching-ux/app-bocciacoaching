import 'dart:convert';

import 'package:boccia_coaching_app/core/offline/offline_outbox.dart';
import 'package:boccia_coaching_app/data/models/active_saremas_evaluation.dart';
import 'package:boccia_coaching_app/data/models/evaluation_hands.dart';
import 'package:boccia_coaching_app/data/providers/saremas_provider.dart';
import 'package:boccia_coaching_app/shared/widgets/evaluation_hand_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

Future<SaremasProvider> _start(String mode, {String? hand}) async {
  final p = SaremasProvider();
  await p.resumeEvaluation(ActiveSaremasEvaluation.fromJson({
    'saremasEvaluationId': 'e1',
    'evaluationDate': '2026-12-28T10:00:00',
    'teamId': 't1',
    'coachId': 'c1',
    'state': 'Active',
    'handMode': mode,
    'hand': hand,
    'athletes': [
      {'athleteId': 'a1', 'athleteName': 'Atleta'},
    ],
    'throws': <dynamic>[],
  }));
  return p;
}

void main() {
  late List<Map<String, dynamic>> sent;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await OfflineOutbox.instance.resetForTests();
    sent = [];
    OfflineOutbox.sender = (m, u, h, b) async {
      sent.add(jsonDecode(b) as Map<String, dynamic>);
      return http.Response('{"success":true,"data":true}', 200);
    };
  });
  tearDown(() => OfflineOutbox.sender = null);

  test('Con ambas manos siguen siendo 28 lanzamientos y se elige la mano en cada uno', () async {
    final p = await _start('elegir');
    expect(p.totalShotsCount, 28);
    p.setCourtPosition(const Offset(3.9, 7.5));
    p.setScore(4);
    expect(p.canGoNext, isFalse, reason: 'falta la mano');
    p.setThrowHand(EvaluationHandSetup.left);
    expect(p.canGoNext, isTrue);

    expect(await p.nextShot(), isNull);
    expect(p.currentThrowNumber, 2);
    expect(p.needsHand, isTrue, reason: 'vuelve a preguntar');
    expect(sent.single['hand'], 'izquierda');
    expect(sent.single['status'], true, reason: 'la API espera un booleano');
  });

  test('Corregir la mano reemplaza el lanzamiento, no agrega otro', () async {
    final p = await _start('elegir');
    p.setCourtPosition(const Offset(3.9, 7.5));
    p.setThrowHand(EvaluationHandSetup.left);
    p.setScore(4);
    await p.nextShot();
    p.previousShot();
    expect(p.currentHand, EvaluationHandSetup.left);
    p.setThrowHand(EvaluationHandSetup.right);
    await p.nextShot();
    expect(p.completedThrows, hasLength(1));
    expect(p.throwsForHand(EvaluationHandSetup.right), hasLength(1));
  });

  test('Si el servidor rechaza el lanzamiento, avisa y no avanza', () async {
    final p = await _start('una', hand: 'derecha');
    OfflineOutbox.sender = (m, u, h, b) async => http.Response('{}', 400);
    p.setCourtPosition(const Offset(3.9, 7.5));
    p.setScore(5);
    expect(await p.nextShot(), 'No se pudo guardar el lanzamiento. Inténtalo de nuevo.');
    expect(p.currentThrowNumber, 1);
    expect(p.completedThrows, isEmpty);
    expect(p.currentScore, 5, reason: 'conserva lo calificado para reintentar');
  });

  test('Sin conexión el lanzamiento queda en el teléfono y avanza', () async {
    final p = await _start('una', hand: 'derecha');
    OfflineOutbox.sender = (m, u, h, b) async => throw http.ClientException('sin red');
    p.setCourtPosition(const Offset(3.9, 7.5));
    p.setScore(5);
    expect(await p.nextShot(), isNull);
    expect(p.currentThrowNumber, 2);
    expect(OfflineOutbox.instance.pendingCount, 1);
  });

  test('Las simultáneas anteriores se continúan con 56 lanzamientos', () async {
    final p = await _start('ambas');
    expect(p.totalShotsCount, 56);
    expect(p.needsHand, isFalse);
  });

  testWidgets('El selector de SAREMAS ofrece ambas sin duplicar; fuerza sigue igual', (tester) async {
    Future<void> show(bool perThrow) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: EvaluationHandSelector(
              value: perThrow ? EvaluationHandSetup.bothPerThrow : EvaluationHandSetup.bothHands,
              zones: perThrow ? 28 : 36,
              choosePerThrow: perThrow,
              onChanged: (_) {},
            ),
          ),
        ));
    await show(true);
    expect(find.text('Mano por defecto'), findsOneWidget);
    expect(find.textContaining('56'), findsNothing);
    await show(false);
    expect(find.text('72 lanz.'), findsOneWidget);
  });

  testWidgets('La pregunta de la mano cabe en celular y en tablet', (tester) async {
    for (final w in [320.0, 834.0]) {
      tester.view.physicalSize = Size(w, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      String? picked;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ThrowHandPicker(value: null, onChanged: (h) => picked = h, rightThrows: 4, leftThrows: 3),
        ),
      ));
      await tester.tap(find.text('Izquierda'));
      expect(picked, EvaluationHandSetup.left);
      expect(tester.takeException(), isNull);
    }
  });
}
