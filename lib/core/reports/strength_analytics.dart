import 'package:get/get.dart';

import 'dart:math' as math;

/// Análisis de la prueba de control de fuerza a partir de cada lanzamiento.
///
/// Recibe las evaluaciones terminadas del equipo (GET v1/teams/{id}/strength-throws)
/// y calcula, según el filtro (atleta, período y mano), los indicadores, hallazgos y
/// datos de los gráficos de la pestaña Estadísticas › Fuerza › Análisis.
///
/// Convenciones (iguales a la API):
/// - acierto = calificación ≥ 3;
/// - precisión = aciertos / lanzamientos;
/// - efectividad = puntos / (lanzamientos × 5);
/// - rangos: corta 1,5-4 m, media 4,5-7 m, larga 7,5-10 m.

class StrengthThrow {
  final int order;
  final double distance;
  final int score;

  /// Desviación lateral -5..5 (solo evaluaciones importadas de Excel).
  final int? deviation;

  /// 'derecha' | 'izquierda' | null.
  final String? hand;

  const StrengthThrow(this.order, this.distance, this.score, {this.deviation, this.hand});

  bool get isHit => score >= StrengthAnalytics.effectiveScore;
  StrengthRange get range => StrengthRange.of(distance);

  /// [orden, distancia, nota, desviación, mano]
  static StrengthThrow? fromJson(dynamic j) {
    if (j is! List || j.length < 3) return null;
    final o = (j[0] as num?)?.toInt();
    final d = (j[1] as num?)?.toDouble();
    final s = (j[2] as num?)?.round();
    if (o == null || d == null || s == null) return null;
    return StrengthThrow(o, d, s,
        deviation: j.length > 3 ? (j[3] as num?)?.toInt() : null,
        hand: j.length > 4 ? j[4] as String? : null);
  }
}

enum StrengthRange {
  corta('1,5-4 m'),
  media('4,5-7 m'),
  larga('7,5-10 m');

  /// Nombre en el idioma de la app.
  String get label => 'srange.$name'.tr;
  final String meters;
  const StrengthRange(this.meters);

  static StrengthRange of(double d) => d <= 4.0 ? corta : d <= 7.0 ? media : larga;
}

/// Una evaluación de un atleta.
class StrengthEval {
  final String id;
  final String athleteId;
  final String athleteName;
  final DateTime date;

  /// null = hecha en la app; 'excel' = importada.
  final String? source;
  final List<StrengthThrow> throws;

  const StrengthEval({
    required this.id,
    required this.athleteId,
    required this.athleteName,
    required this.date,
    required this.throws,
    this.source,
  });

  static StrengthEval? fromJson(Map<String, dynamic> j) {
    final date = DateTime.tryParse('${j['date']}');
    if (date == null) return null;
    final throws = (j['throws'] as List? ?? const [])
        .map(StrengthThrow.fromJson)
        .whereType<StrengthThrow>()
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return StrengthEval(
      id: '${j['assessStrengthId']}',
      athleteId: '${j['athleteId']}',
      athleteName: (j['athleteName'] as String?)?.trim().isNotEmpty == true
          ? (j['athleteName'] as String).trim()
          : 'bc.atleta'.tr,
      date: DateTime(date.year, date.month, date.day),
      source: j['source'] as String?,
      throws: throws,
    );
  }

  StrengthEval withThrows(List<StrengthThrow> t) => StrengthEval(
      id: id, athleteId: athleteId, athleteName: athleteName, date: date, source: source, throws: t);

  StrengthTally get tally => StrengthTally.of(throws);
  StrengthTally rangeTally(StrengthRange r) =>
      StrengthTally.of(throws.where((t) => t.range == r));
}

/// Aciertos y puntos de un grupo de lanzamientos.
class StrengthTally {
  final int count;
  final int hits;
  final int points;
  const StrengthTally(this.count, this.hits, this.points);

