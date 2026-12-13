import 'package:boccia_coaching_app/core/reports/training_week.dart';
import 'package:boccia_coaching_app/data/models/coach_agenda.dart';
import 'package:flutter_test/flutter_test.dart';

AgendaSession s(String id, String athlete, DateTime date, String status, int throws,
        {String? time, int done = 0, List<AgendaBlock> blocks = const []}) =>
    AgendaSession(
      id: id,
      microcycleId: 'm',
      macrocycleId: 'M',
      athleteId: athlete,
      athleteName: athlete == 'a' ? 'Ana' : 'Beto',
      macrocycleName: 'Nacional',
      microcycleNumber: 9,
      microcycleType: 'ordinario',
      date: date,
      dayOfWeek: '',
      status: status,
      duration: 60,
      throws: throws,
      parts: 1,
      hasTheory: false,
      scheduledTime: time,
      doneThrows: done,
      blocks: blocks,
    );

void main() {
  final mon = DateTime(2026, 12, 14);
  final wed = DateTime(2026, 12, 16);
  final week = TrainingWeek(mon, [
    s('1', 'b', mon, 'terminada', 120, time: '09:30', done: 120),
    s('2', 'a', mon, 'terminada', 180, time: '08:00', done: 0),
    s('3', 'a', mon, 'cancelada', 100),
    s('4', 'b', DateTime(2026, 12, 15), 'programada', 90),
    s('5', 'a', wed, 'en_proceso', 200, done: 50),
    s('6', 'b', wed, 'programada', 150, time: '16:00'),
  ], today: wed);

  test('sesiones del día ordenadas por hora', () {
    expect(week.on(mon).map((x) => x.id), ['2', '1', '3']);
    expect(week.on(wed).map((x) => x.id), ['6', '5']); // sin hora al final
  });

  test('carga: planificado, hecho y perdido', () {
    final l = week.load(mon);
    expect(l.planned, 300);
    expect(l.done, 300); // terminada sin tandas marcadas cuenta completa
    expect(l.lost, 100); // la cancelada
    final tue = week.load(DateTime(2026, 12, 15));
    expect(tue.lost, 90); // pasó sin hacerse
    expect(week.missed(week.on(DateTime(2026, 12, 15)).single), isTrue);
    expect(week.load(wed).done, 50);
  });

  test('en vivo, filtro por atleta y tipo de bloque', () {
    expect(week.live, 1);
    expect(week.only({'a'}).sessions.map((x) => x.id), ['2', '3', '5']);
    expect(TrainingWeek.blockKind('SAREMAS+'), 'saremas');
    expect(TrainingWeek.blockKind('Escenarios de juego'), 'escenarios');
    expect(TrainingWeek.blockKind('Fuerza explosiva'), 'otro');
  });

  test('la agenda lee bloques y lanzamientos hechos', () {
    final a = AgendaSession.fromJson({
      'trainingSessionId': 'x',
      'date': '2026-12-16',
      'status': 'programada',
      'doneThrows': 12,
      'blocks': [
        {'name': 'Propulsión', 'throws': 24},
        {'name': 'Reglamento', 'throws': 0, 'isTheory': true},
      ],
    });
    expect(a.doneThrows, 12);
    expect(a.blocks.length, 2);
    expect(a.blocks.last.isTheory, isTrue);
    expect(a.canMove, isTrue);
  });
}
