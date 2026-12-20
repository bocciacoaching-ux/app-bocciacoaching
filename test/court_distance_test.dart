import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/data/models/effectiveness.dart';
import 'package:boccia_coaching_app/data/models/section_setup.dart';
import 'package:boccia_coaching_app/modules/coach/widgets/section_setup_widgets.dart';

void main() {
  test('distancia lineal y diagonal a la blanca (igual que la API)', () {
    const s = SectionSetup(box: 3, jackX: 420, jackY: 650);
    expect(s.linearMeters, 6.5);
    expect(s.diagonalMeters, 6.7);
    expect(const SectionSetup(box: 3, jackX: 250, jackY: 400).diagonalMeters, 4.0);
    expect(const SectionSetup(jackX: 300, jackY: 600).diagonalMeters, 6.0);
    expect(const SectionSetup(box: 3).diagonalMeters, isNull);
  });

  test('la blanca viaja en el JSON', () {
    final s = SectionSetup.fromJson({'box': 4, 'jackX': 350, 'jackY': 500});
    expect(s.hasJack, isTrue);
    expect(s.toJson()['jackY'], 500);
    expect(s.copyWith(clearJack: true).hasJack, isFalse);
  });

  test('individual: la roja sale del cajón 3 y la azul del 4', () {
    const v = SectionSetup(modality: 'individual', box: 3, ballColor: 'roja');
    expect(withBallColor(v, 'azul').box, 4);
    expect(withBallColor(withBallColor(v, 'azul'), 'roja').box, 3);
    expect(withBox(v, 4).ballColor, 'azul');
    expect(withBox(v, 3).ballColor, 'roja');
    // Al pasar a individual se alinean cajón y color.
    expect(withModalityRule(const SectionSetup(modality: 'pares', box: 2, ballColor: 'azul'), 'individual').box, 4);
    expect(withModalityRule(const SectionSetup(), 'individual').ballColor, 'roja');
    // En pares el cajón no cambia el color.
    expect(withBox(const SectionSetup(modality: 'pares', ballColor: 'roja'), 4).ballColor, 'roja');
  });

  test('sorteo: la blanca va a la distancia donde el atleta rinde menos', () {
    const profile = DistanceProfile(
      points: [DistancePoint(8.5, 4, 10, 0), DistancePoint(3, 4, 90, 100)],
      weakest: [8.5],
    );
    const v = SectionSetup(modality: 'individual', box: 3, ballColor: 'roja');
    for (var seed = 0; seed < 20; seed++) {
      final d = drawJack(v, profile, math.Random(seed));
      expect(d.fromEvaluations, isTrue);
      expect((d.setup.diagonalMeters! - 8.5).abs(), lessThanOrEqualTo(0.2));
      expect(d.setup.jackX! % 50, 0);
      expect(d.setup.jackY! % 50, 0);
      expect(d.setup.meters, d.setup.diagonalMeters);
    }
    // Sin evaluaciones: entre 2,5 y 8,5 m.
    final free = drawJack(v, null, math.Random(1));
    expect(free.fromEvaluations, isFalse);
    expect(free.setup.diagonalMeters!, inInclusiveRange(2.3, 8.7));
  });
}