  static StrengthTally of(Iterable<StrengthThrow> t) {
    var c = 0, h = 0, p = 0;
    for (final x in t) {
      c++;
      if (x.isHit) h++;
      p += x.score;
    }
    return StrengthTally(c, h, p);
  }

  int get maxPoints => count * StrengthAnalytics.maxScore;

  /// % de aciertos; null si no hay lanzamientos.
  double? get accuracy => count == 0 ? null : hits * 100 / count;

  /// % de puntos sobre el máximo; null si no hay lanzamientos.
  double? get effectiveness => count == 0 ? null : points * 100 / maxPoints;

  double? get avgScore => count == 0 ? null : points / count;
}

class StrengthFilter {
  /// null = todos los atletas.
  final String? athleteId;

  /// Meses hacia atrás desde hoy; null = todo.
  final int? months;

  /// 'derecha' | 'izquierda' | null = ambas.
  final String? hand;

  /// Rango de fechas personalizado (incluye ambos días). Si está, manda sobre [months].
  final DateTime? from;
  final DateTime? to;

  const StrengthFilter({this.athleteId, this.months = 12, this.hand, this.from, this.to});

  bool get isRange => from != null && to != null;

  StrengthFilter copyWith({
    Object? athleteId = _k,
    Object? months = _k,
    Object? hand = _k,
    Object? from = _k,
    Object? to = _k,
  }) =>
      StrengthFilter(
        athleteId: athleteId == _k ? this.athleteId : athleteId as String?,
        months: months == _k ? this.months : months as int?,
        hand: hand == _k ? this.hand : hand as String?,
        from: from == _k ? this.from : from as DateTime?,
        to: to == _k ? this.to : to as DateTime?,
      );

  /// Período fijo (3, 6, 12 meses o todo): quita el rango.
  StrengthFilter withMonths(int? m) => StrengthFilter(athleteId: athleteId, months: m, hand: hand);

  /// Rango personalizado.
  StrengthFilter withRange(DateTime a, DateTime b) =>
      StrengthFilter(athleteId: athleteId, months: null, hand: hand, from: a, to: b);
  static const _k = Object();
}

class AthleteSummary {
  final String athleteId;
  final String name;
  final List<StrengthEval> evals; // en orden de fecha
  const AthleteSummary(this.athleteId, this.name, this.evals);

  double get lastEffectiveness => evals.last.tally.effectiveness ?? 0;

  /// Diferencia de efectividad con la evaluación anterior (null si hay una sola).
  double? get trend => evals.length < 2
      ? null
      : (evals.last.tally.effectiveness ?? 0) - (evals[evals.length - 2].tally.effectiveness ?? 0);

  StrengthTally range(StrengthRange r) =>
      StrengthTally.of(evals.expand((e) => e.throws).where((t) => t.range == r));
}

class DistancePoint {
  final double distance;
  final StrengthTally tally;
  const DistancePoint(this.distance, this.tally);
}

class StrengthKpi {
  final String label;
  final String value;
  final String? note;

  /// 1 = buena noticia, -1 = mala, 0 = neutra.
  final int tone;
  const StrengthKpi(this.label, this.value, {this.note, this.tone = 0});
}

class StrengthAnalytics {
  static const int maxScore = 5;
  static const int effectiveScore = 3;
  static const List<double> distances = [
    1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10
  ];

  /// Todas las evaluaciones recibidas (sin filtrar).
  final List<StrengthEval> all;
  final StrengthFilter filter;
  final DateTime today;

  /// Evaluaciones que pasan el filtro, en orden de fecha, con solo los lanzamientos de la mano elegida.
  late final List<StrengthEval> evals = _apply(filter, from: _from, to: _toExclusive);

  /// Período anterior de igual duración (para comparar), solo cuando hay período o rango.
  late final List<StrengthEval> previous = () {
    final from = _from;
    if (from == null) return const <StrengthEval>[];
    if (filter.isRange) {
      final days = _toExclusive!.difference(from).inDays;
      return _apply(filter, from: from.subtract(Duration(days: days)), to: from);
    }
    return _apply(filter, from: _shift(from, -filter.months!), to: from);
  }();

