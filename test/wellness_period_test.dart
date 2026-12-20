import 'package:boccia_coaching_app/core/reports/athlete_home.dart';
import 'package:flutter_test/flutter_test.dart';

HomeWellness _w(DateTime d, double score, {int sleep = 4, int fatigue = 4, String? level}) =>
    HomeWellness(d, score, level, sleep: sleep, fatigue: fatigue, musclePain: 5, stress: 4, mood: 5);

void main() {
  final today = DateTime(2026, 12, 12);
  DateTime ago(int n) => today.subtract(Duration(days: n));

  final entries = [
    _w(ago(40), 2.0, sleep: 2), // período anterior (30 días)
    for (var i = 1; i <= 7; i++) _w(ago(i), 4.4, sleep: 4, fatigue: 5), // 7 días seguidos
    _w(today, 3.0, sleep: 2, fatigue: 3), // hoy bajó
  ];

  test('resumen del período de 30 días', () {
    final p = WellnessPeriod(entries, today, 30);
    expect(p.answered, 8);
    expect(p.latest!.date, today);
    expect(p.streak, 8);
    expect(p.average!.toStringAsFixed(3), ((4.4 * 7 + 3.0) / 8).toStringAsFixed(3));
    expect(p.average7Before(p.latest!), closeTo(4.4, 1e-9));
    expect(p.droppedToday, unorderedEquals([WellnessDimension.sleep, WellnessDimension.fatigue]));
    final dist = p.distribution;
    expect(dist.green, 7); // 4,4 sin nivel guardado → Óptimo
    expect(dist.yellow, 1);
    expect(p.timeline, hasLength(30));
    expect(p.timeline.last.$2, isNotNull);
    expect(p.timeline.first.$2, isNull);
    // Sueño: 4 × 7 + 2 = 30 / 8 = 3,75; antes (hace 40 días) 2.
    expect(p.dimensionAverage(WellnessDimension.sleep), 3.75);
    expect(p.dimensionPrevious(WellnessDimension.sleep), 2);
    expect(p.lowest!.$1, WellnessDimension.sleep);
  });

  test('la racha cuenta hasta ayer si hoy aún no responde', () {
    final p = WellnessPeriod(entries.where((w) => w.date != today).toList(), today, 14);
    expect(p.streak, 7);
    expect(p.dimensionSeries, hasLength(7)); // 14 días: un punto por día
  });

  test('promedio móvil de 7 días', () {
    final p = WellnessPeriod(entries, today, 14);
    expect(p.movingAverage.last!, closeTo((4.4 * 6 + 3.0) / 7, 1e-9));
  });
}
