import 'dart:convert';

import 'package:boccia_coaching_app/core/offline/offline_outbox.dart';
import 'package:boccia_coaching_app/data/models/active_saremas_evaluation.dart';
import 'package:boccia_coaching_app/data/models/saremas_plan.dart';
import 'package:boccia_coaching_app/data/providers/saremas_provider.dart';
import 'package:boccia_coaching_app/shared/widgets/saremas_score_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('cada porcentaje tiene su equivalente de 0 a 5 y vuelve igual', () {
    expect(saremasScore(0), 0);
    expect(saremasScore(75), 3.75);
    expect(saremasScore(100), 5);
    for (var p = 0; p <= 100; p++) {
      expect(saremasPercent(saremasScore(p)), p);
    }
  });

  test('se envía el valor exacto y el entero, y al continuar se recupera el exacto', () async {
    SharedPreferences.setMockInitialValues({});
    await OfflineOutbox.instance.resetForTests();
    Map<String, dynamic>? sent;
    OfflineOutbox.sender = (m, u, h, b) async {
      sent = jsonDecode(b) as Map<String, dynamic>;
      return http.Response('{"success":true,"data":true}', 200);
    };
    addTearDown(() => OfflineOutbox.sender = null);

    final p = SaremasProvider();
    await p.resumeEvaluation(ActiveSaremasEvaluation.fromJson({
      'saremasEvaluationId': 'e1', 'evaluationDate': '2026-12-28T10:00:00', 'teamId': 't', 'coachId': 'c',
      'handMode': 'una', 'hand': 'derecha',
      'athletes': [
        {'athleteId': 'a1', 'athleteName': 'Atleta'},
      ],
      'throws': [
        {
          'throwNumber': 1, 'diagonal': 'Roja', 'technicalComponent': 'Salida', 'scoreObtained': 4,
          'scoreValue': 3.75, 'athleteId': 'a1', 'hand': 'derecha', 'positionX': 3.0, 'positionY': 7.5,
        },
      ],
    }));
    expect(p.completedThrows.single.scoreObtained, 3.75);

    p.setScore(saremasScore(52));
    expect(p.canGoNext, isTrue, reason: 'por encima de 40% la observación es opcional');
    await p.nextShot();
    expect(sent!['scoreValue'], 2.6);
    expect(sent!['scoreObtained'], 3);

    p.setScore(saremasScore(40));
    expect(p.canGoNext, isFalse, reason: 'con 2 o menos la observación es obligatoria');
  });

  testWidgets('el control y el tutorial funcionan en celular', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    double? value;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (_, set) => SaremasScoreSlider(
              component: 'Arrimar',
              rubric: saremasComponent('Arrimar').defaultRubric,
              value: value,
              onChanged: (v) => set(() => value = v),
            ),
          ),
        ),
      ),
    ));
    expect(find.text('—'), findsOneWidget, reason: 'empieza sin calificar');

    // Tocar el extremo izquierdo también califica (0%).
    final box = tester.getRect(find.byType(Slider));
    await tester.tapAt(Offset(box.left + 14, box.center.dy));
    await tester.pumpAndSettle();
    expect(value, 0);

    await tester.tapAt(box.center);
    await tester.pumpAndSettle();
    expect(value, closeTo(2.5, 0.1));

    await tester.tap(find.text('80%'));
    await tester.pumpAndSettle();
    expect(value, 4);

    await tester.tap(find.text('Tutorial'));
    await tester.pumpAndSettle();
    expect(find.text('Cómo calificar: Arrimar'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Cómo calificar: Arrimar'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