  StrengthAnalytics(List<StrengthEval> evals, this.filter, {DateTime? today})
      : all = [...evals]..sort((a, b) => a.date.compareTo(b.date)),
        today = today ?? DateTime.now();

  DateTime? get _from => filter.isRange
      ? _day(filter.from!)
      : (filter.months == null ? null : _shift(_day(today), -filter.months!));

  DateTime? get _toExclusive => filter.isRange ? _day(filter.to!).add(const Duration(days: 1)) : null;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _shift(DateTime d, int months) {
    final m = d.month + months;
    final y = d.year + ((m - 1) / 12).floor();
    final mm = ((m - 1) % 12) + 1;
    final last = DateTime(y, mm + 1, 0).day;
    return DateTime(y, mm, math.min(d.day, last));
  }

  List<StrengthEval> _apply(StrengthFilter f, {DateTime? from, DateTime? to}) {
    final out = <StrengthEval>[];
    for (final e in all) {
      if (f.athleteId != null && e.athleteId != f.athleteId) continue;
      if (from != null && e.date.isBefore(from)) continue;
      if (to != null && !e.date.isBefore(to)) continue;
      final t = f.hand == null ? e.throws : e.throws.where((x) => x.hand == f.hand).toList();
      if (t.isEmpty) continue;
      out.add(identical(t, e.throws) ? e : e.withThrows(t));
    }
    return out;
  }

  // ── Datos generales ────────────────────────────────────────────────

  bool get isEmpty => evals.isEmpty;
  bool get singleAthlete => filter.athleteId != null || athletes.length == 1;

