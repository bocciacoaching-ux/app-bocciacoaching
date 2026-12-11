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
  static const maxElements = 20;
  static const colors = ['blanca', 'roja', 'azul'];
  static const kinds = ['rodando', 'aerea', 'banda', 'desplaza', 'montar', 'empuja'];
  static const kindLabels = {
    'rodando': 'Rodando',
    'aerea': 'Aérea',
    'banda': 'Banda',
    'desplaza': 'Desplaza',
    'montar': 'Montar',
    'empuja': 'Empuja la blanca',
  };

  String? description;
  String? caption;
  final List<PlayBall> balls;
  final List<PlayThrow> throws;

  /// Conos, obstáculos y zonas objetivo.
  final List<PlayElement> elements;

  PlayScript({
    this.description,
    this.caption,
    List<PlayBall>? balls,
    List<PlayThrow>? throws,
    List<PlayElement>? elements,
  })  : balls = balls ?? [],
        throws = throws ?? [],
        elements = elements ?? [];

  bool get isEmpty => balls.isEmpty && throws.isEmpty && elements.isEmpty;

  List<PlayElement> get zones => elements.where((e) => e.type == 'zona').toList();

  PlayElement? elementById(String? id) {
    for (final e in elements) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// "Zona 1", "Zona 2"… según su orden.
  String zoneLabel(String id) {
    final z = zones;
    final i = z.indexWhere((e) => e.id == id);
    return z.length <= 1 ? 'la zona' : 'la zona ${i + 1}';
  }

  /// Id libre para un elemento.
  String nextElementId() {
    var n = 1;
    while (elements.any((e) => e.id == 'e$n')) {
      n++;
    }
    return 'e$n';
  }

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
    final zoneIds = zones.map((z) => z.id).toSet();
    for (final t in throws) {
      if (t.successZoneId != null && !zoneIds.contains(t.successZoneId)) t.successZoneId = null;
    }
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
      final on = throws[i].onBallId;
      if (on != null) throws[i].onBallId = rename[on] ?? on;
      if (throws[i].onBallId != null && !valid.contains(throws[i].onBallId)) throws[i].onBallId = null;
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
        elements: (j['elements'] is List)
            ? (j['elements'] as List).whereType<Map<String, dynamic>>().map(PlayElement.fromJson).toList()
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
        if (elements.isNotEmpty) 'elements': [for (final e in elements) e.toJson()],
      };

  /// JSON para guardar (null si la jugada está vacía).
  String? encode() => isEmpty ? null : jsonEncode(toJson());
}

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
double? _dn(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

/// Elemento de la cancha: cono, obstáculo (barra de [at] a [end]) o zona objetivo (radio [r]).
class PlayElement {
  String id;
  String type;
  double x;
  double y;
  double? x2;
  double? y2;
  double? r;
  PlayElement({required this.id, required this.type, required this.x, required this.y, this.x2, this.y2, this.r});

  static const types = ['cono', 'obstaculo', 'zona'];
  static const labels = {'cono': 'Cono', 'obstaculo': 'Obstáculo', 'zona': 'Zona objetivo'};

  Offset get at => Offset(x, y);
  Offset get end => Offset(x2 ?? x, y2 ?? y + 1);
  double get radius => r ?? 0.6;

  /// La posición queda dentro de la zona.
  bool contains(Offset p) => type == 'zona' && (p - at).distance <= radius;

  factory PlayElement.fromJson(Map<String, dynamic> j) {
    final type = PlayElement.types.contains(j['type']) ? j['type'] as String : 'cono';
    return PlayElement(
      id: '${j['id'] ?? ''}',
      type: type,
      x: PlayScript.clampX(_d(j['x'])),
      y: PlayScript.clampY(_d(j['y'])),
      x2: type == 'obstaculo' ? PlayScript.clampX(_dn(j['x2']) ?? _d(j['x'])) : null,
      y2: type == 'obstaculo' ? PlayScript.clampY(_dn(j['y2']) ?? _d(j['y']) + 1) : null,
      r: type == 'zona' ? (_dn(j['r']) ?? 0.6).clamp(0.2, 2.5).toDouble() : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'x': _r(x),
        'y': _r(y),
        if (type == 'obstaculo') ...{'x2': _r(end.dx), 'y2': _r(end.dy)},
        if (type == 'zona') 'r': _r(radius),
      };
}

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

  /// Punto de paso (la bola rodea por ahí).
  double? viaX;
  double? viaY;

  /// Montar: bola sobre la que queda.
  String? onBallId;

  /// Éxito si la bola lanzada queda dentro de esta zona objetivo.
  String? successZoneId;

  Offset? get via => viaX == null || viaY == null ? null : Offset(viaX!, viaY!);

  PlayThrow({
    required this.id,
    required this.color,
    required this.box,
    required this.kind,
    required this.toX,
    required this.toY,
    List<PlayHit>? hits,
    this.note,
    this.viaX,
    this.viaY,
    this.onBallId,
    this.successZoneId,
  }) : hits = hits ?? [];

  Offset get to => Offset(toX, toY);

  /// Frente del cajón, por donde sale la bola.
  Offset get from => Offset(2.5, box - 0.5);

  factory PlayThrow.fromJson(Map<String, dynamic> j) => PlayThrow(
        id: '${j['id'] ?? ''}',
        color: '${j['color'] ?? 'roja'}',
        box: ((j['box'] as num?)?.toInt() ?? 3).clamp(1, 6),
        kind: j['kind'] == 'golpea'
            ? 'desplaza'
            : PlayScript.kinds.contains(j['kind'])
                ? j['kind'] as String
                : 'rodando',
        toX: PlayScript.clampX(_d(j['toX'])),
        toY: PlayScript.clampY(_d(j['toY'])),
        hits: (j['hits'] is List)
            ? (j['hits'] as List).whereType<Map<String, dynamic>>().map(PlayHit.fromJson).toList()
            : [],
        note: j['note']?.toString(),
        viaX: _dn(j['viaX']) == null ? null : PlayScript.clampX(_dn(j['viaX'])!),
        viaY: _dn(j['viaY']) == null ? null : PlayScript.clampY(_dn(j['viaY'])!),
        onBallId: j['onBallId']?.toString(),
        successZoneId: j['successZoneId']?.toString(),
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
        if (via != null) ...{'viaX': _r(viaX!), 'viaY': _r(viaY!)},
        if (onBallId != null) 'onBallId': onBallId,
        if (successZoneId != null) 'successZoneId': successZoneId,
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
