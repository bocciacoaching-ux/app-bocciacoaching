import 'dart:ui' show Offset;

import 'package:boccia_coaching_app/data/models/play_adapt.dart';
import 'package:boccia_coaching_app/data/models/play_script.dart';
import 'package:boccia_coaching_app/data/models/section_setup.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jugada del banco: roja desde el cajón 3, blanca a 7 m en el mismo lado (propia),
/// azul rival desde el cajón 4.
PlayScript play() => PlayScript.tryParse('''
{
  "elements": [{"id": "e1", "type": "zona", "x": 9.5, "y": 2.0, "r": 0.6}],
  "balls": [{"id": "j", "color": "blanca", "x": 9.5, "y": 2.0}, {"id": "a1", "color": "azul", "x": 9.0, "y": 2.3}],
  "throws": [
    {"id": "t1", "color": "roja", "box": 3, "kind": "desplaza", "toX": 9.2, "toY": 2.1,
     "hits": [{"ballId": "a1", "toX": 10.0, "toY": 2.6}]},
    {"id": "t2", "color": "azul", "box": 4, "kind": "rodando", "toX": 9.4, "toY": 2.4}
  ]
}''')!;

void close(Offset a, Offset b) {
  expect((a - b).distance, lessThan(0.011), reason: '$a ≠ $b');
}

void main() {
  test('sin montaje la jugada queda igual', () {
    final p = play();
    expect(identical(p.adaptTo(SectionSetup.empty), p), isTrue);
  });

  test('la blanca va donde la ubicó el entrenador y todo se traslada con ella', () {
    // Blanca a 5 m de la línea, 1,5 m del borde (mismo lado del cajón 3: propia).
    final a = play().adaptTo(const SectionSetup(box: 3, ballColor: 'roja', jackX: 150, jackY: 500));
    close(a.jackAt!, const Offset(7.5, 1.5));
    close(a.balls[1].at, const Offset(7.0, 1.8)); // azul: misma separación
    close(a.elements.single.at, const Offset(7.5, 1.5)); // zona sobre la blanca
    close(a.throws[0].to, const Offset(7.2, 1.6));
    expect(a.throws[0].box, 3);
    expect(a.throws[1].box, 4);
  });

  test('diagonal contraria: la jugada se refleja a lo ancho', () {
    // Blanca abajo (y = 4,5) con el atleta en el cajón 3 (arriba): contraria.
    final a = play().adaptTo(const SectionSetup(box: 3, ballColor: 'roja', jackX: 450, jackY: 700));
    close(a.jackAt!, const Offset(9.5, 4.5));
    // La azul estaba 0,3 m más abajo de la blanca; reflejada queda 0,3 m más arriba.
    close(a.balls[1].at, const Offset(9.0, 4.2));
    close(a.throws[0].hits.single.to, const Offset(10.0, 3.9));
  });

  test('con azul en el cajón 4 se cambian los colores y los cajones', () {
    final a = play().adaptTo(const SectionSetup(modality: 'individual', ballColor: 'azul', box: 4));
    expect(a.throws[0].color, 'azul');
    expect(a.throws[0].box, 4);
    expect(a.throws[1].color, 'roja');
    expect(a.balls[1].color, 'roja');
    // Sin blanca ubicada: la jugada conserva la diagonal propia del cajón 4 (abajo).
    expect(a.jackAt!.dy, greaterThan(3));
  });

  test('distancia larga sin blanca ubicada: la blanca pasa a 8,5 m', () {
    final a = play().adaptTo(const SectionSetup(box: 3, distance: 'larga'));
    expect(a.jackAt!.dx, closeTo(11.0, 0.01));
    expect(a.jackAt!.dy, closeTo(2.0, 0.01));
  });

  test('propulsión sin blanca: la bola del atleta cae donde el entrenador ubicó la blanca', () {
    // Fuerza: dos lanzamientos a conos a 4 m y a 6 m desde el cajón 3.
    final p = PlayScript.tryParse('''
{
  "elements": [{"id": "e1", "type": "cono", "x": 6.5, "y": 2.5}, {"id": "e2", "type": "cono", "x": 8.5, "y": 2.5}],
  "balls": [],
  "throws": [
    {"id": "t1", "color": "roja", "box": 3, "kind": "rodando", "toX": 6.5, "toY": 2.5},
    {"id": "t2", "color": "roja", "box": 3, "kind": "rodando", "toX": 8.5, "toY": 2.5}
  ]
}''')!;
    final a = p.adaptTo(const SectionSetup(box: 3, ballColor: 'roja', jackX: 200, jackY: 500));
    close(a.throws[0].to, const Offset(7.5, 2.0));
    close(a.throws[1].to, const Offset(9.5, 2.0)); // conserva los 2 m entre lanzamientos
    close(a.elements[1].at, const Offset(9.5, 2.0));
    // Solo distancia: el primer lanzamiento pasa a 8,5 m (larga).
    final b = p.adaptTo(const SectionSetup(box: 3, distance: 'larga'));
    expect(b.throws[0].toX, closeTo(11.0, 0.01));
    // Cajón 5 (otra mitad): sale del 5 y la jugada se ve en espejo.
    final c = p.adaptTo(const SectionSetup(box: 5, ballColor: 'roja'));
    expect(c.throws.every((t) => t.box == 5), isTrue);
    close(c.throws[0].to, const Offset(6.5, 4.5));
  });
}