  /// Atletas con evaluaciones (en todo el histórico), por nombre.
  List<({String id, String name})> get athleteOptions {
    final m = <String, String>{};
    for (final e in all) {
      m[e.athleteId] = e.athleteName;
    }
    final l = m.entries.map((e) => (id: e.key, name: e.value)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return l;
  }

  /// Hay lanzamientos con mano registrada (para mostrar el filtro de mano).
  bool get hasHands => all.any((e) => e.throws.any((t) => t.hand != null));

  List<StrengthThrow> get throws => [for (final e in evals) ...e.throws];
  StrengthTally get total => StrengthTally.of(throws);

  List<AthleteSummary> get athletes {
    final m = <String, List<StrengthEval>>{};
    for (final e in evals) {
      m.putIfAbsent(e.athleteId, () => []).add(e);
    }
    return m.entries
        .map((x) => AthleteSummary(x.key, x.value.first.athleteName, x.value))
        .toList()
      ..sort((a, b) => b.lastEffectiveness.compareTo(a.lastEffectiveness));
  }

  // ── Gráficos ───────────────────────────────────────────────────────

  /// % de aciertos y nota media en cada distancia de la prueba.
  List<DistancePoint> get byDistance => [
        for (final d in distances)
          DistancePoint(d, StrengthTally.of(throws.where((t) => (t.distance - d).abs() < 0.01))),
      ];

  /// Cuántos lanzamientos obtuvieron cada nota (0 a 5).
  List<int> get scoreCounts {
    final c = List.filled(maxScore + 1, 0);
    for (final t in throws) {
      if (t.score >= 0 && t.score <= maxScore) c[t.score]++;
    }
    return c;
  }

  /// Tercio de la prueba (0, 1, 2) según la posición del lanzamiento.
  static int third(int order, int count) =>
      count <= 0 ? 0 : math.min(2, ((order - 1) * 3) ~/ count);

  StrengthTally thirdTally(int i, [List<StrengthEval>? from]) => StrengthTally.of([
        for (final e in from ?? evals)
          ...e.throws.where((t) => third(t.order, _testSize(e)) == i),
      ]);

  /// Tamaño de la prueba (34 o 36) aunque se haya filtrado por mano.
  int _testSize(StrengthEval e) => e.throws.fold(0, (m, t) => math.max(m, t.order));

  /// Cuántos lanzamientos con cada desviación (-5..5); vacío si no hay datos.
  Map<int, int> get deviation {
    final m = <int, int>{};
    for (final t in throws) {
      final d = t.deviation;
      if (d != null) m[d] = (m[d] ?? 0) + 1;
    }
    return m;
  }

  bool get hasDeviation => deviation.isNotEmpty;

  // ── Indicadores ────────────────────────────────────────────────────

  /// Distancia con mejor % de aciertos (con al menos 3 lanzamientos).
  DistancePoint? get bestDistance {
    DistancePoint? best;
    for (final p in byDistance) {
      if (p.tally.count < 3) continue;
      if (best == null || p.tally.accuracy! > best.tally.accuracy!) best = p;
    }
    return best;
  }

  /// Tramo de 1 m (tres distancias seguidas) con menos aciertos: lo que hay que trabajar.
  ({double from, double to, StrengthTally tally})? get weakestBand {
    final p = byDistance;
    ({double from, double to, StrengthTally tally})? worst;
    for (var i = 0; i + 2 < p.length; i++) {
      final t = StrengthTally(
        p[i].tally.count + p[i + 1].tally.count + p[i + 2].tally.count,
        p[i].tally.hits + p[i + 1].tally.hits + p[i + 2].tally.hits,
        p[i].tally.points + p[i + 1].tally.points + p[i + 2].tally.points,
      );
      if (t.count < 3) continue;
      if (worst == null || t.accuracy! < worst.tally.accuracy!) {
        worst = (from: p[i].distance, to: p[i + 2].distance, tally: t);
      }
    }
    return worst;
  }

  /// Hasta qué distancia acierta al menos la mitad (acumulado desde 1,5 m) y cuánto
  /// acierta de ahí en adelante.
  ({double upTo, double? dropFrom, double? dropAccuracy})? get reach {
    final p = byDistance.where((x) => x.tally.count > 0).toList();
    if (p.isEmpty) return null;
    var c = 0, h = 0;
    double? upTo;
    for (final x in p) {
      c += x.tally.count;
      h += x.tally.hits;
      if (h * 2 >= c) upTo = x.distance;
    }
    final limit = upTo;
    if (limit == null) return null;
    final rest = StrengthTally.of(throws.where((t) => t.distance > limit + 0.01));
    return (
      upTo: limit,
      dropFrom: rest.count == 0 ? null : limit + 0.5,
      dropAccuracy: rest.accuracy,
    );
  }

  /// Variación de la efectividad entre evaluaciones (desviación estándar, en puntos).
  double? get consistency {
    final v = evals.map((e) => e.tally.effectiveness ?? 0).toList();
    if (v.length < 2) return null;
    final mean = v.reduce((a, b) => a + b) / v.length;
    final variance = v.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) / v.length;
    return math.sqrt(variance);
  }

  StrengthEval? get bestEval {
    StrengthEval? b;
    for (final e in evals) {
      if (b == null || (e.tally.effectiveness ?? 0) > (b.tally.effectiveness ?? 0)) b = e;
    }
    return b;
  }

