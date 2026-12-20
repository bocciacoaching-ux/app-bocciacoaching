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

  test('zona prohibida, flecha, texto, carambola y bola que sale', () {
    final p = PlayScript.tryParse('''
{
  "elements": [
    {"id": "e1", "type": "zona", "x": 9, "y": 2, "label": "Zona A"},
    {"id": "e2", "type": "prohibida", "x": 7, "y": 3, "r": 0.8},
    {"id": "e3", "type": "flecha", "x": 4, "y": 1, "x2": 6, "y2": 1.5},
    {"id": "e4", "type": "texto", "x": 6, "y": 5, "label": "Abrir por aquí"}
  ],
  "balls": [
    {"id": "j", "color": "blanca", "x": 9, "y": 2},
    {"id": "a1", "color": "azul", "x": 8.4, "y": 2.2},
    {"id": "a2", "color": "azul", "x": 9.6, "y": 2.4}
  ],
  "throws": [
    {"id": "t1", "color": "roja", "box": 3, "kind": "desplaza", "toX": 8.4, "toY": 2.2,
     "successZoneId": "e1", "failZoneId": "e2",
     "hits": [{"ballId": "a1", "toX": 9.5, "toY": 2.3}, {"ballId": "a2", "toX": 12.5, "toY": 2.5, "by": "a1", "out": true}]},
    {"id": "t2", "color": "roja", "box": 3, "kind": "bloquea", "toX": 6, "toY": 2.5}
  ]
}''')!;
    expect(p.forbiddenZones.single.contains(const Offset(7.2, 3.1)), isTrue);
    expect(p.elements[2].end, const Offset(6, 1.5));
    expect(p.courtLabel(p.elements[0]), 'Zona A');
    expect(p.courtLabel(p.elements[1]), 'NO VALE');
    expect(p.successText, 'Vale si tu roja queda en Zona A · no vale si queda en la zona prohibida');
    expect(p.throws[0].hits[1].by, 'a1');
    expect(p.throws[0].hits[1].out, isTrue);
    expect(p.throws[1].kind, 'bloquea');
    // La azul que salió ya no está para el segundo lanzamiento.
    expect(p.idsBefore(1), isNot(contains('a2')));
    expect(p.positionsBefore(1).containsKey('a2'), isFalse);
    // Si se quita la bola que golpeaba, la carambola la hace la lanzada.
    p.throws[0].hits.removeAt(0);
    p.renumber();
    expect(p.throws[0].hits.single.by, isNull);
    // Al borrar la zona prohibida se quita la condición.
    p.elements.removeAt(1);
    p.renumber();
    expect(p.throws[0].failZoneId, isNull);
    expect(PlayHit.edgeOf(const Offset(12.2, 3)), const Offset(12.5, 3));
    expect(PlayHit.edgeOf(const Offset(8, 0.3)), const Offset(8, 0));
  });

  test('aérea con pique, fuerza, bola lanzada que sale, medida y línea', () {
    final p = PlayScript.tryParse('''
{
  "balls": [{"id": "j", "color": "blanca", "x": 9, "y": 3}, {"id": "a1", "color": "azul", "x": 8.6, "y": 3}],
  "elements": [
    {"id": "e1", "type": "medida", "x": 9, "y": 3, "x2": 9.45, "y2": 3},
    {"id": "e2", "type": "linea", "x": 7.5, "y": 0, "x2": 7.5, "y2": 6, "label": "límite"}
  ],
  "throws": [
    {"id": "t1", "color": "roja", "box": 3, "kind": "aerea", "landX": 8.2, "landY": 2.9, "toX": 9.1, "toY": 3,
     "force": "fuerte", "hits": [{"ballId": "a1", "toX": 10, "toY": 3.4}]},
    {"id": "t2", "color": "roja", "box": 3, "kind": "rodando", "landX": 6, "landY": 3, "toX": 12.5, "toY": 4,
     "force": "media", "out": true}
  ]
}''')!;
    final t1 = p.throws[0];
    expect(t1.land, const Offset(8.2, 2.9));
    expect(t1.force, 'fuerte');
    // El pique solo vale en la aérea; "media" es el valor por defecto y no se guarda.
    expect(p.throws[1].land, isNull);
    expect(p.throws[1].force, isNull);
    expect(p.throws[1].out, isTrue);
    // La bola que salió ya no está en la cancha para el siguiente lanzamiento.
    expect(p.idsBefore(2), isNot(contains('t2')));
    expect(p.positionsBefore(2).containsKey('t2'), isFalse);
    expect(p.courtLabel(p.elements[0]), '45 cm');
    expect(p.elements[1].end, const Offset(7.5, 6));
    expect(p.courtLabel(p.elements[1]), 'límite');
    final again = PlayScript.tryParse(p.encode())!;
    expect(again.encode(), p.encode());
  });
}
