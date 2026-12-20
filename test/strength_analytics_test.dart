import 'package:boccia_coaching_app/core/reports/strength_analytics.dart';
import 'package:flutter_test/flutter_test.dart';

// Datos reales: las 5 pruebas de control de fuerza de Oscar W. (Excel importados).
StrengthEval _ev(String id, String date, List<List<num>> t, {String athlete = 'w', String name = 'Oscar W.'}) =>
    StrengthEval.fromJson({
      'assessStrengthId': id,
      'athleteId': athlete,
      'athleteName': name,
      'date': date,
      'source': 'excel',
      'throws': t,
    })!;

final _w = [
  _ev('w0', '2026-07-31', [[1,5.0,0,3],[2,2.5,0,1],[3,9.0,0,0],[4,6.5,0,0],[5,3.0,0,0],[6,8.5,0,1],[7,7.0,0,0],[8,1.5,2,3],[9,10.0,0,0],[10,4.5,0,2],[11,2.0,0,5],[12,7.5,4,0],[13,6.0,2,0],[14,3.5,0,3],[15,8.0,0,0],[16,5.5,2,0],[17,4.0,3,0],[18,9.5,1,2],[19,7.0,0,0],[20,3.5,0,0],[21,10.0,0,0],[22,6.5,0,0],[23,2.0,5,4],[24,9.5,0,0],[25,5.0,0,1],[26,1.5,5,5],[27,8.0,0,0],[28,4.5,2,0],[29,3.0,3,0],[30,8.5,0,0],[31,6.0,0,0],[32,2.5,4,0],[33,9.0,0,0],[34,5.5,0,0],[35,4.0,2,3],[36,7.5,3,1]]),
  _ev('w1', '2026-09-15', [[1,5.0,0,0],[2,2.5,4,0],[3,9.0,0,0],[4,6.5,4,0],[5,3.0,0,0],[6,8.5,3,0],[7,7.0,2,0],[8,1.5,5,5],[9,10.0,0,0],[10,4.5,0,1],[11,2.0,5,1],[12,7.5,0,3],[13,6.0,0,0],[14,3.5,0,2],[15,8.0,0,0],[16,5.5,0,0],[17,4.0,1,0],[18,9.5,1,1],[19,7.0,0,4],[20,3.5,0,0],[21,10.0,0,0],[22,6.5,0,0],[23,2.0,4,1],[24,9.5,0,0],[25,5.0,1,0],[26,1.5,4,3],[27,8.0,0,0],[28,4.5,0,0],[29,3.0,0,0],[30,8.5,0,0],[31,6.0,0,0],[32,2.5,2,0],[33,9.0,0,0],[34,5.5,0,1],[35,4.0,1,3],[36,7.5,0,0]]),
  _ev('w2', '2026-10-14', [[1,5.0,0,0],[2,2.5,3,3],[3,9.0,0,0],[4,6.5,4,0],[5,3.0,4,0],[6,8.5,0,0],[7,7.0,4,0],[8,1.5,4,4],[9,10.0,0,0],[10,4.5,3,4],[11,2.0,5,4],[12,7.5,0,0],[13,6.0,0,0],[14,3.5,4,2],[15,8.0,0,0],[16,5.5,3,0],[17,4.0,0,4],[18,9.5,0,0],[19,7.0,1,0],[20,3.5,4,4],[21,10.0,1,0],[22,6.5,0,0],[23,2.0,4,2],[24,9.5,0,0],[25,5.0,0,0],[26,1.5,5,4],[27,8.0,0,0],[28,4.5,0,4],[29,3.0,4,5],[30,8.5,0,0],[31,6.0,0,0],[32,2.5,4,3],[33,9.0,0,0],[34,5.5,0,0],[35,4.0,1,3],[36,7.5,0,0]]),
  _ev('w3', '2026-11-09', [[1,5.0,0,0],[2,2.5,2,4],[3,9.0,0,0],[4,6.5,0,0],[5,3.0,5,4],[6,8.5,0,1],[7,7.0,4,0],[8,1.5,5,5],[9,10.0,0,0],[10,4.5,4,1],[11,2.0,3,4],[12,7.5,3,2],[13,6.0,0,4],[14,3.5,4,0],[15,8.0,0,2],[16,5.5,4,2],[17,4.0,0,3],[18,9.5,1,0],[19,7.0,3,0],[20,3.5,4,5],[21,10.0,5,0],[22,6.5,0,0],[23,2.0,4,3],[24,9.5,0,0],[25,5.0,0,1],[26,1.5,4,4],[27,8.0,0,0],[28,4.5,0,0],[29,3.0,5,2],[30,8.5,0,0],[31,6.0,2,0],[32,2.5,2,1],[33,9.0,0,0],[34,5.5,4,0],[35,4.0,0,4],[36,7.5,2,2]]),
  _ev('w4', '2026-12-08', [[1,5.0,3,3],[2,2.5,4,3],[3,9.0,0,0],[4,6.5,0,0],[5,3.0,4,4],[6,8.5,0,0],[7,7.0,0,0],[8,1.5,4,5],[9,10.0,0,0],[10,4.5,0,2],[11,2.0,5,4],[12,7.5,0,0],[13,6.0,0,0],[14,3.5,2,4],[15,8.0,0,0],[16,5.5,0,0],[17,4.0,3,0],[18,9.5,0,4],[19,7.0,1,0],[20,3.5,4,4],[21,10.0,0,0],[22,6.5,0,0],[23,2.0,4,5],[24,9.5,0,0],[25,5.0,2,1],[26,1.5,4,4],[27,8.0,3,3],[28,4.5,0,1],[29,3.0,4,3],[30,8.5,1,0],[31,6.0,0,3],[32,2.5,4,2],[33,9.0,1,0],[34,5.5,1,0],[35,4.0,1,2],[36,7.5,0,4]]),

];

