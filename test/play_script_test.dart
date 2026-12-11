import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/data/models/play_script.dart';

void main() {
  PlayScript sample() => PlayScript.tryParse('''
{
  "description": "La azul tapa y la roja entra aérea",
  "balls": [
    {"id": "j1", "color": "blanca", "x": 9, "y": 2.3},
    {"id": "a1", "color": "azul", "x": 8, "y": 2.45}
  ],
  "throws": [
    {"id": "t1", "color": "roja", "box": 3, "kind": "golpea", "toX": 8, "toY": 2.4,
     "hits": [{"ballId": "a1", "toX": 9.5, "toY": 3.5}]},
    {"id": "t2", "color": "roja", "box": 3, "kind": "aerea", "toX": 8.8, "toY": 2.5,
     "hits": [{"ballId": "t1", "toX": 8.2, "toY": 1.8}]}
  ]
}''')!;

  test('lee la jugada y sabe dónde está cada bola antes de cada lanzamiento', () {
    final p = sample();
    expect(p.balls.length, 2);
    expect(p.throws[0].from, const Offset(2.5, 2.5));
    expect(p.positionsBefore(0)['a1'], const Offset(8, 2.45));
    expect(p.positionsBefore(1)['a1'], const Offset(9.5, 3.5)); // la golpeó el lanzamiento 1
    expect(p.positionsBefore(1)['t1'], const Offset(8, 2.4));
    expect(p.ballLabel('t1'), 'Roja (lanz. 1)');
    expect(p.ballLabel('j1'), 'Blanca');
  });

  test('al borrar un lanzamiento se renumeran y se quitan los golpes huérfanos', () {
    final p = sample();
    p.throws.removeAt(0);
    p.renumber();
    expect(p.throws.single.id, 't1');
    expect(p.throws.single.hits, isEmpty); // golpeaba a la bola borrada
  });

  test('fuera de la cancha se ajusta y vacía no se guarda', () {
    final p = PlayScript.tryParse('{"balls":[{"id":"j1","color":"blanca","x":40,"y":-2}],"throws":[]}')!;
    expect(p.balls.single.at, const Offset(12.5, 0));
    expect(PlayScript().encode(), isNull);
    expect(PlayScript.tryParse('no es json'), isNull);
    expect(PlayScript.tryParse(sample().encode())!.throws.length, 2);
  });

  test('elementos, punto de paso, montar y zona de éxito', () {
    final p = PlayScript.tryParse('''
{
  "elements": [
    {"id": "e1", "type": "zona", "x": 9.3, "y": 2, "r": 0.6},
    {"id": "e2", "type": "obstaculo", "x": 6.2, "y": 1.2, "x2": 6.2, "y2": 2.6},
    {"id": "e3", "type": "cono", "x": 4.6, "y": 3.9}
  ],
  "balls": [{"id": "a1", "color": "azul", "x": 8.3, "y": 2.3}],
  "throws": [
    {"id": "t1", "color": "roja", "box": 3, "kind": "golpea", "toX": 9.2, "toY": 2.1, "viaX": 5.4, "viaY": 3.4,
     "successZoneId": "e1", "hits": [{"ballId": "a1", "toX": 9.7, "toY": 3.5}]},
    {"id": "t2", "color": "roja", "box": 3, "kind": "montar", "toX": 9.7, "toY": 3.5, "onBallId": "a1"}
  ]
}''')!;
    expect(p.zones.single.contains(const Offset(9.2, 2.1)), isTrue);
    expect(p.throws[0].kind, 'desplaza'); // 'golpea' de la versión anterior
    expect(p.throws[0].via, const Offset(5.4, 3.4));
    expect(p.throws[1].onBallId, 'a1');
    expect(p.elements[1].end, const Offset(6.2, 2.6));
    // Al borrar la zona se quita la condición de éxito.
    p.elements.removeAt(0);
    p.renumber();
    expect(p.throws[0].successZoneId, isNull);
    expect(PlayScript.tryParse(p.encode())!.elements.length, 2);
  });
}
