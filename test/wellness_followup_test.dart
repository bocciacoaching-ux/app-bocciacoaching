import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boccia_coaching_app/data/models/wellness.dart';
import 'package:boccia_coaching_app/modules/wellness/wellness_followup.dart';
import 'package:boccia_coaching_app/modules/wellness/widgets/wellness_follow_up_sheet.dart';

const _shoulder =
    WellnessPainArea(id: 'deltoides_der_f', name: 'Deltoides anterior derecho');
const _calfL = WellnessPainArea(id: 'gemelo_izq', name: 'Gemelo izquierdo');
const _calfR = WellnessPainArea(id: 'gemelo_der', name: 'Gemelo derecho');
const _quadR =
    WellnessPainArea(id: 'cuadriceps_der', name: 'Cuadriceps derecho');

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

  group('Bandera del dolor', () {
    test('ruta roja', () {
      const f = WellnessFollowUp(
        painAreas: [_shoulder],
        painSide: PainSide.unilateral,
        painIntensity: 6,
        painNature: [PainNature.sharp],
        painBehavior: PainBehavior.duringMovement,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.red);
      expect(painFlagMessage(FollowUpFlag.red),
          'Bandera roja: evaluación clínica recomendada');
    });

    test('ruta roja exige intensidad > 5', () {
      const f = WellnessFollowUp(
        painAreas: [_quadR],
        painSide: PainSide.unilateral,
        painIntensity: 5,
        painNature: [PainNature.burning],
        painBehavior: PainBehavior.atRest,
      );
      // Sin ruta roja, pero con descriptores de alarma → precaución.
      expect(evaluatePainFlag(f), FollowUpFlag.caution);
    });

    test('ruta verde (DOMS)', () {
      const f = WellnessFollowUp(
        painAreas: [_calfL, _calfR],
        painSide: PainSide.bilateral,
        painIntensity: 3,
        painNature: [PainNature.heaviness],
        painBehavior: PainBehavior.coldImproves,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.green);
    });

    test('ruta verde exige intensidad < 5', () {
      const f = WellnessFollowUp(
        painAreas: [_calfL, _calfR],
        painSide: PainSide.bilateral,
        painIntensity: 5,
        painNature: [PainNature.heaviness],
        painBehavior: PainBehavior.coldImproves,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.none);
    });

    test('articulación unilateral > 4 → precaución', () {
      const f = WellnessFollowUp(
        painAreas: [_shoulder],
        painSide: PainSide.unilateral,
        painIntensity: 5,
        painNature: [PainNature.stiffness],
        painBehavior: PainBehavior.onPressure,
      );
      expect(evaluatePainFlag(f), FollowUpFlag.caution);
      // Músculo (no articulación) con la misma intensidad: sin bandera.
      expect(
          evaluatePainFlag(const WellnessFollowUp(
            painAreas: [_quadR],
            painSide: PainSide.unilateral,
            painIntensity: 5,
            painNature: [PainNature.stiffness],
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

    test('lado sugerido según las zonas', () {
      expect(suggestPainSide(const [_shoulder]), PainSide.unilateral);
      expect(suggestPainSide(const [_calfL, _calfR]), PainSide.bilateral);
      expect(suggestPainSide(const []), isNull);
    });
  });

  group('Alertas del entrenador', () {
    test('texto detallado, la bandera roja primero', () {
      const f = WellnessFollowUp(
        painAreas: [_shoulder],
        painSide: PainSide.unilateral,
        painIntensity: 6,
        painNature: [PainNature.sharp],
        painBehavior: PainBehavior.duringMovement,
        stressSources: [StressSource.sport],
      );
      final alerts = followUpAlerts(f);
      expect(alerts.first.flag, FollowUpFlag.red);
      expect(
          alerts.first.text,
          'Reporta dolor unilateral en Deltoides anterior derecho (6/10) · '
          'Punzante · Interrumpe el lanzamiento — evaluación clínica '
          'recomendada');
      expect(alerts.last.text, 'Fuente de tensión: Presión deportiva');
    });
  });

  group('JSON', () {
    test('ida y vuelta, y valores desconocidos ignorados', () {
      const f = WellnessFollowUp(
        painAreas: [_shoulder],
        painSide: PainSide.unilateral,
        painIntensity: 6,
        painNature: [PainNature.sharp, PainNature.burning],
        painBehavior: PainBehavior.atRest,
        fatigueType: FatigueType.mentalFog,
        stressSources: [StressSource.health],
      );
      final json = f.toJson();
      expect(json['painSide'], 'unilateral');
      expect(json['painNature'], ['sharp', 'burning']);
      final back = WellnessFollowUp.fromJson(json);
      expect(back.toJson(), json);

      final odd = WellnessFollowUp.tryParse({
        'painNature': ['sharp', 'raro'],
        'painSide': 'otro',
        'painIntensity': 99,
      })!;
      expect(odd.painNature, [PainNature.sharp]);
      expect(odd.painSide, isNull);
      expect(odd.painIntensity, 10);
      expect(WellnessFollowUp.tryParse(null), isNull);
      expect(WellnessFollowUp.tryParse({}), isNull);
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
        'followUp': {'painIntensity': 7, 'painSide': 'bilateral'},
      });
      expect(a.followUp?.painIntensity, 7);
      expect(a.toJson()['followUp'],
          {'painIntensity': 7, 'painSide': 'bilateral'});
    });

    test('pruneFollowUp quita las ramas que ya no aplican', () {
      const f = WellnessFollowUp(
        painIntensity: 4,
        fatigueType: FatigueType.lowEnergy,
        stressSources: [StressSource.sport],
      );
      final p = pruneFollowUp(f, {FollowUpBranch.stress});
      expect(p.painIntensity, isNull);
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
