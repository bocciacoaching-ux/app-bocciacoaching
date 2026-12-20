/// Efectividad actual de un atleta en cada ejercicio técnico, a partir de sus
/// últimas evaluaciones (control de fuerza, control de dirección y SAREMAS+).
/// `GET /api/v1/athletes/{id}/effectiveness` y
/// `GET /api/v1/session-parts/{id}/effectiveness`.
library;

double? _dn(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString());

class EffectivenessArea {
  final String name;
  final double percent;
  final double? change;
  final double? short;
  final double? medium;
  final double? long;
  final DateTime? lastDate;
  final int evaluations;

  const EffectivenessArea({
    required this.name,
    required this.percent,
    this.change,
    this.short,
    this.medium,
    this.long,
    this.lastDate,
    this.evaluations = 0,
  });

  static EffectivenessArea? fromJson(Object? v) {
    if (v is! Map<String, dynamic>) return null;
    return EffectivenessArea(
      name: _s(v['name']),
      percent: _dn(v['percent']) ?? 0,
      change: _dn(v['change']),
      short: _dn(v['short']),
      medium: _dn(v['medium']),
      long: _dn(v['long']),
      lastDate: _date(v['lastDate']),
      evaluations: _i(v['evaluations']),
    );
  }
}

class EffectivenessItem {
  final String name;
  final double percent;
  final int throws;
  const EffectivenessItem(this.name, this.percent, this.throws);

  factory EffectivenessItem.fromJson(Map<String, dynamic> j) =>
      EffectivenessItem(_s(j['name']), _dn(j['percent']) ?? 0, _i(j['throws']));
}

class CodeEffectiveness {
  final String componentKey;
  final String code;
  final String name;
  final double? percent;
  final String source;
  final List<EffectivenessItem> items;
  final double? short;
  final double? medium;
  final double? long;
  final double? change;
  final DateTime? lastDate;
  final String? note;

  const CodeEffectiveness({
    required this.componentKey,
    required this.code,
    required this.name,
    this.percent,
    this.source = '',
    this.items = const [],
    this.short,
    this.medium,
    this.long,
    this.change,
    this.lastDate,
    this.note,
  });

  bool get hasData => percent != null;
  bool get hasDistances => short != null || medium != null || long != null;

  /// Efectividad en la distancia programada (corta/media/larga), si la hay.
  double? atDistance(String? distance) => switch (distance) {
        'corta' => short,
        'media' => medium,
        'larga' => long,
        _ => null,
      };

  factory CodeEffectiveness.fromJson(Map<String, dynamic> j) => CodeEffectiveness(
        componentKey: _s(j['componentKey']),
        code: _s(j['code']),
        name: _s(j['name']),
        percent: _dn(j['percent']),
        source: _s(j['source']),
        items: (j['items'] is List)
            ? (j['items'] as List).whereType<Map<String, dynamic>>().map(EffectivenessItem.fromJson).toList()
            : const [],
        short: _dn(j['short']),
        medium: _dn(j['medium']),
        long: _dn(j['long']),
        change: _dn(j['change']),
        lastDate: _date(j['lastDate']),
        note: j['note']?.toString(),
      );
}

class AthleteEffectiveness {
  final String athleteId;
  final String athleteName;
  final EffectivenessArea? strength;
  final EffectivenessArea? direction;
  final EffectivenessArea? saremas;
  final List<CodeEffectiveness> codes;

  const AthleteEffectiveness({
    required this.athleteId,
    required this.athleteName,
    this.strength,
    this.direction,
    this.saremas,
    this.codes = const [],
  });

  bool get hasAnyEvaluation => strength != null || direction != null || saremas != null;

  factory AthleteEffectiveness.fromJson(Map<String, dynamic> j) => AthleteEffectiveness(
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName']),
        strength: EffectivenessArea.fromJson(j['strength']),
        direction: EffectivenessArea.fromJson(j['direction']),
        saremas: EffectivenessArea.fromJson(j['saremas']),
        codes: (j['codes'] is List)
            ? (j['codes'] as List).whereType<Map<String, dynamic>>().map(CodeEffectiveness.fromJson).toList()
            : const [],
      );

  /// Busca el ejercicio por componente y código. Si no hay código (sección
  /// creada a mano), intenta por el nombre.
  CodeEffectiveness? find({String? componentKey, String? code, String? name}) {
    final key = componentKey?.toLowerCase();
    bool sameComponent(CodeEffectiveness c) => key == null || key.isEmpty || c.componentKey == key;
    if (code != null && code.isNotEmpty) {
      for (final c in codes) {
        if (sameComponent(c) && c.code.toLowerCase() == code.toLowerCase()) return c;
      }
    }
    final n = _norm(name);
    if (n.isEmpty) return null;
    for (final c in codes) {
      if (sameComponent(c) && (_norm(c.name) == n || n.contains(_norm(c.name)))) return c;
    }
    return null;
  }

  static String _norm(String? s) => (s ?? '')
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úù]'), 'u')
      .trim();
}

/// Separa "FUE · Control de fuerza" en (código, nombre). Sin " · " no hay código.
(String?, String) splitSectionName(String? full) {
  final s = (full ?? '').trim();
  final i = s.indexOf(' · ');
  if (i <= 0 || i > 8) return (null, s);
  return (s.substring(0, i).trim(), s.substring(i + 3).trim());
}

/// Clave del componente (propulsion, saremas, 2x1, escenarios) a partir del
/// nombre de la parte de la sesión.
String? componentKeyFromPartName(String? partName) {
  final n = AthleteEffectiveness._norm(partName);
  if (n.contains('propul')) return 'propulsion';
  if (n.contains('sarema')) return 'saremas';
  if (n.contains('2x1') || n.contains('2 x 1')) return '2x1';
  if (n.contains('escenar') || n.contains('juego')) return 'escenarios';
  return null;
}

/// Rendimiento del atleta por distancia (cada 0,5 m) en sus últimas
/// evaluaciones de control de fuerza y de dirección.
/// `GET /api/v1/athletes/{id}/distance-profile`.
class DistancePoint {
  final double meters;
  final int throws;
  final double percent;
  final double hitPercent;
  const DistancePoint(this.meters, this.throws, this.percent, this.hitPercent);

  factory DistancePoint.fromJson(Map<String, dynamic> j) =>
      DistancePoint(_dn(j['meters']) ?? 0, _i(j['throws']), _dn(j['percent']) ?? 0, _dn(j['hitPercent']) ?? 0);
}

class DistanceProfile {
  final int evaluations;
  final DateTime? lastDate;
  final List<DistancePoint> points;

  /// Distancias (m) con menor rendimiento, de la peor a la mejor.
  final List<double> weakest;

  const DistanceProfile({this.evaluations = 0, this.lastDate, this.points = const [], this.weakest = const []});

  bool get hasData => weakest.isNotEmpty;

  DistancePoint? at(double meters) {
    for (final p in points) {
      if ((p.meters - meters).abs() < 0.01) return p;
    }
    return null;
  }

  factory DistanceProfile.fromJson(Map<String, dynamic> j) => DistanceProfile(
        evaluations: _i(j['evaluations']),
        lastDate: _date(j['lastDate']),
        points: (j['points'] is List)
            ? (j['points'] as List).whereType<Map<String, dynamic>>().map(DistancePoint.fromJson).toList()
            : const [],
        weakest: (j['weakest'] is List) ? (j['weakest'] as List).map((e) => _dn(e) ?? 0).where((e) => e > 0).toList() : const [],
      );
}
