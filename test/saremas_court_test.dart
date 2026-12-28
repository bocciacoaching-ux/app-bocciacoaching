import 'dart:convert';
import 'dart:io';

import 'package:boccia_coaching_app/core/offline/offline_outbox.dart';
import 'package:boccia_coaching_app/data/models/active_saremas_evaluation.dart';
import 'package:boccia_coaching_app/data/models/saremas_plan.dart';
import 'package:boccia_coaching_app/data/models/saremas_salida.dart';
import 'package:boccia_coaching_app/data/providers/saremas_provider.dart';
import 'package:boccia_coaching_app/modules/shared/widgets/saremas_court.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _white = Offset(3.8, 7.4);

/// Bola de color en el centro del cono de tiro del rival, a [gapCm] borde a borde.
Offset _blocking(double gapCm, {String diagonal = 'Roja'}) {
  final eye = boxPoint(rivalBox(diagonal));
  final dir = (eye - _white) / (eye - _white).distance;
  return _white + dir * (gapCm / 100 + kBallDiameterM);
}

int _score(Offset color, {String diagonal = 'Roja'}) =>
    SalidaResult.of(white: _white, color: color, diagonal: diagonal).score;

ActiveSaremasEvaluation _active({List<Map<String, dynamic>> throws = const []}) => ActiveSaremasEvaluation.fromJson({
      'saremasEvaluationId': 'e1',
      'evaluationDate': '2026-12-28T10:00:00',
      'teamId': 't1',
      'coachId': 'c1',
      'state': 'Active',
      'handMode': 'una',
      'hand': 'derecha',
      'athletes': [
        {'athleteId': 'a1', 'athleteName': 'Atleta'},
      ],
      'throws': throws,
    });

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void _screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('Calificación de la salida', () {
    test('si bloquea, depende de la distancia', () {
      final table = {0.0: 5, 5.0: 5, 10.0: 5, 10.1: 4, 20.0: 4, 20.1: 3, 30.0: 3, 30.1: 2, 40.0: 2, 40.1: 1, 50.0: 1, 50.1: 0, 80.0: 0};
      table.forEach((gap, score) {
        for (final d in ['Roja', 'Azul']) {
          expect(_score(_blocking(gap, diagonal: d), diagonal: d), score, reason: '$gap cm, diagonal $d');
        }
      });
    });

    test('cerca pero sin bloquear vale 0', () {
      expect(_score(_white + const Offset(0.12, 0)), 0, reason: 'al lado');
      expect(_score(_white + const Offset(0.02, 0.12)), 0, reason: 'detrás de la blanca');
    });

    test('bloquea por completo si tapa más de 2/3 de la blanca', () {
      // Desde cada esquina del cono, corriendo la bola hacia afuera.
      final (a, b) = boxFront(rivalBox('Roja'));
      for (final (corner, out) in [(a, 1.0), (b, -1.0)]) {
        final dir = (corner - _white) / (corner - _white).distance;
        final side = Offset(-dir.dy, dir.dx) * out;
        final ball = _white + dir * (0.05 + kBallDiameterM);
        expect(_score(ball + side * (kBallDiameterM * 0.28)), 5, reason: 'esquina $corner');
        expect(_score(ball + side * (kBallDiameterM * 0.40)), 0, reason: 'esquina $corner');
      }
    });

    test('todo el cono bloquea, no solo la recta del centro', () {
      for (final d in ['Roja', 'Azul']) {
        final (a, b) = boxFront(rivalBox(d));
        for (var i = 0; i <= 10; i++) {
          final to = Offset.lerp(a, b, i / 10)!;
          final ball = _white + (to - _white) / (to - _white).distance * (0.35 + kBallDiameterM);
          expect(_score(ball, diagonal: d), 2, reason: 'diagonal $d, punto $i');
        }
      }
    });

    test('el cono va de los bordes de la blanca a las esquinas del box rival', () {
      for (final (d, left) in [('Roja', 2.0), ('Azul', 3.0)]) {
        final c = rivalCone(_white, d);
        expect(c[1], Offset(left, kThrowLineM));
        expect(c[2], Offset(left + 1, kThrowLineM));
        expect(c[0].dx, lessThan(c[3].dx), reason: 'los lados no se cruzan');
        for (final e in [c[0], c[3]]) {
          expect((e - _white).distance, closeTo(kBallDiameterM / 2, 1e-9));
        }
      }
    });

    test('el centro del cono sale del box del rival: 4 para la roja y 3 para la azul', () {
      expect(boxPoint(rivalBox('Roja')).dx, 2.5);
      expect(boxPoint(rivalBox('Azul')).dx, 3.5);
    });

    test('dos bolas no se enciman', () {
      final c = SalidaResult.separate(_white, _white + const Offset(0, -0.02));
      expect((c - _white).distance, closeTo(kBallDiameterM, 1e-9));
    });
  });

  test('las zonas son las de la prueba de control de fuerza', () {
    final shots = jsonDecode(File('assets/data/test.force.json').readAsStringSync()) as List<dynamic>;
    for (final s in shots) {
      expect(forceZoneMeters(s['boxNumber'] as int), (s['targetDistance'] as num).toDouble());
    }
    expect(forceZoneAt(7.5), 8);
    expect(forceZoneY(18), kCourtLengthM);
  });

  group('Grupos de posición', () {
    test('prueba estándar: se marca antes del 1, 8, 15 y 22', () {
      final plan = SaremasPlan.standard();
      final first = [
        for (var g = 0; plan.positionThrows(g).isNotEmpty; g++) plan.positionThrows(g).first,
      ];
      expect(first, [1, 8, 15, 22]);
      expect(plan.positionGroup(7), isNull, reason: 'penal');
      expect(plan.positionThrowsLabel(0), '1–6');
      expect(plan.positionThrowsLabel(3), '22–27');
    });

    test('prueba propia con un penal en medio y un grupo incompleto', () {
      final plan = SaremasPlan(items: [
        for (final (i, c) in ['Salida', 'Romper', 'Penal', 'Arrimar', 'Romper', 'Arrimar', 'Romper', 'Apoyar'].indexed)
          SaremasPlanItem(number: i + 1, component: c, diagonal: 'Roja'),
      ]);
      expect(plan.positionThrowsLabel(0), '1–2, 4–7');
      expect(plan.positionThrows(1), [8]);
    });
  });

  group('Evaluación', () {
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

    test('pide la posición, califica la salida y vuelve a pedirla en el 8', () async {
      final p = SaremasProvider();
      await p.resumeEvaluation(_active());
      expect(p.needsPosition, isTrue);
      p.setCourtPosition(const Offset(3.9, 7.5));
      expect(p.needsPosition, isFalse);

      p.placeWhiteBall(_white);
      expect(p.canGoNext, isFalse, reason: 'falta la bola de color');
      p.placeColorBall(_blocking(15));
      expect(p.currentScore, 4);
      await p.nextShot();
      expect(sent.single['scoreObtained'], 4);
      expect(sent.single['positionX'], 3.9);
      expect(sent.single['positionY'], 7.5);
      expect(sent.single['estimatedDistance'], closeTo(0.15, 0.001));

      for (var n = 2; n <= 7; n++) {
        expect(p.needsPosition, isFalse, reason: 'lanzamiento $n');
        p.setScore(5);
        await p.nextShot();
      }
      expect(sent.last.containsKey('positionX'), isFalse, reason: 'el penal no la usa');
      expect(p.currentThrowNumber, 8);
      expect(p.needsPosition, isTrue);
    });

    test('al mover la blanca se recalcula', () async {
      final p = SaremasProvider();
      await p.resumeEvaluation(_active());
      p.setCourtPosition(const Offset(3.9, 7.5));
      p.placeWhiteBall(_white);
      p.placeColorBall(_blocking(5));
      expect(p.currentScore, 5);
      p.placeWhiteBall(_white + const Offset(1, 0));
      expect(p.currentScore, 0);
    });

    test('al continuar recuerda la posición ya marcada', () async {
      final p = SaremasProvider();
      await p.resumeEvaluation(_active(throws: [
        {
          'throwNumber': 1, 'diagonal': 'Roja', 'technicalComponent': 'Salida', 'scoreObtained': 5,
          'athleteId': 'a1', 'hand': 'derecha', 'positionX': 3.2, 'positionY': 8.0,
        },
      ]));
      expect(p.currentThrowNumber, 2);
      expect(p.needsPosition, isFalse);
      expect(p.currentPosition, const Offset(3.2, 8.0));
    });
  });

  group('Pantallas', () {
    testWidgets('el toque se traduce a metros, de pie y acostada', (tester) async {
      _screen(tester, const Size(1300, 1400));
      for (final horizontal in [false, true]) {
        Offset? tapped;
        await tester.pumpWidget(_host(Center(
          child: SizedBox(
            width: horizontal ? 1270 : 620,
            child: SaremasCourtView(
              horizontal: horizontal,
              diagonal: 'Roja',
              semanticLabel: 'cancha',
              onTap: (m) => tapped = m,
            ),
          ),
        )));
        // 100 px por metro, con 10 px de margen: el punto (5 m, 9 m).
        final origin = tester.getTopLeft(find.byType(SaremasCourtView));
        await tester.tapAt(origin + (horizontal ? const Offset(910, 110) : const Offset(510, 910)));
        expect(tapped!.dx, closeTo(5, 0.01), reason: 'horizontal: $horizontal');
        expect(tapped!.dy, closeTo(9, 0.01), reason: 'horizontal: $horizontal');
      }
    });

    testWidgets('marcar la posición se ajusta a una zona y cabe en todos los tamaños', (tester) async {
      for (final size in const [Size(320, 640), Size(834, 1100), Size(1440, 900)]) {
        _screen(tester, size);
        Offset? done;
        await tester.pumpWidget(_host(CourtPositionPicker(
          key: ValueKey(size),
          diagonal: 'Roja',
          throwsLabel: '1–6',
          nextAt: 8,
          hasPenalty: true,
          onConfirm: (p) => done = p,
        )));
        expect(find.text('Sin marcar'), findsOneWidget);
        await tester.tapAt(tester.getCenter(find.byType(SaremasCourtView)));
        await tester.pump();
        await tester.ensureVisible(find.text('Confirmar posición'));
        await tester.tap(find.text('Confirmar posición'));
        // El centro de la cancha está a 6,25 m: la zona más cercana es la 6 (4 m).
        expect(done!.dy, isIn([forceZoneY(5), forceZoneY(6)]), reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });

    testWidgets('la salida: primero la blanca y luego la bola de color', (tester) async {
      for (final size in const [Size(320, 900), Size(834, 1100)]) {
        _screen(tester, size);
        Offset? white, color;
        await tester.pumpWidget(_host(SingleChildScrollView(
          key: ValueKey(size),
          child: StatefulBuilder(
            builder: (_, set) => Column(children: [
              SalidaCourt(
                diagonal: 'Roja',
                white: white,
                color: color,
                onWhite: (m) => set(() => white = m),
                onColor: (m) => set(() => color = m),
              ),
              SalidaScoreCard(
                diagonal: 'Roja',
                score: null,
                result: white == null || color == null
                    ? null
                    : SalidaResult.of(white: white!, color: color!, diagonal: 'Roja'),
              ),
            ]),
          ),
        )));
        expect(find.text('Toca la cancha donde quedó la bola blanca.'), findsOneWidget);
        await tester.tapAt(tester.getCenter(find.byType(SaremasCourtView)));
        await tester.pump();
        expect(white, isNotNull);
        expect(find.text('Toca donde quedó la bola de color.'), findsOneWidget);
        await tester.tapAt(tester.getCenter(find.byType(SaremasCourtView)) + const Offset(-40, -40));
        await tester.pump();
        expect((color! - white!).distance, lessThan(0.62), reason: 'la vista se acerca a la blanca');
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });
  });
}
