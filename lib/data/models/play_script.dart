import 'dart:convert';
import 'dart:ui' show Offset;

/// Jugada de un ejercicio: bolas que ya están en la cancha y lanzamientos en
/// orden (cajón, cómo entra, dónde queda y qué golpea). Se anima igual para el
/// entrenador y el atleta.
///
/// Coordenadas en metros de la cancha acostada: x a lo largo (2,5 = línea de
/// lanzamiento, 12,5 = fondo) e y a lo ancho (0..6; el cajón i ocupa y = i-1..i).
class PlayScript {
  static const maxBalls = 13;
  static const maxThrows = 12;
  static const colors = ['blanca', 'roja', 'azul'];
  static const kinds = ['rodando', 'aerea', 'banda', 'golpea'];
  static const kindLabels = {'rodando': 'Rodando', 'aerea': 'Aérea', 'banda': 'Rebote en banda', 'golpea': 'Golpea'};

  String? description;
  String? caption;
  final List<PlayBall> balls;
  final List<PlayThrow> throws;

  PlayScript({this.description, this.caption, List<PlayBall>? balls, List<PlayThrow>? throws})
      : balls = balls ?? [],
        throws = throws ?? [];

  bool get isEmpty => balls.isEmpty && throws.isEmpty;

  static double clampX(double v) => v.clamp(2.5, 12.5).toDouble();
  static double clampY(double v) => v.clamp(0.0, 6.0).toDouble();

  PlayScript copy() => PlayScript.fromJson(toJson());

  /// Ids de las bolas que existen antes del lanzamiento [index] (las iniciales y las ya lanzadas).
  List<String> idsBefore(int index) => [
        for (final b in balls) b.id,
        for (var i = 0; i < index && i < throws.length; i++) throws[i].id,
      ];

  /// Color de una bola por su id (inicial o lanzada).
  String? colorOf(String id) {
    for (final b in balls) {
      if (b.id == id) return b.color;
    }
    for (final t in throws) {
      if (t.id == id) return t.color;
    }
    return null;
  }

  /// Dónde está cada bola justo antes del lanzamiento [index].
  Map<String, Offset> positionsBefore(int index) {
    final pos = <String, Offset>{for (final b in balls) b.id: b.at};
    for (var i = 0; i < index && i < throws.length; i++) {
      final t = throws[i];
      pos[t.id] = t.to;
      for (final h in t.hits) {
        if (pos.containsKey(h.ballId)) pos[h.ballId] = h.to;
      }
    }
    return pos;
  }

  /// Nombre legible de una bola: "Blanca", "Azul 1", "Roja (lanz. 2)".
  String ballLabel(String id) {
    final c = colorOf(id) ?? '';
    final name = c.isEmpty ? id : '${c[0].toUpperCase()}${c.substring(1)}';
    for (var i = 0; i < throws.length; i++) {
      if (throws[i].id == id) return '$name (lanz. ${i + 1})';
    }
    final same = balls.where((b) => b.color == c).toList();
    if (same.length <= 1) return name;
    return '$name ${same.indexWhere((b) => b.id == id) + 1}';
  }

  /// Renumera los lanzamientos (t1, t2…) y quita golpes a bolas que ya no existen.
  void renumber() {
    final rename = <String, String>{};
    for (var i = 0; i < throws.length; i++) {
      final id = 't${i + 1}';
      if (throws[i].id != id) rename[throws[i].id] = id;
      throws[i].id = id;
    }
    for (var i = 0; i < throws.length; i++) {
      final valid = idsBefore(i).toSet();
      for (final h in throws[i].hits) {
        h.ballId = rename[h.ballId] ?? h.ballId;
      }
      throws[i].hits.removeWhere((h) => !valid.contains(h.ballId));
    }
  }

  /// Id libre para una bola inicial.
  String nextBallId(String color) {
    final prefix = switch (color) { 'blanca' => 'j', 'azul' => 'a', _ => 'r' };
    var n = 1;
    while (balls.any((b) => b.id == '$prefix$n')) {
      n++;
    }
    return '$prefix$n';
  }