  List<StrengthKpi> kpis() {
    final t = total;
    final out = <StrengthKpi>[];
    if (singleAthlete) {
      final first = evals.first.tally, last = evals.last.tally;
      final dEff = (last.effectiveness ?? 0) - (first.effectiveness ?? 0);
      final dAcc = (last.accuracy ?? 0) - (first.accuracy ?? 0);
      final many = evals.length > 1;
      out.add(StrengthKpi('sa.efectividadPuntos'.tr, pct(t.effectiveness),
          note: many ? 'strengthAnalytics.desde1'.trParams({'a': '${_arrow(dEff)}', 'b': '${pts(dEff.abs())}'}) : null, tone: many ? _tone(dEff) : 0));
      out.add(StrengthKpi('sa.precisionAciertos'.tr, pct(t.accuracy),
          note: many ? 'strengthAnalytics.desde1'.trParams({'a': '${_arrow(dAcc)}', 'b': '${pts(dAcc.abs())}'}) : null, tone: many ? _tone(dAcc) : 0));
      out.add(StrengthKpi('menu.evaluaciones'.tr, '${evals.length}',
          note: many ? '${date(evals.first.date)} a ${date(evals.last.date)}' : date(evals.first.date)));
      final b = bestEval!;
      out.add(StrengthKpi('sa.mejorResultado'.tr, pct(b.tally.effectiveness), note: date(b.date)));
      final c = consistency;
      out.add(StrengthKpi('sa.consistencia'.tr, c == null ? '–' : '± ${pts(c)}',
          note: 'strengthAnalytics.variacionEntrePruebas'.tr));
      final r = reach;
      out.add(StrengthKpi('sa.alcance'.tr, r == null ? '–' : '≤ ${meters(r.upTo)}',
          note: r?.dropFrom == null
              ? (r == null ? 'strengthAnalytics.menos50Aciertos'.tr : 'strengthAnalytics.aciertaTodasDistancias'.tr)
              : 'strengthAnalytics.desdeBaja'.trParams({'a': '${meters(r!.dropFrom!)}', 'b': '${pct(r.dropAccuracy, decimals: 0)}'}),
          tone: r?.dropFrom == null ? 0 : -1));
    } else {
      final prev = StrengthTally.of(previous.expand((e) => e.throws));
      String? vs(double? now, double? before) {
        if (now == null || before == null) return null;
        final d = now - before;
        return (filter.isRange ? 'sa.vsRango' : 'sa.vsPeriodo').trParams({'a': '${_arrow(d)} ${pts(d.abs())}'});
      }

      out.add(StrengthKpi('sa.efectividadPuntos'.tr, pct(t.effectiveness),
          note: vs(t.effectiveness, prev.effectiveness),
          tone: prev.count == 0 ? 0 : _tone((t.effectiveness ?? 0) - (prev.effectiveness ?? 0))));
      out.add(StrengthKpi('sa.precisionAciertos'.tr, pct(t.accuracy),
          note: vs(t.accuracy, prev.accuracy),
          tone: prev.count == 0 ? 0 : _tone((t.accuracy ?? 0) - (prev.accuracy ?? 0))));
      out.add(StrengthKpi('menu.evaluaciones'.tr, '${evals.length}',
          note: (athletes.length == 1 ? 'sa.atleta1' : 'sa.atletasN').trParams({'a': '${athletes.length}'})));
      out.add(StrengthKpi('sx.lanzamientos'.tr, '${t.count}', note: 'strengthAnalytics.aciertos2'.trParams({'a': '${t.hits}'})));
      final b = bestDistance;
      out.add(StrengthKpi('sa.mejorDistancia'.tr, b == null ? '–' : meters(b.distance),
          note: b == null ? null : 'strengthAnalytics.aciertos3'.trParams({'a': '${pct(b.tally.accuracy, decimals: 0)}'})));
      final w = weakestBand;
      out.add(StrengthKpi('sa.aTrabajar'.tr, w == null ? '–' : 'sa.aA'.trParams({'a': meters(w.from, unit: false), 'b': meters(w.to)}),
          note: w == null ? null : 'strengthAnalytics.aciertos3'.trParams({'a': '${pct(w.tally.accuracy, decimals: 0)}'}), tone: w == null ? 0 : -1));
    }
    return out;
  }

  // ── Hallazgos ──────────────────────────────────────────────────────

