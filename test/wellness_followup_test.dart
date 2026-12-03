import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boccia_coaching_app/data/models/wellness.dart';
import 'package:boccia_coaching_app/modules/wellness/wellness_followup.dart';
import 'package:boccia_coaching_app/modules/wellness/widgets/wellness_follow_up_sheet.dart';
import 'package:boccia_coaching_app/shared/widgets/body_muscle_shapes.dart';

List<WellnessPainArea> _zones(Map<String, String> m) =>
    WellnessPainArea.fromMuscles(m);

final _shoulder =
    _zones({'deltoides_der_f': 'Deltoides anterior derecho'}).single;
final _calves = _zones(
    {'gemelo_izq': 'Gemelo izquierdo', 'gemelo_der': 'Gemelo derecho'}).single;
final _quadR = _zones({'cuadriceps_der': 'Cuadriceps derecho'}).single;
final _abs = _zones({'abdomen': 'Recto abdominal'}).single;

Map<String, int> _scores({
  int fatigue = 4,
  int sleep = 4,
  int pain = 4,
  int stress = 4,
  int mood = 4,
}) =>
    {
      'fatigue': fatigue,
      'sleep': sleep,
      'musclePain': pain,
      'stress': stress,
      'mood': mood,
    };

void main() {
  group('Disparadores', () {
    test('todo ≥ 3 → ninguna rama', () {
      expect(
          followUpBranchesForScores(
              _scores(fatigue: 3, sleep: 3, pain: 3, stress: 3, mood: 3)),
          isEmpty);
    });

    test('dolor ≤ 2 → rama de dolor', () {
      expect(
          followUpBranchesForScores(_scores(pain: 2)), {FollowUpBranch.pain});
      expect(
          followUpBranchesForScores(_scores(pain: 1)), {FollowUpBranch.pain});
    });

    test('fatiga ≤ 2 solo si dolor > 2 y sueño > 2', () {
      expect(followUpBranchesForScores(_scores(fatigue: 2)),
          {FollowUpBranch.fatigue});
      expect(followUpBranchesForScores(_scores(fatigue: 2, pain: 2)),
          {FollowUpBranch.pain});
      expect(followUpBranchesForScores(_scores(fatigue: 1, sleep: 2)), isEmpty);
    });

    test('estrés ≤ 2 o ánimo ≤ 2 → rama de estrés', () {
      expect(followUpBranchesForScores(_scores(stress: 2)),
          {FollowUpBranch.stress});
      expect(
          followUpBranchesForScores(_scores(mood: 1)), {FollowUpBranch.stress});
    });

    test('sueño ≤ 2 no agrega preguntas', () {
      expect(followUpBranchesForScores(_scores(sleep: 1)), isEmpty);
    });

    test('acepta claves en PascalCase y no dispara sin respuesta', () {
      expect(followUpBranchesForScores({'MusclePain': 2, 'Stress': 1}),
          {FollowUpBranch.pain, FollowUpBranch.stress});
      expect(followUpBranchesFor(), isEmpty);
    });
  });

  group('Zonas por músculo', () {
    test('ambos lados del mismo músculo → una zona en ambos lados', () {
      expect(_calves.id, 'gemelo');
      expect(_calves.name, 'Gemelo');
      expect(_calves.side, PainAreaSide.both);
      expect(_calves.muscleIds, ['gemelo_izq', 'gemelo_der']);
      expect(_calves.chipLabel, 'Gemelo · ambos lados');
    });

    test('un solo lado → unilateral con ese lado', () {
      expect(_shoulder.id, 'deltoides_f');
      expect(_shoulder.name, 'Deltoides anterior');
      expect(_shoulder.side, PainAreaSide.right);
      expect(_shoulder.chipLabel, 'Deltoides anterior · lado derecho');
      final left = _zones({'mano_izq_f': 'Mano izquierda (palma)'}).single;
      expect(left.side, PainAreaSide.left);
      expect(left.name, 'Mano (palma)');
      expect(left.inlineLabel, 'Mano (palma) (lado izquierdo)');
    });

    test('central → sin texto de lado', () {
      expect(_abs.side, PainAreaSide.central);
      expect(_abs.chipLabel, 'Recto abdominal');
      expect(_abs.inlineLabel, 'Recto abdominal');
    });

    test('mezcla: orden de selección, anterior y posterior por separado',
        () {
      final z = _zones({
        'deltoides_der_f': 'Deltoides anterior derecho',
        'gemelo_der': 'Gemelo derecho',
        'abdomen': 'Recto abdominal',
        'deltoides_izq_f': 'Deltoides anterior izquierdo',
        'deltoides_der_b': 'Deltoides posterior derecho',
      });
      expect(z.map((a) => a.chipLabel), [
        'Deltoides anterior · ambos lados',
        'Gemelo · lado derecho',
        'Recto abdominal',
        'Deltoides posterior · lado derecho',
      ]);
    });

    test('todos los músculos pares del mapa se emparejan', () {
      final all = [...kFrontMuscles, ...kBackMuscles];
      final zones = _zones({for (final d in all) d.id: d.label});
      for (final z in zones) {
        expect(z.side, isNot(PainAreaSide.right), reason: z.id);
        expect(z.side, isNot(PainAreaSide.left), reason: z.id);
        expect(RegExp(r'derech|izquierd').hasMatch(z.name.toLowerCase()),
            isFalse,
            reason: z.name);
        if (z.side == PainAreaSide.both) expect(z.muscleIds, hasLength(2));
      }
      expect(zones.firstWhere((z) => z.id == 'aductor').name, 'Aductores');
    });

    test('unión natural de zonas', () {
      expect(joinNatural(['A']), 'A');
      expect(joinNatural(['A', 'B']), 'A y B');
      expect(joinNatural(['A', 'B', 'C']), 'A, B y C');
      expect(painAreasText([_shoulder, _calves]),
          'Deltoides anterior (lado derecho) y Gemelo (ambos lados)');
    });
  });

  group('Bandera del dolor', () {
    test('ruta roja', () {
      final f = WellnessFollowUp(
        painAreas: [_shoulder],
        painIntensity: 6,
        painNature: const [PainNature.sharp],
        painBehavior: PainBehavior.duringMovement,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.red);
      expect(painFlagMessage(FollowUpFlag.red),
          'Bandera roja: evaluación clínica recomendada');
    });

    test('ruta roja con una zona unilateral entre zonas bilaterales', () {
      final f = WellnessFollowUp(
        painAreas: [_calves, _quadR],
        painIntensity: 7,
        painNature: const [PainNature.burning],
        painBehavior: PainBehavior.atRest,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.red);
    });

    test('sin zona unilateral no hay ruta roja (precaución)', () {
      final f = WellnessFollowUp(
        painAreas: [_calves, _abs],
        painIntensity: 8,
        painNature: const [PainNature.sharp],
        painBehavior: PainBehavior.duringMovement,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.caution);
    });

    test('ruta roja exige intensidad > 5', () {
      final f = WellnessFollowUp(
        painAreas: [_quadR],
        painIntensity: 5,
        painNature: const [PainNature.burning],
        painBehavior: PainBehavior.atRest,
      );
      // Sin ruta roja, pero con descriptores de alarma → precaución.
      expect(evaluatePainFlag(f), FollowUpFlag.caution);
    });

    test('ruta verde (DOMS): todas las zonas en ambos lados o centrales', () {
      final f = WellnessFollowUp(
        painAreas: [_calves, _abs],
        painIntensity: 3,
        painNature: const [PainNature.heaviness],
        painBehavior: PainBehavior.coldImproves,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.green);
    });

    test('ruta verde no aplica si alguna zona es unilateral', () {
      final f = WellnessFollowUp(
        painAreas: [_calves, _quadR],
        painIntensity: 3,
        painNature: const [PainNature.heaviness],
        painBehavior: PainBehavior.coldImproves,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.none);
    });

    test('ruta verde exige intensidad < 5', () {
      final f = WellnessFollowUp(
        painAreas: [_calves],
        painIntensity: 5,
        painNature: const [PainNature.heaviness],
        painBehavior: PainBehavior.coldImproves,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.none);
    });

    test('articulación unilateral > 4 → precaución', () {
      final f = WellnessFollowUp(
        painAreas: [_shoulder],
        painIntensity: 5,
        painNature: const [PainNature.stiffness],
        painBehavior: PainBehavior.onPressure,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.caution);
      // Músculo (no articulación) con la misma intensidad: sin bandera.
      expect(
          evaluatePainFlag(WellnessFollowUp(
            painAreas: [_quadR],
            painIntensity: 5,
            painNature: const [PainNature.stiffness],
            painBehavior: PainBehavior.onPressure,
          )),
          FollowUpFlag.none);
      // Articulación en ambos lados: la regla unilateral no aplica.
      final both = _zones({
        'rodilla_der': 'Rodilla derecha',
        'rodilla_izq': 'Rodilla izquierda',
      });
      expect(
          evaluatePainFlag(WellnessFollowUp(
            painAreas: both,
            painIntensity: 5,
            painNature: const [PainNature.stiffness],
            painBehavior: PainBehavior.onPressure,
          )),
          FollowUpFlag.none);
    });

    test('sin datos de dolor → none', () {
      expect(evaluatePainFlag(null), FollowUpFlag.none);
      expect(
          evaluatePainFlag(
              const WellnessFollowUp(stressSources: [StressSource.sport])),
          FollowUpFlag.none);
    });
  });

  group('Alertas del entrenador', () {
    test('texto con zonas y lados, nota aparte, la bandera roja primero', () {
      final f = WellnessFollowUp(
        painAreas: [_shoulder, _calves],
        painIntensity: 6,
        painNote: '  Más fuerte en el hombro derecho ',
        painNature: const [PainNature.sharp],
        painBehavior: PainBehavior.duringMovement,
        stressSources: const [StressSource.sport],
      );
      final alerts = followUpAlerts(f);
      expect(alerts.first.flag, FollowUpFlag.red);
      expect(
          alerts.first.text,
          'Dolor en Deltoides anterior (lado derecho) y Gemelo (ambos lados) '
          '· 6/10 · Punzante · Interrumpe el lanzamiento — evaluación '
          'clínica recomendada');
      expect(alerts.first.note, 'Más fuerte en el hombro derecho');
      expect(alerts.last.text, 'Fuente de tensión: Presión deportiva');
      expect(alerts.last.note, isNull);
    });

    test('zona central sin lado y tres zonas', () {
      final f = WellnessFollowUp(
        painAreas: [_abs, _quadR, _calves],
        painIntensity: 3,
      );
      expect(
          followUpAlerts(f).single.text,
          'Dolor en Recto abdominal, Cuadriceps (lado derecho) y Gemelo '
          '(ambos lados) · 3/10');
    });
  });

  group('JSON', () {
    test('ida y vuelta con lado por zona y nota; valores desconocidos', () {
      final f = WellnessFollowUp(
        painAreas: [_shoulder, _calves, _abs],
        painIntensity: 6,
        painNote: ' Me duele al lanzar por arriba ',
        painNature: const [PainNature.sharp, PainNature.burning],
        painBehavior: PainBehavior.atRest,
        fatigueType: FatigueType.mentalFog,
        stressSources: const [StressSource.health],
      );
      final json = f.toJson();
      expect(json.containsKey('painSide'), isFalse);
      expect(json['painNote'], 'Me duele al lanzar por arriba');
      expect(json['painAreas'], [
        {
          'id': 'deltoides_f',
          'name': 'Deltoides anterior',
          'side': 'right',
          'muscleIds': ['deltoides_der_f'],
        },
        {
          'id': 'gemelo',
          'name': 'Gemelo',
          'side': 'both',
          'muscleIds': ['gemelo_izq', 'gemelo_der'],
        },
        {
          'id': 'abdomen',
          'name': 'Recto abdominal',
          'side': 'central',
          'muscleIds': ['abdomen'],
        },
      ]);
      expect(json['painNature'], ['sharp', 'burning']);
      final back = WellnessFollowUp.fromJson(json);
      expect(back.painAreas, f.painAreas);
      expect(back.toJson(), json);

      final odd = WellnessFollowUp.tryParse({
        'painNature': ['sharp', 'raro'],
        'painSide': 'otro',
        'painIntensity': 99,
        'painNote': '   ',
      })!;
      expect(odd.painNature, [PainNature.sharp]);
      expect(odd.painNote, isNull);
      expect(odd.toJson().containsKey('painNote'), isFalse);
      expect(odd.painIntensity, 10);
      expect(WellnessFollowUp.tryParse(null), isNull);
      expect(WellnessFollowUp.tryParse({}), isNull);
      expect(WellnessFollowUp.tryParse({'painSide': 'bilateral'}), isNull);
    });

    test('formato anterior (músculos sueltos) se agrupa por zona', () {
      final f = WellnessFollowUp.fromJson({
        'painAreas': [
          {'id': 'gemelo_izq', 'name': 'Gemelo izquierdo'},
          {'id': 'gemelo_der', 'name': 'Gemelo derecho'},
          {'id': 'deltoides_der_f', 'name': 'Deltoides anterior derecho'},
        ],
        'painSide': 'bilateral',
      });
      expect(f.painAreas.map((a) => a.chipLabel),
          ['Gemelo · ambos lados', 'Deltoides anterior · lado derecho']);
    });

    test('el envío solo incluye followUp cuando tiene datos', () {
      const plain = WellnessAnswers(scores: {'fatigue': 4});
      expect(plain.toJson().containsKey('followUp'), isFalse);
      const empty =
          WellnessAnswers(scores: {'fatigue': 4}, followUp: WellnessFollowUp());
      expect(empty.toJson().containsKey('followUp'), isFalse);
      const withData = WellnessAnswers(
          scores: {'stress': 2},
          followUp: WellnessFollowUp(stressSources: [StressSource.personal]));
      expect(withData.toJson()['followUp'], {
        'stressSources': ['personal']
      });
    });

    test('WellnessAssessment lee followUp si viene y lo ignora si no', () {
      final base = {
        'dailyWellnessId': 'w1',
        'athleteId': 'a1',
        'scaleVersion': 2,
        'fatigue': 4,
        'sleep': 4,
        'musclePain': 1,
        'stress': 4,
        'mood': 4,
      };
      expect(WellnessAssessment.fromJson(base).followUp, isNull);
      final a = WellnessAssessment.fromJson({
        ...base,
        'followUp': {
          'painIntensity': 7,
          'painSide': 'bilateral',
          'painNote': 'Es general',
        },
      });
      expect(a.followUp?.painIntensity, 7);
      expect(a.toJson()['followUp'],
          {'painIntensity': 7, 'painNote': 'Es general'});
    });

    test('pruneFollowUp quita las ramas que ya no aplican', () {
      const f = WellnessFollowUp(
        painIntensity: 4,
        painNote: 'Es general',
        fatigueType: FatigueType.lowEnergy,
        stressSources: [StressSource.sport],
      );
      final p = pruneFollowUp(f, {FollowUpBranch.stress});
      expect(p.painIntensity, isNull);
      expect(p.painNote, isNull);
      expect(p.fatigueType, isNull);
      expect(p.stressSources, [StressSource.sport]);
    });
  });

  group('Hoja de seguimiento', () {
    Future<Future<WellnessFollowUp?> Function()> pumpLauncher(
        WidgetTester tester, Map<String, int> scores) async {
      WellnessFollowUp? result;
      var done = false;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await askWellnessFollowUp(context,
                      branches: followUpBranchesForScores(scores));
                  done = true;
                },
                child: const Text('Continuar'),
              ),
            ),
          ),
        ),
      ));
      return () async => done ? result : null;
    }

    testWidgets('aparece cuando el dolor es ≤ 2', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpLauncher(tester, _scores(pain: 1));
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.byType(WellnessFollowUpSheet), findsOneWidget);
      expect(find.text('Dolor muscular'), findsOneWidget);
      expect(find.text('Marcar en el mapa corporal'), findsOneWidget);
      // Enviar deshabilitado hasta marcar zona e intensidad.
      final send = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Enviar'));
      expect(send.onPressed, isNull);
      expect(find.text('Omitir'), findsNothing);
    });

    testWidgets('zonas con su lado desde el mapa, sin selector de lado',
        (tester) async {
      tester.view.physicalSize = const Size(375, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      WellnessFollowUp? result;
      final initial = WellnessFollowUp(
        painAreas: _zones({
          'deltoides_der_f': 'Deltoides anterior derecho',
          'deltoides_izq_f': 'Deltoides anterior izquierdo',
          'gemelo_der': 'Gemelo derecho',
        }),
        painIntensity: 6,
      );
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await askWellnessFollowUp(
                  context,
                  branches: {FollowUpBranch.pain},
                  initial: initial),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('¿En un lado o en ambos?'), findsNothing);
      expect(find.text('Unilateral'), findsNothing);
      expect(find.text('Deltoides anterior · ambos lados', findRichText: true),
          findsOneWidget);
      expect(find.text('Gemelo · lado derecho', findRichText: true),
          findsOneWidget);

      // Nota opcional y frase rápida.
      await tester.enterText(find.byType(TextField), 'Más fuerte al lanzar');
      await tester.tap(find.text('Es general'));
      await tester.pump();
      expect(find.text('Más fuerte al lanzar; es un dolor general'),
          findsOneWidget);

      // Quitar la zona del deltoides quita ambos lados.
      await tester.tap(find.byTooltip('Quitar Deltoides anterior · ambos lados'));
      await tester.pump();
      expect(find.text('Deltoides anterior · ambos lados', findRichText: true),
          findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
      await tester.pumpAndSettle();
      expect(result?.painAreas.single.muscleIds, ['gemelo_der']);
      expect(result?.painAreas.single.side, PainAreaSide.right);
      expect(result?.painNote, 'Más fuerte al lanzar; es un dolor general');
    });

    testWidgets('solo estrés: se puede omitir', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final read = await pumpLauncher(tester, _scores(stress: 2));
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Estrés y ánimo'), findsOneWidget);
      expect(find.text('Dolor muscular'), findsNothing);
      await tester.tap(find.text('Presión deportiva / Rendimiento'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
      await tester.pumpAndSettle();
      final result = await read();
      expect(result?.stressSources, [StressSource.sport]);
    });

    testWidgets('no aparece cuando todas las respuestas son ≥ 3',
        (tester) async {
      final read = await pumpLauncher(
          tester, _scores(fatigue: 3, sleep: 3, pain: 3, stress: 3, mood: 3));
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.byType(WellnessFollowUpSheet), findsNothing);
      final result = await read();
      expect(result?.isEmpty, isTrue);
    });
  });
}
