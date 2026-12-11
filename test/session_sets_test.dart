import 'package:flutter_test/flutter_test.dart';
import 'package:boccia_coaching_app/data/models/micro_plan.dart';
import 'package:boccia_coaching_app/data/models/training_session.dart';

void main() {
  group('splitSets (igual que la API)', () {
    test('reparte parejo', () {
      expect(splitSets(100, 10), List.filled(10, 10));
      expect(splitSets(32, 10), [8, 8, 8, 8]);
      expect(splitSets(50, 15), [13, 13, 12, 12]);
      expect(splitSets(8, 10), [8]);
      expect(splitSets(50, 0), [50]);
      expect(splitSets(62, 10, unit: 2), [10, 10, 10, 8, 8, 8, 8]);
    });

    test('etiqueta', () {
      expect(setsLabel(splitSets(50, 10)), '5 tandas de 10');
      expect(setsLabel(splitSets(50, 15)), '4 tandas de 12–13');
      expect(setsLabel(splitSets(50, 0)), 'Sin dividir');
    });
  });

  test('SessionExercise junta las tandas del mismo ejercicio', () {
    SessionSection tanda(String id, String group, int i, {String status = 'pendiente', int? hits}) => SessionSection(
          sessionSectionId: id,
          sessionPartId: 'p',
          name: 'S2 · Arrime al jack',
          numberOfThrows: 10,
          status: status,
          hits: hits,
          setGroupId: group,
          setIndex: i,
          setCount: 3,
          setSize: 10,
        );
    final exercises = SessionExercise.of([
      tanda('a', 'g1', 1, status: 'terminada', hits: 7),
      tanda('b', 'g1', 2, status: 'terminada', hits: 8),
      tanda('c', 'g1', 3),
      const SessionSection(sessionSectionId: 'd', sessionPartId: 'p', name: 'P1 · Lanzamiento', numberOfThrows: 40),
    ]);
    expect(exercises.length, 2);
    final e = exercises.first;
    expect(e.code, 'S2');
    expect(e.name, 'Arrime al jack');
    expect(e.throws, 30);
    expect(e.doneSets, 2);
    expect(e.hits, 15);
    expect(e.hitThrows, 20);
    expect(e.splitLabel, '3 tandas de 10');
    expect(exercises.last.setCount, 1);
  });

  test('meta: tandas en meta y solo aciertos', () {
    const a = SessionSection(sessionPartId: 'p', sessionSectionId: 'a', name: 'S2 · Arrime', numberOfThrows: 10,
        status: 'terminada', hits: 7, setGroupId: 'g', setIndex: 1, setCount: 2, minHits: 6, goalMode: 'volumen');
    const b = SessionSection(sessionPartId: 'p', sessionSectionId: 'b', name: 'S2 · Arrime', numberOfThrows: 10,
        status: 'terminada', hits: 5, setGroupId: 'g', setIndex: 2, setCount: 2, minHits: 6, goalMode: 'volumen');
    final e = SessionExercise.of([a, b]).single;
    expect(e.goalLabel, 'Meta 6/10 por tanda');
    expect(e.setsOnGoal, 1);

    const open = SessionSection(sessionPartId: 'p', sessionSectionId: 'c', name: 'S5 · Romper', numberOfThrows: 9,
        status: 'terminada', hits: 5, goalMode: 'aciertos', targetHits: 5, plannedThrows: 12);
    final o = SessionExercise.of([open]).single;
    expect(o.isOpenGoal, isTrue);
    expect(o.goalLabel, 'Solo aciertos: 5 · tope 12');
    expect(o.setsOnGoal, 1);
  });
}
