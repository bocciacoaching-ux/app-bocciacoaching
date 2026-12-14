import 'package:boccia_coaching_app/data/models/data_share.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> person(String id, String name) => {'userId': id, 'name': name};

  test('permiso por tiempo: alcance, duración y estado', () {
    final s = DataShare.fromJson({
      'id': 's1',
      'athlete': person('a', 'Cristian Pérez'),
      'recipient': person('l', 'Laura Gómez'),
      'owner': person('o', 'Oscar Ballesta'),
      'requestedBy': person('o', 'Oscar Ballesta'),
      'initiator': 'coach',
      'scopes': ['evaluations', 'wellness', 'raro'],
      'mode': 'period',
      'durationDays': 90,
      'status': 'pending',
      'createdAt': '2026-12-14T10:00:00Z',
      'canDecide': true,
    });
    expect(s.scopes, [ShareScope.evaluations, ShareScope.wellness]);
    expect(s.what, 'Evaluaciones, Bienestar');
    expect(s.durationLabel, '90 días');
    expect(s.statusLabel, 'Esperando al atleta');
    expect(s.requestLine, 'Oscar Ballesta quiere compartir con Laura Gómez');
    expect(s.pending && s.canDecide, isTrue);
  });

  test('por evaluaciones elegidas y solicitud del que quiere ver', () {
    final s = DataShare.fromJson({
      'id': 's2',
      'athlete': person('a', 'Cristian'),
      'recipient': person('j', 'Juan'),
      'requestedBy': person('j', 'Juan'),
      'initiator': 'recipient',
      'scopes': ['evaluations'],
      'mode': 'items',
      'itemsCount': 3,
      'status': 'expired',
      'createdAt': '2026-12-01T10:00:00Z',
    });
    expect(s.what, '3 evaluaciones elegidas');
    expect(s.durationLabel, 'Solo lo elegido');
    expect(s.statusLabel, 'Vencido');
    expect(s.requestLine, 'Juan pide ver tu información');
    expect(s.owner, isNull);
  });

  test('lo compartido conmigo con evaluaciones y bienestar', () {
    final a = SharedAthlete.fromJson({
      'athlete': person('a', 'Cristian'),
      'scopes': ['evaluations'],
      'sharedBy': ['Cristian'],
      'onlyItems': true,
      'evaluations': [
        {'kind': 'strength', 'id': 'e1', 'date': '2026-12-01T00:00:00', 'throws': 2, 'points': 8, 'percent': 80.0},
      ],
    });
    expect(a.scopesLine, 'Evaluaciones elegidas');
    expect(a.evaluations!.single.kindLabel, 'Fuerza');
    expect(a.evaluations!.single.toRef(), {'kind': 'strength', 'id': 'e1'});
    expect(a.wellness, isNull);
    expect(a.until, isNull);
  });
}