  factory PlayScript.fromJson(Map<String, dynamic> j) => PlayScript(
        description: j['description']?.toString(),
        caption: j['caption']?.toString(),
        balls: (j['balls'] is List)
            ? (j['balls'] as List).whereType<Map<String, dynamic>>().map(PlayBall.fromJson).toList()
            : [],
        throws: (j['throws'] is List)
            ? (j['throws'] as List).whereType<Map<String, dynamic>>().map(PlayThrow.fromJson).toList()
            : [],
      );

  /// Lee una jugada guardada; null si no hay o no es válida.
  static PlayScript? tryParse(String? json) {
    if (json == null || json.trim().isEmpty) return null;
    try {
      final d = jsonDecode(json);
      if (d is! Map<String, dynamic>) return null;
      final p = PlayScript.fromJson(d);
      return p.isEmpty ? null : p;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
        if ((description ?? '').trim().isNotEmpty) 'description': description!.trim(),
        if ((caption ?? '').trim().isNotEmpty) 'caption': caption!.trim(),
        'balls': [for (final b in balls) b.toJson()],
        'throws': [for (final t in throws) t.toJson()],
      };

  /// JSON para guardar (null si la jugada está vacía).
  String? encode() => isEmpty ? null : jsonEncode(toJson());
}

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

class PlayBall {
  String id;
  String color;
  double x;
  double y;
  PlayBall({required this.id, required this.color, required this.x, required this.y});

  Offset get at => Offset(x, y);

  factory PlayBall.fromJson(Map<String, dynamic> j) => PlayBall(
        id: '${j['id'] ?? ''}',
        color: '${j['color'] ?? 'blanca'}',
        x: PlayScript.clampX(_d(j['x'])),
        y: PlayScript.clampY(_d(j['y'])),
      );

  Map<String, dynamic> toJson() => {'id': id, 'color': color, 'x': _r(x), 'y': _r(y)};
}

class PlayThrow {
  String id;
  String color;
  int box;
  String kind;
  double toX;
  double toY;
  final List<PlayHit> hits;
  String? note;

  PlayThrow({
    required this.id,
    required this.color,
    required this.box,
    required this.kind,
    required this.toX,
    required this.toY,
    List<PlayHit>? hits,
    this.note,
  }) : hits = hits ?? [];

  Offset get to => Offset(toX, toY);

  /// Frente del cajón, por donde sale la bola.
  Offset get from => Offset(2.5, box - 0.5);

  factory PlayThrow.fromJson(Map<String, dynamic> j) => PlayThrow(
        id: '${j['id'] ?? ''}',
        color: '${j['color'] ?? 'roja'}',
        box: ((j['box'] as num?)?.toInt() ?? 3).clamp(1, 6),
        kind: PlayScript.kinds.contains(j['kind']) ? j['kind'] as String : 'rodando',
        toX: PlayScript.clampX(_d(j['toX'])),
        toY: PlayScript.clampY(_d(j['toY'])),
        hits: (j['hits'] is List)
            ? (j['hits'] as List).whereType<Map<String, dynamic>>().map(PlayHit.fromJson).toList()
            : [],
        note: j['note']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'color': color,
        'box': box,
        'kind': kind,
        'toX': _r(toX),
        'toY': _r(toY),
        if (hits.isNotEmpty) 'hits': [for (final h in hits) h.toJson()],
        if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
      };
}

class PlayHit {
  String ballId;
  double toX;
  double toY;
  PlayHit({required this.ballId, required this.toX, required this.toY});

  Offset get to => Offset(toX, toY);

  factory PlayHit.fromJson(Map<String, dynamic> j) => PlayHit(
        ballId: '${j['ballId'] ?? ''}',
        toX: PlayScript.clampX(_d(j['toX'])),
        toY: PlayScript.clampY(_d(j['toY'])),
      );

  Map<String, dynamic> toJson() => {'ballId': ballId, 'toX': _r(toX), 'toY': _r(toY)};
}

double _r(double v) => (v * 100).round() / 100;
