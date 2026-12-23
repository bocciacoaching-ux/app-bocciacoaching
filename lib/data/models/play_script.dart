import 'package:get/get.dart';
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
  static const maxElements = 24;
  static const maxHits = 6;
  static const colors = ['blanca', 'roja', 'azul'];
  static const kinds = ['rodando', 'aerea', 'banda', 'desplaza', 'montar', 'empuja', 'bloquea'];
  static const kinds = ['rodando', 'aerea', 'banda', 'desplaza', 'montar', 'empuja', 'bloquea'];

  /// Nombre de cada tipo de lanzamiento en el idioma de la app.
  static Map<String, String> get kindLabels => {for (final k in kinds) k: 'ps.kind.$k'.tr};

  /// Color de bola en el idioma de la app, en minúscula ("roja" / "red" / "vermelha").
  static String colorLabel(String color) {
    final k = 'ps.color.$color';
    final t = k.tr;
    return t == k ? color : t;
  }

  /// Fuerza del lanzamiento: cambia la velocidad de la animación (null = media).
  static const forces = ['suave', 'media', 'fuerte'];
  static Map<String, String> get forceLabels => {for (final f in forces) f: 'ps.force.$f'.tr};

  String? description;
  String? caption;
  final List<PlayBall> balls;
  final List<PlayThrow> throws;

  /// Conos, obstáculos, zonas (objetivo y prohibidas), flechas y textos.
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

  /// Zonas donde la bola no debe quedar.
  List<PlayElement> get forbiddenZones => elements.where((e) => e.type == 'prohibida').toList();

  PlayElement? elementById(String? id) {
    for (final e in elements) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// "la zona", "la zona 2", "la zona prohibida"… o el nombre que le puso el entrenador.
  String zoneLabel(String id) {
    final e = elementById(id);
    final name = e?.label?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final forbidden = e?.type == 'prohibida';
    final z = forbidden ? forbiddenZones : zones;
    final i = z.indexWhere((e) => e.id == id);
    final base = forbidden ? 'playScript.zonaProhibida'.tr : 'playScript.zona'.tr;
    return z.length <= 1 ? base : '$base ${i + 1}';
  }

  /// Rótulo sobre la cancha: el nombre o "ZONA OBJETIVO" / "ZONA 2" / "NO VALE".
  String? courtLabel(PlayElement e) {
    final name = e.label?.trim() ?? '';
    // La medida siempre muestra la distancia (con el nombre delante, si tiene).
    if (e.type == 'medida') {
      final d = PlayElement.distanceText((e.end - e.at).distance);
      return name.isEmpty ? d : '$name · $d';
    }
    if (name.isNotEmpty) return name;
    switch (e.type) {
      case 'zona':
        final z = zones;
        return z.length > 1 ? 'ps.zonaN'.trParams({'a': '${z.indexOf(e) + 1}'}) : 'ps.zonaObjetivo'.tr;
      case 'prohibida':
        final z = forbiddenZones;
        return z.length > 1 ? 'playScript.noVale'.trParams({'a': '${z.indexOf(e) + 1}'}) : 'playScript.noVale2'.tr;
      default:
        return null;
    }
  }

  /// Condición de la jugada para mostrar bajo la animación.
  String? get successText {
    final parts = <String>[];
    for (final t in throws) {
      if (t.successZoneId != null && elementById(t.successZoneId) != null) {
        parts.add('playScript.valeSiTuQueda'.trParams({'a': colorLabel(t.color), 'b': '${zoneLabel(t.successZoneId!)}'}));
        break;
      }
    }
    for (final t in throws) {
      if (t.failZoneId != null && elementById(t.failZoneId) != null) {
        parts.add('playScript.noValeSiQueda'.trParams({'a': '${zoneLabel(t.failZoneId!)}'}));
        break;
      }
    }
    if (parts.isEmpty) return null;
    final s = parts.join(' · ');
    return '${s[0].toUpperCase()}${s.substring(1)}';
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

  /// Ids de las bolas que están en la cancha antes del lanzamiento [index] (las iniciales y
  /// las ya lanzadas, sin las que salieron de la cancha).
  List<String> idsBefore(int index) {
    final out = <String>{
      for (var i = 0; i < index && i < throws.length; i++) ...[
        for (final h in throws[i].hits)
          if (h.out) h.ballId,
        if (throws[i].out) throws[i].id,
      ],
    };
    return [
      for (final b in balls)
        if (!out.contains(b.id)) b.id,
      for (var i = 0; i < index && i < throws.length; i++)
        if (!out.contains(throws[i].id)) throws[i].id,
    ];
  }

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

  /// Dónde está cada bola justo antes del lanzamiento [index] (las que salieron no están).
  Map<String, Offset> positionsBefore(int index) {
    final pos = <String, Offset>{for (final b in balls) b.id: b.at};
    for (var i = 0; i < index && i < throws.length; i++) {
      final t = throws[i];
      if (!t.out) pos[t.id] = t.to;
      for (final h in t.hits) {
        if (!pos.containsKey(h.ballId)) continue;
        if (h.out) {
          pos.remove(h.ballId);
        } else {
          pos[h.ballId] = h.to;
        }
      }
    }
    return pos;
  }

  /// Nombre legible de una bola: "Blanca", "Azul 1", "Roja (lanz. 2)".
  String ballLabel(String id) {
    final c = colorOf(id) ?? '';
    final shown = colorLabel(c);
    final name = c.isEmpty ? id : '${shown[0].toUpperCase()}${shown.substring(1)}';
    for (var i = 0; i < throws.length; i++) {
      if (throws[i].id == id) return 'ps.lanzN'.trParams({'a': name, 'b': '${i + 1}'});
    }
    final same = balls.where((b) => b.color == c).toList();
    if (same.length <= 1) return name;
    return '$name ${same.indexWhere((b) => b.id == id) + 1}';
  }

  /// Renumera los lanzamientos (t1, t2…) y quita golpes a bolas que ya no existen.
  void renumber() {
    final zoneIds = zones.map((z) => z.id).toSet();
    final forbiddenIds = forbiddenZones.map((z) => z.id).toSet();
    for (final t in throws) {
      if (t.successZoneId != null && !zoneIds.contains(t.successZoneId)) t.successZoneId = null;
      if (t.failZoneId != null && !forbiddenIds.contains(t.failZoneId)) t.failZoneId = null;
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
      for (final h in throws[i].hits) {
        if (h.by != null) h.by = rename[h.by] ?? h.by;
      }
      throws[i].hits.removeWhere((h) => !valid.contains(h.ballId));
      // Carambola: quien golpea tiene que ser una bola desplazada antes en el mismo lanzamiento.
      final seen = <String>{};
      for (final h in throws[i].hits) {
        if (h.by != null && !seen.contains(h.by)) h.by = null;
        seen.add(h.ballId);
      }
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

/// Elemento de la cancha: cono, obstáculo (barra de [at] a [end]), zona objetivo o prohibida
/// (radio [r]), flecha de indicación (de [at] a [end]) o texto ([label]).
class PlayElement {
  String id;
  String type;
  double x;
  double y;
  double? x2;
  double? y2;
  double? r;

  /// Nombre o texto que se muestra en la cancha (obligatorio en 'texto').
  String? label;
  PlayElement(
      {required this.id, required this.type, required this.x, required this.y, this.x2, this.y2, this.r, this.label});

  static const types = ['cono', 'obstaculo', 'zona', 'prohibida', 'flecha', 'texto', 'medida', 'linea'];
  static const types = ['cono', 'obstaculo', 'zona', 'prohibida', 'flecha', 'texto', 'medida', 'linea'];

  /// Nombre de cada elemento en el idioma de la app.
  static Map<String, String> get labels => {for (final t in types) t: 'ps.el.$t'.tr};

  /// Elementos con dos puntas.
  bool get hasEnd => endTypes.contains(type);
  static const endTypes = {'obstaculo', 'flecha', 'medida', 'linea'};

  /// Elementos que, sin segunda punta guardada, se extienden a lo largo (x); el obstáculo, a lo ancho.
  static bool _alongX(String type) => type != 'obstaculo';

  /// "45 cm" o "1,25 m".
  static String distanceText(double meters) {
    final cm = (meters * 100).round();
    if (cm < 100) return '$cm cm';
    return '${(cm / 100).toStringAsFixed(2).replaceAll('.', ',')} m';
  }

  /// Zonas con radio.
  bool get isArea => type == 'zona' || type == 'prohibida';

  Offset get at => Offset(x, y);
  Offset get end => Offset(x2 ?? x + (_alongX(type) ? 1 : 0), y2 ?? y + (_alongX(type) ? 0 : 1));
  double get radius => r ?? 0.6;

  /// La posición queda dentro de la zona.
  bool contains(Offset p) => isArea && (p - at).distance <= radius;

  factory PlayElement.fromJson(Map<String, dynamic> j) {
    final type = PlayElement.types.contains(j['type']) ? j['type'] as String : 'cono';
    final ends = endTypes.contains(type);
    final along = _alongX(type);
    final area = type == 'zona' || type == 'prohibida';
    final label = j['label']?.toString().trim();
    return PlayElement(
      id: '${j['id'] ?? ''}',
      type: type,
      x: PlayScript.clampX(_d(j['x'])),
      y: PlayScript.clampY(_d(j['y'])),
      x2: ends ? PlayScript.clampX(_dn(j['x2']) ?? _d(j['x']) + (along ? 1 : 0)) : null,
      y2: ends ? PlayScript.clampY(_dn(j['y2']) ?? _d(j['y']) + (along ? 0 : 1)) : null,
      r: area ? (_dn(j['r']) ?? 0.6).clamp(0.2, 2.5).toDouble() : null,
      label: label == null || label.isEmpty ? null : label,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'x': _r(x),
        'y': _r(y),
        if (hasEnd) ...{'x2': _r(end.dx), 'y2': _r(end.dy)},
        if (isArea) 'r': _r(radius),
        if ((label ?? '').trim().isNotEmpty) 'label': label!.trim(),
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

  /// Aérea con pique: dónde cae la bola antes de seguir rodando hasta [to].
  double? landX;
  double? landY;

  /// 'suave' | 'fuerte' (null = media).
  String? force;

  /// La bola lanzada sale de la cancha (termina en el borde y se retira).
  bool out;

  /// Montar: bola sobre la que queda.
  String? onBallId;

  /// Éxito si la bola lanzada queda dentro de esta zona objetivo.
  String? successZoneId;

  /// No vale si la bola lanzada queda dentro de esta zona prohibida.
  String? failZoneId;

  Offset? get via => viaX == null || viaY == null ? null : Offset(viaX!, viaY!);

  /// Punto de pique (solo en la aérea).
  Offset? get land => kind != 'aerea' || landX == null || landY == null ? null : Offset(landX!, landY!);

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
    this.landX,
    this.landY,
    this.force,
    this.out = false,
    this.onBallId,
    this.successZoneId,
    this.failZoneId,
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
        landX: _dn(j['landX']) == null ? null : PlayScript.clampX(_dn(j['landX'])!),
        landY: _dn(j['landY']) == null ? null : PlayScript.clampY(_dn(j['landY'])!),
        force: PlayScript.forces.contains(j['force']) && j['force'] != 'media' ? j['force'] as String : null,
        out: j['out'] == true,
        onBallId: j['onBallId']?.toString(),
        successZoneId: j['successZoneId']?.toString(),
        failZoneId: j['failZoneId']?.toString(),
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
        if (land != null) ...{'landX': _r(landX!), 'landY': _r(landY!)},
        if (force != null && force != 'media') 'force': force,
        if (out) 'out': true,
        if (onBallId != null) 'onBallId': onBallId,
        if (successZoneId != null) 'successZoneId': successZoneId,
        if (failZoneId != null) 'failZoneId': failZoneId,
      };
}

/// Bola desplazada en un lanzamiento y dónde termina.
class PlayHit {
  String ballId;
  double toX;
  double toY;

  /// Carambola: bola desplazada (en este lanzamiento) que la golpea; null = la bola lanzada.
  String? by;

  /// Sale de la cancha (termina en el borde y se retira).
  bool out;
  PlayHit({required this.ballId, required this.toX, required this.toY, this.by, this.out = false});

  Offset get to => Offset(toX, toY);

  factory PlayHit.fromJson(Map<String, dynamic> j) => PlayHit(
        ballId: '${j['ballId'] ?? ''}',
        toX: PlayScript.clampX(_d(j['toX'])),
        toY: PlayScript.clampY(_d(j['toY'])),
        by: (j['by']?.toString().trim().isEmpty ?? true) ? null : j['by'].toString().trim(),
        out: j['out'] == true,
      );

  Map<String, dynamic> toJson() => {
        'ballId': ballId,
        'toX': _r(toX),
        'toY': _r(toY),
        if (by != null) 'by': by,
        if (out) 'out': true,
      };

  /// Punto del borde de la cancha más cercano (para una bola que sale).
  static Offset edgeOf(Offset p) {
    final x = p.dx.clamp(2.5, 12.5).toDouble();
    final y = p.dy.clamp(0.0, 6.0).toDouble();
    final dEnd = 12.5 - x;
    final dTop = y;
    final dBottom = 6 - y;
    final m = [dEnd, dTop, dBottom].reduce((a, b) => a < b ? a : b);
    if (m == dEnd) return Offset(12.5, y);
    if (m == dTop) return Offset(x, 0);
    return Offset(x, 6);
  }
}

double _r(double v) => (v * 100).round() / 100;