  List<String> insights() {
    if (evals.isEmpty) return const [];
    final out = <String>[];

    // Distancias: cortas frente a largas.
    final near = StrengthTally.of(throws.where((t) => t.distance <= 3.5));
    final far = StrengthTally.of(throws.where((t) => t.distance >= 7.5));

    if (singleAthlete) {
      if (evals.length > 1) {
        final d = (evals.last.tally.accuracy ?? 0) - (evals.first.tally.accuracy ?? 0);
        final b = bestEval!;
        out.add((d >= 0 ? 'sa.mejoro' : 'sa.bajo').trParams({'a': pts(d.abs()), 'b': date(evals.first.date), 'c': date(b.date)}));
      }
      final r = reach;
      if (r != null && r.dropFrom != null) {
        final upTo = StrengthTally.of(throws.where((t) => t.distance <= r.upTo + 0.01));
        out.add('sa.hasta'.trParams({
              'a': meters(r.upTo),
              'b': pct(upTo.accuracy, decimals: 0),
              'c': meters(r.dropFrom!),
              'd': pct(r.dropAccuracy, decimals: 0),
            }) +
            ' ${(r.dropFrom! <= 7 ? 'sa.trabajarMedLar' : 'sa.trabajarLar').tr}');
      } else if (r == null && throws.isNotEmpty) {
        out.add('strengthAnalytics.aciertaMenosMitadIncluso'.tr);
      }
      final tired = evals.where((e) {
        final a = thirdTally(0, [e]).avgScore, c = thirdTally(2, [e]).avgScore;
        return a != null && c != null && c < a;
      }).length;
      if (evals.length >= 2 && tired * 2 > evals.length) {
        out.add('strengthAnalytics.pruebasRindioMenosUltima'.trParams({'a': '$tired', 'b': '${evals.length}'}));
      }
    } else {
      for (final a in athletes) {
        if (a.evals.length < 3) continue;
        final e = a.evals;
        final d = (e.last.tally.effectiveness ?? 0) - (e[e.length - 3].tally.effectiveness ?? 0);
        final best = e.map((x) => x.tally.effectiveness ?? 0).reduce(math.max);
        final drop = best - (e.last.tally.effectiveness ?? 0);
        if (d >= 5) {
          out.add('strengthAnalytics.mejoraSusUltimas3'.trParams({'a': '${a.name}', 'b': '${pts(d)}'}));
        } else if (drop >= 8) {
          out.add('strengthAnalytics.bajaDesdeSuMejor'.trParams({'a': '${a.name}', 'b': '${pts(drop)}'}));
        }
      }
      if (near.count > 0 && far.count > 0 && (near.accuracy! - far.accuracy!) >= 20) {
        out.add('strengthAnalytics.equipoPierdePrecisionDesde'.trParams({'a': '${pct(far.accuracy, decimals: 0)}', 'b': '${pct(near.accuracy, decimals: 0)}'}));
      }
      final a = thirdTally(0).avgScore, c = thirdTally(2).avgScore;
      if (a != null && c != null && a > 0 && (a - c) / a >= 0.08) {
        out.add('strengthAnalytics.ultimoTercioPruebaEquipo'.trParams({'a': '${pct((a - c) * 100 / a, decimals: 0)}'}));
      }
    }

    final dev = deviation;
    final right = dev.entries.where((e) => e.key > 0).fold(0, (s, e) => s + e.value);
    final left = dev.entries.where((e) => e.key < 0).fold(0, (s, e) => s + e.value);
    if (right + left >= 5) {
      final side = right >= left ? 'ep.aLaDerecha'.tr : 'ep.aLaIzquierda'.tr;
      final n = math.max(right, left);
      if (n * 10 >= (right + left) * 7) {
        out.add('sa.desvia'.trParams({'a': side, 'b': '$n', 'c': '${right + left}'}));
      }
    }
    return out;
  }

  // ── Formato ────────────────────────────────────────────────────────

  static int _tone(double d) => d > 0.05 ? 1 : d < -0.05 ? -1 : 0;
  static String _arrow(double d) => d >= 0 ? '▲' : '▼';
  static String _n(double v, int dec) => v.toStringAsFixed(dec).replaceAll('.', ',');
  static String pct(double? v, {int decimals = 1}) => v == null ? '–' : '${_n(v, decimals)} %';
  static String pts(double v) => '${_n(v, 1)} pts';
  static String meters(double d, {bool unit = true}) {
    final s = d == d.roundToDouble() ? d.toStringAsFixed(0) : _n(d, 1);
    return unit ? '$s m' : s;
  }

  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  static String fullDate(DateTime d) => '${date(d)}/${d.year}';
}