void main() {
  final today = DateTime(2026, 12, 12);

  test('indicadores de un atleta con sus 5 pruebas', () {
    final a = StrengthAnalytics(_w, const StrengthFilter(months: null), today: today);
    expect(a.singleAthlete, isTrue);
    expect(a.total.count, 180);
    expect(a.total.hits, 55);
    expect(a.total.points, 258);
    expect(a.total.accuracy!.toStringAsFixed(2), '30.56');
    expect(a.total.effectiveness!.toStringAsFixed(2), '28.67');
    expect(a.bestEval!.date, DateTime(2026, 11, 9));
    expect(a.consistency!.toStringAsFixed(2), '6.98');
    expect(a.reach!.upTo, 5.0);
    expect(a.reach!.dropAccuracy!.toStringAsFixed(1), '14.0');
    expect(a.bestDistance!.distance, 1.5);
    final w = a.weakestBand!;
    expect([w.from, w.to], [8.5, 9.5]);

    final k = a.kpis();
    expect(k.map((x) => x.label), contains('Alcance efectivo'));
    expect(k.first.value, '28,7 %');
    expect(k.first.note, '▲ 9,4 pts desde la 1.ª'); // 30,56 - 21,11

    final ins = a.insights();
    expect(ins.first, contains('Mejoró **13,9 pts**'));
    expect(ins.any((s) => s.contains('posible fatiga') && s.startsWith('En 3 de 5')), isTrue);
    expect(ins.any((s) => s.contains('a la derecha') && s.contains('75 de 75')), isTrue);
  });

  test('gráficos: distancias, notas, tercios y desviación', () {
    final a = StrengthAnalytics(_w, const StrengthFilter(months: null), today: today);
    final d = a.byDistance;
    expect(d, hasLength(18));
    expect(d.first.tally.count, 10);
    expect(d.first.tally.accuracy, 90);
    expect(a.scoreCounts, [98, 14, 13, 13, 31, 11]);
    expect(a.deviation[0], 105);
    expect(a.deviation[4], 22);
    expect(a.thirdTally(0).points + a.thirdTally(1).points + a.thirdTally(2).points, 258);
    expect(StrengthAnalytics.third(12, 36), 0);
    expect(StrengthAnalytics.third(13, 36), 1);
    expect(StrengthAnalytics.third(34, 34), 2);
  });

  test('filtro de período y comparación con el período anterior', () {
    final otro = _ev('x1', '2026-10-01', [[1, 1.5, 5, 0], [2, 10, 0, 0]], athlete: 'x', name: 'Ana');
    final viejo = _ev('x0', '2026-04-01', [[1, 1.5, 0, 0], [2, 10, 0, 0]], athlete: 'x', name: 'Ana');
    final all = [..._w, otro, viejo];

    final tres = StrengthAnalytics(all, const StrengthFilter(months: 3), today: today);
    // Desde el 12/09: 4 pruebas de Oscar y la de Ana del 01/10.
    expect(tres.evals.map((e) => e.id), ['w1', 'x1', 'w2', 'w3', 'w4']);
    expect(tres.singleAthlete, isFalse);
    expect(tres.previous.map((e) => e.id), ['w0']);
    expect(tres.kpis().first.note, contains('vs período anterior'));
    expect(tres.athleteOptions.map((o) => o.name), ['Ana', 'Oscar W.']);

    final ana = StrengthAnalytics(all, const StrengthFilter(athleteId: 'x', months: null), today: today);
    expect(ana.evals.map((e) => e.id), ['x0', 'x1']);
    expect(ana.athletes.single.trend, 50);
  });

  test('rango de fechas personalizado y comparación con el rango anterior', () {
    // 01/10 a 30/11: pruebas del 14/10 y del 09/11. Rango anterior (61 días antes): la del 15/09.
    final f = const StrengthFilter().withRange(DateTime(2026, 10, 1), DateTime(2026, 11, 30));
    final a = StrengthAnalytics(_w, f, today: today);
    expect(f.isRange, isTrue);
    expect(f.months, isNull);
    expect(a.evals.map((e) => e.id), ['w2', 'w3']);
    expect(a.previous.map((e) => e.id), ['w1']);
    // El último día del rango cuenta completo.
    final unDia = StrengthAnalytics(_w, const StrengthFilter().withRange(DateTime(2026, 12, 8), DateTime(2026, 12, 8)), today: today);
    expect(unDia.evals.map((e) => e.id), ['w4']);
    // Volver a un período fijo quita el rango.
    expect(f.withMonths(3).isRange, isFalse);
  });

  test('filtro de mano', () {
    final e = StrengthEval.fromJson({
      'assessStrengthId': 'h', 'athleteId': 'h', 'athleteName': 'H', 'date': '2026-12-01',
      'throws': [[1, 1.5, 5, null, 'derecha'], [2, 1.5, 0, null, 'izquierda']],
    })!;
    final a = StrengthAnalytics([e], const StrengthFilter(hand: 'izquierda'), today: today);
    expect(a.hasHands, isTrue);
    expect(a.total.count, 1);
    expect(a.total.hits, 0);
  });
}
