import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import '../../shared/widgets/court_drawing.dart';

const _red = Color(0xFFD32F2F);
const _blue = Color(0xFF1565C0);

Color playBallColor(String c) => switch (c) {
      'blanca' => BocciaCourt.jackColor,
      'azul' => _blue,
      _ => _red,
    };

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
String _m(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')} m';

/// Texto de un lanzamiento para la lista de pasos.
String describeThrow(PlayScript sc, int i) {
  final t = sc.throws[i];
  final parts = <String>[];
  parts.add(switch (t.kind) {
    'aerea' => 'Entra aérea',
    'banda' => 'Rebota en la banda',
    'desplaza' => 'Desplaza',
    'montar' => 'Sube',
    'empuja' => 'Empuja la blanca',
    _ => 'Rueda',
  });
  if (t.via != null) parts.add('pasando por el punto de paso');
  final before = sc.positionsBefore(i);
  if (t.hits.isNotEmpty) {
    final hits = t.hits.map((h) {
      final name = sc.ballLabel(h.ballId).toLowerCase();
      final out = sc.zones.any((z) => before[h.ballId] != null && z.contains(before[h.ballId]!) && !z.contains(h.to));
      return 'la $name (termina a ${_m(h.toX - 2.5)}${out ? ', fuera de la zona' : ''})';
    }).join(', ');
    parts.add('choca $hits');
  }
  if (t.kind == 'montar' && t.onBallId != null) {
    parts.add('y queda encima de la ${sc.ballLabel(t.onBallId!).toLowerCase()}');
  } else {
    parts.add('y queda a ${_m(t.toX - 2.5)}');
  }
  var text = parts.join(' ').replaceFirst('Desplaza choca', 'Choca');
  if (t.successZoneId != null) text += ' · vale si queda en ${sc.zoneLabel(t.successZoneId!)}';
  return text;
}

enum _Tool { select, blanca, roja, azul, cone, obstacle, zone, throwBall, via }

enum _Kind { ball, element, elementEnd, zoneRadius, target, via, hit }

/// Lo que se puede tocar o arrastrar en la cancha.
class _H {
  final _Kind kind;
  final String? id;
  final int i;
  final int j;
  const _H(this.kind, {this.id, this.i = -1, this.j = -1});

  @override
  bool operator ==(Object o) => o is _H && o.kind == kind && o.id == id && o.i == i && o.j == j;

  @override
  int get hashCode => Object.hash(kind, id, i, j);
}

/// Editor de la jugada en pantalla completa: herramientas (bolas, conos,
/// obstáculos, zonas, lanzamientos, puntos de paso), acciones de cada
/// lanzamiento (rodando, aérea, banda, desplaza, montar, empuja la blanca),
/// dónde terminan las bolas y la condición de éxito. Devuelve la jugada al
/// tocar "Listo".
class PlayEditorScreen extends StatefulWidget {
  final PlayScript initial;
  final String title;

  /// Color y cajón del atleta para los lanzamientos nuevos.
  final String ownColor;
  final int ownBox;

  const PlayEditorScreen({
    super.key,
    required this.initial,
    this.title = 'Jugada',
    this.ownColor = 'roja',
    this.ownBox = 3,
  });

  @override
  State<PlayEditorScreen> createState() => _PlayEditorScreenState();
}

class _PlayEditorScreenState extends State<PlayEditorScreen> {
  late PlayScript sc = widget.initial.copy();
  _Tool _tool = _Tool.select;
  _H? _sel;

  /// El próximo toque ubica este elemento (final de un lanzamiento o de una bola desplazada).
  _H? _placing;
  bool _playing = false;
  bool _snap = false;
  bool _dirty = false;
  final List<String> _undo = [];
  PlayScript? _preview;
  _H? _dragging;

  bool get _wide => MediaQuery.of(context).size.width >= 1000;

  // ── Estado ────────────────────────────────────────────────────────

  void _snapshot() {
    _undo.add(sc.encode() ?? '{}');
    if (_undo.length > 50) _undo.removeAt(0);
  }

  void _changed() {
    _preview = null;
    _dirty = true;
    setState(() {});
  }

  void _restore() {
    if (_undo.isEmpty) return;
    final prev = PlayScript.tryParse(_undo.removeLast()) ?? PlayScript();
    sc.balls
      ..clear()
      ..addAll(prev.balls);
    sc.throws
      ..clear()
      ..addAll(prev.throws);
    sc.elements
      ..clear()
      ..addAll(prev.elements);
    _sel = null;
    _changed();
  }

  Offset _clamp(Offset m) {
    var x = PlayScript.clampX(m.dx);
    var y = PlayScript.clampY(m.dy);
    if (_snap) {
      x = PlayScript.clampX((x * 4).round() / 4);
      y = PlayScript.clampY((y * 4).round() / 4);
    }
    return Offset(x, y);
  }

  String get _ownColor {
    for (final t in sc.throws) {
      if (t.color != 'blanca') return t.color;
    }
    return widget.ownColor;
  }

  int get _ownBox => sc.throws.isEmpty ? widget.ownBox : sc.throws.first.box;

  int? get _selThrow => switch (_sel?.kind) {
        _Kind.target || _Kind.via || _Kind.hit => _sel!.i,
        _ => null,
      };

  // ── Posiciones ────────────────────────────────────────────────────

  Offset? _posOf(_H h) {
    switch (h.kind) {
      case _Kind.ball:
        for (final b in sc.balls) {
          if (b.id == h.id) return b.at;
        }
        return null;
      case _Kind.element:
        return sc.elementById(h.id)?.at;
      case _Kind.elementEnd:
        return sc.elementById(h.id)?.end;
      case _Kind.zoneRadius:
        final z = sc.elementById(h.id);
        return z == null ? null : z.at + Offset(z.radius, 0);
      case _Kind.target:
        return h.i < sc.throws.length ? sc.throws[h.i].to : null;
      case _Kind.via:
        return h.i < sc.throws.length ? sc.throws[h.i].via : null;
      case _Kind.hit:
        return h.i < sc.throws.length && h.j < sc.throws[h.i].hits.length ? sc.throws[h.i].hits[h.j].to : null;
    }
  }

  void _moveTo(_H h, Offset raw) {
    final m = _clamp(raw);
    switch (h.kind) {
      case _Kind.ball:
        for (final b in sc.balls) {
          if (b.id == h.id) {
            b
              ..x = m.dx
              ..y = m.dy;
          }
        }
      case _Kind.element:
        final e = sc.elementById(h.id);
        if (e == null) return;
        if (e.type == 'obstaculo') {
          // La barra se mueve entera.
          final d = m - e.at;
          final end = _clamp(e.end + d);
          e
            ..x2 = end.dx
            ..y2 = end.dy;
        }
        e
          ..x = m.dx
          ..y = m.dy;
      case _Kind.elementEnd:
        sc.elementById(h.id)
          ?..x2 = m.dx
          ..y2 = m.dy;
      case _Kind.zoneRadius:
        final z = sc.elementById(h.id);
        if (z != null) z.r = (raw - z.at).distance.clamp(0.2, 2.5).toDouble();
      case _Kind.target:
        final t = sc.throws[h.i];
        t
          ..toX = m.dx
          ..toY = m.dy;
      case _Kind.via:
        sc.throws[h.i]
          ..viaX = m.dx
          ..viaY = m.dy;
      case _Kind.hit:
        sc.throws[h.i].hits[h.j]
          ..toX = m.dx
          ..toY = m.dy;
    }
  }

  List<_H> get _handles => [
        for (final e in sc.elements) ...[
          _H(_Kind.element, id: e.id),
          if (e.type == 'obstaculo') _H(_Kind.elementEnd, id: e.id),
          if (e.type == 'zona' && _sel == _H(_Kind.element, id: e.id)) _H(_Kind.zoneRadius, id: e.id),
        ],
        for (final b in sc.balls) _H(_Kind.ball, id: b.id),
        for (var i = 0; i < sc.throws.length; i++) ...[
          _H(_Kind.target, i: i),
          if (sc.throws[i].via != null) _H(_Kind.via, i: i),
          for (var j = 0; j < sc.throws[i].hits.length; j++) _H(_Kind.hit, i: i, j: j),
        ],
      ];

  _H? _near(Offset m) {
    _H? best;
    var bestD = 0.4;
    for (final h in _handles.reversed) {
      final p = _posOf(h);
      if (p == null) continue;
      final d = (p - m).distance;
      if (d < bestD) {
        best = h;
        bestD = d;
      }
    }
    // Zona: tocar dentro también la elige.
    if (best == null) {
      for (final z in sc.zones.reversed) {
        if (z.contains(m)) return _H(_Kind.element, id: z.id);
      }
    }
    return best;
  }

  // ── Gestos ────────────────────────────────────────────────────────

  void _tap(Offset raw) {
    final m = _clamp(raw);
    if (_placing != null) {
      _snapshot();
      _moveTo(_placing!, raw);
      _sel = _placing;
      _placing = null;
      _changed();
      return;
    }
    switch (_tool) {
      case _Tool.select:
        setState(() => _sel = _near(raw));
      case _Tool.blanca || _Tool.roja || _Tool.azul:
        if (sc.balls.length >= PlayScript.maxBalls) return _limit('bolas');
        _snapshot();
        final color = _tool.name;
        final id = sc.nextBallId(color);
        sc.balls.add(PlayBall(id: id, color: color, x: m.dx, y: m.dy));
        _sel = _H(_Kind.ball, id: id);
        _changed();
      case _Tool.cone || _Tool.obstacle || _Tool.zone:
        if (sc.elements.length >= PlayScript.maxElements) return _limit('elementos');
        _snapshot();
        final id = sc.nextElementId();
        sc.elements.add(switch (_tool) {
          _Tool.obstacle => PlayElement(
              id: id,
              type: 'obstaculo',
              x: m.dx,
              y: PlayScript.clampY(m.dy - 0.7),
              x2: m.dx,
              y2: PlayScript.clampY(m.dy + 0.7)),
          _Tool.zone => PlayElement(id: id, type: 'zona', x: m.dx, y: m.dy, r: 0.6),
          _ => PlayElement(id: id, type: 'cono', x: m.dx, y: m.dy),
        });
        _sel = _H(_Kind.element, id: id);
        _changed();
      case _Tool.throwBall:
        if (sc.throws.length >= PlayScript.maxThrows) return _limit('lanzamientos');
        _snapshot();
        final color = _ownColor;
        sc.throws.add(PlayThrow(
          id: 't${sc.throws.length + 1}',
          color: color,
          box: color == 'azul' ? 4 : (color == 'roja' ? 3 : _ownBox),
          kind: 'rodando',
          toX: m.dx,
          toY: m.dy,
        ));
        _sel = _H(_Kind.target, i: sc.throws.length - 1);
        _tool = _Tool.select;
        _changed();
        if (!_wide) _openActionSheet(sc.throws.length - 1);
      case _Tool.via:
        final i = _selThrow ?? (sc.throws.isEmpty ? null : sc.throws.length - 1);
        if (i == null) {
          _notice('Primero agrega un lanzamiento.');
          return;
        }
        _snapshot();
        sc.throws[i]
          ..viaX = m.dx
          ..viaY = m.dy;
        _sel = _H(_Kind.via, i: i);
        _tool = _Tool.select;
        _changed();
    }
  }

  void _panStart(Offset raw) {
    final m = _clamp(raw);
    if (_tool == _Tool.obstacle && sc.elements.length < PlayScript.maxElements) {
      _snapshot();
      final id = sc.nextElementId();
      sc.elements.add(PlayElement(id: id, type: 'obstaculo', x: m.dx, y: m.dy, x2: m.dx, y2: m.dy));
      _dragging = _H(_Kind.elementEnd, id: id);
      _sel = _H(_Kind.element, id: id);
      setState(() {});
      return;
    }
    if (_tool == _Tool.zone && sc.elements.length < PlayScript.maxElements) {
      _snapshot();
      final id = sc.nextElementId();
      sc.elements.add(PlayElement(id: id, type: 'zona', x: m.dx, y: m.dy, r: 0.2));
      _dragging = _H(_Kind.zoneRadius, id: id);
      _sel = _H(_Kind.element, id: id);
      setState(() {});
      return;
    }
    final h = _near(raw);
    if (h == null) return;
    _snapshot();
    _dragging = h;
    setState(() => _sel = h);
  }

  void _panUpdate(Offset raw) {
    if (_dragging == null) return;
    _moveTo(_dragging!, raw);
    setState(() {});
  }

  void _panEnd() {
    if (_dragging == null) return;
    // Una barra de largo cero se vuelve una barra vertical de 1,4 m.
    final d = _dragging!;
    if (d.kind == _Kind.elementEnd) {
      final e = sc.elementById(d.id);
      if (e != null && (e.end - e.at).distance < 0.2) {
        e
          ..y = PlayScript.clampY(e.y - 0.7)
          ..x2 = e.x
          ..y2 = PlayScript.clampY(e.y + 1.4);
      }
    }
    _dragging = null;
    _changed();
  }

  void _limit(String what) => _notice('Llegaste al máximo de $what.');

  void _notice(String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  void _deleteSelected() {
    final s = _sel;
    if (s == null) return;
    _snapshot();
    switch (s.kind) {
      case _Kind.ball:
        sc.balls.removeWhere((b) => b.id == s.id);
      case _Kind.element || _Kind.elementEnd || _Kind.zoneRadius:
        sc.elements.removeWhere((e) => e.id == s.id);
      case _Kind.target:
        sc.throws.removeAt(s.i);
      case _Kind.via:
        sc.throws[s.i]
          ..viaX = null
          ..viaY = null;
      case _Kind.hit:
        sc.throws[s.i].hits.removeAt(s.j);
    }
    sc.renumber();
    _sel = null;
    _changed();
  }

  // ── Acciones del lanzamiento ──────────────────────────────────────

  /// Final por defecto de una bola golpeada: sigue la dirección del golpe 0,8 m.
  Offset _defaultHitEnd(int i, String ballId) {
    final t = sc.throws[i];
    final at = sc.positionsBefore(i)[ballId] ?? t.to;
    final from = t.via ?? t.from;
    final d = at - from;
    final dir = d.distance == 0 ? const Offset(1, 0) : d / d.distance;
    return _clamp(at + dir * 0.8);
  }

  void _setKind(int i, String kind) {
    _snapshot();
    final t = sc.throws[i];
    t.kind = kind;
    final before = sc.positionsBefore(i);
    if (kind == 'empuja' && !t.hits.any((h) => sc.colorOf(h.ballId) == 'blanca')) {
      final jack = sc.idsBefore(i).where((id) => sc.colorOf(id) == 'blanca').firstOrNull;
      if (jack != null) {
        final end = _defaultHitEnd(i, jack);
        t.hits.add(PlayHit(ballId: jack, toX: end.dx, toY: end.dy));
      } else {
        _notice('Pon la blanca en la cancha para empujarla.');
      }
    }
    if (kind == 'montar') {
      if (t.onBallId == null) {
        // La bola más cercana al destino.
        String? best;
        var bestD = double.infinity;
        for (final e in before.entries) {
          final d = (e.value - t.to).distance;
          if (d < bestD) {
            best = e.key;
            bestD = d;
          }
        }
        t.onBallId = best;
      }
      final on = before[t.onBallId];
      if (on != null) {
        t
          ..toX = on.dx
          ..toY = on.dy;
      }
    } else {
      t.onBallId = null;
    }
    _changed();
  }

  void _setColor(int i, String color) {
    _snapshot();
    final t = sc.throws[i];
    t.color = color;
    // Individual: roja en el 3, azul en el 4.
    if (color == 'roja' && t.box == 4) t.box = 3;
    if (color == 'azul' && t.box == 3) t.box = 4;
    _changed();
  }

  void _toggleHit(int i, String ballId, bool on) {
    _snapshot();
    final t = sc.throws[i];
    if (on) {
      final end = _defaultHitEnd(i, ballId);
      t.hits.add(PlayHit(ballId: ballId, toX: end.dx, toY: end.dy));
      if (t.kind == 'rodando' || t.kind == 'aerea' || t.kind == 'banda') t.kind = 'desplaza';
    } else {
      t.hits.removeWhere((h) => h.ballId == ballId);
    }
    _changed();
  }

  void _place(_H h) {
    setState(() {
      _placing = h;
      _sel = h;
      _tool = _Tool.select;
    });
    _notice('Toca la cancha donde termina.');
  }

  Future<void> _openActionSheet(int i) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: i < sc.throws.length
                  ? _actionPanel(i, update: (fn) {
                      fn();
                      setSheet(() {});
                    }, close: () => Navigator.pop(ctx))
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.textSecondary)),
      );

  /// Panel de acciones de un lanzamiento (en línea en pantallas anchas; en una hoja en el teléfono).
  Widget _actionPanel(int i, {required void Function(VoidCallback) update, VoidCallback? close}) {
    final t = sc.throws[i];
    final ids = sc.idsBefore(i);
    final hitIds = t.hits.map((h) => h.ballId).toSet();
    final zones = sc.zones;
    void act(VoidCallback fn) => update(fn);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        CircleAvatar(radius: 7, backgroundColor: playBallColor(t.color)),
        const SizedBox(width: 6),
        Expanded(
          child: Text('Lanzamiento ${i + 1} · ${t.color} desde el cajón ${t.box}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        TextButton(
          onPressed: () {
            close?.call();
            _snapshot();
            sc.throws.removeAt(i);
            sc.renumber();
            _sel = null;
            _changed();
          },
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Borrar'),
        ),
      ]),
      _label('Bola y cajón'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final c in const ['roja', 'azul', 'blanca'])
          ChoiceChip(
            avatar: CircleAvatar(radius: 7, backgroundColor: playBallColor(c)),
            label: Text(_cap(c)),
            selected: t.color == c,
            onSelected: (_) => act(() => _setColor(i, c)),
          ),
        const SizedBox(width: 8),
        for (var b = 1; b <= 6; b++)
          ChoiceChip(
            label: Text('$b'),
            selected: t.box == b,
            onSelected: (_) => act(() {
              _snapshot();
              t.box = b;
              _changed();
            }),
          ),
      ]),
      _label('Acción'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final k in PlayScript.kinds)
          ChoiceChip(
            label: Text(PlayScript.kindLabels[k]!),
            selected: t.kind == k,
            onSelected: (_) => act(() => _setKind(i, k)),
          ),
      ]),
      if (t.kind != 'aerea' && t.kind != 'montar' && t.kind != 'banda') ...[
        _label('Recorrido'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          ChoiceChip(
            avatar: const Icon(Icons.radio_button_unchecked_rounded, size: 16),
            label: const Text('Pasa por un punto'),
            selected: t.via != null,
            onSelected: (_) {
              close?.call();
              if (t.via == null) {
                _snapshot();
                final mid = Offset((t.from.dx + t.toX) / 2, (t.from.dy + t.toY) / 2 + 0.6);
                t
                  ..viaX = _clamp(mid).dx
                  ..viaY = _clamp(mid).dy;
                _changed();
              }
              _place(_H(_Kind.via, i: i));
            },
          ),
          ChoiceChip(
            label: const Text('Recta'),
            selected: t.via == null,
            onSelected: (_) => act(() {
              _snapshot();
              t
                ..viaX = null
                ..viaY = null;
              _changed();
            }),
          ),
        ]),
      ],
      if (t.kind == 'montar') ...[
        _label('Queda encima de'),
        if (ids.isEmpty)
          const Text('No hay bolas en la cancha.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final id in ids)
              ChoiceChip(
                avatar: CircleAvatar(radius: 7, backgroundColor: playBallColor(sc.colorOf(id) ?? 'blanca')),
                label: Text(sc.ballLabel(id)),
                selected: t.onBallId == id,
                onSelected: (_) => act(() {
                  _snapshot();
                  t.onBallId = id;
                  final on = sc.positionsBefore(i)[id];
                  if (on != null) {
                    t
                      ..toX = on.dx
                      ..toY = on.dy;
                  }
                  _changed();
                }),
              ),
          ]),
      ],
      _label('Bolas que desplaza y dónde terminan'),
      if (ids.isEmpty)
        const Text('No hay otras bolas en la cancha todavía.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
      else ...[
        for (var j = 0; j < t.hits.length; j++)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.neutral8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(children: [
              CircleAvatar(radius: 7, backgroundColor: playBallColor(sc.colorOf(t.hits[j].ballId) ?? 'blanca')),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${sc.ballLabel(t.hits[j].ballId)} → termina a ${_m(t.hits[j].toX - 2.5)}',
                    style: const TextStyle(fontSize: 13)),
              ),
              TextButton(
                onPressed: () {
                  close?.call();
                  _place(_H(_Kind.hit, i: i, j: j));
                },
                child: const Text('Ubicar final'),
              ),
              IconButton(
                tooltip: 'Quitar',
                visualDensity: VisualDensity.compact,
                onPressed: () => act(() => _toggleHit(i, t.hits[j].ballId, false)),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ]),
          ),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final id in ids.where((id) => !hitIds.contains(id)))
            ActionChip(
              avatar: CircleAvatar(radius: 7, backgroundColor: playBallColor(sc.colorOf(id) ?? 'blanca')),
              label: Text('＋ ${sc.ballLabel(id)}'),
              onPressed: () => act(() => _toggleHit(i, id, true)),
            ),
        ]),
      ],
      if (t.kind != 'montar') ...[
        _label('Dónde termina la ${t.color}'),
        Row(children: [
          Expanded(child: Text('A ${_m(t.toX - 2.5)} de la línea de lanzamiento', style: const TextStyle(fontSize: 13))),
          TextButton.icon(
            onPressed: () {
              close?.call();
              _place(_H(_Kind.target, i: i));
            },
            icon: const Icon(Icons.place_outlined, size: 18),
            label: const Text('Ubicar'),
          ),
        ]),
      ],
      _label('Éxito si…'),
      if (zones.isEmpty)
        const Text('Agrega una zona objetivo para definir cuándo vale.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
      else
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final z in zones)
            ChoiceChip(
              avatar: const Icon(Icons.adjust_rounded, size: 16, color: BocciaCourt.zoneColor),
              label: Text('la ${t.color} queda en ${sc.zoneLabel(z.id)}'),
              selected: t.successZoneId == z.id,
              onSelected: (_) => act(() {
                _snapshot();
                t.successZoneId = z.id;
                _changed();
              }),
            ),
          ChoiceChip(
            label: const Text('Sin condición'),
            selected: t.successZoneId == null,
            onSelected: (_) => act(() {
              _snapshot();
              t.successZoneId = null;
              _changed();
            }),
          ),
        ]),
      if (close != null) ...[
        const SizedBox(height: 14),
        FilledButton(
          onPressed: close,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(44)),
          child: const Text('Listo'),
        ),
      ],
    ]);
  }

  // ── UI ────────────────────────────────────────────────────────────

  String get _hint {
    if (_placing != null) return 'Toca la cancha donde termina.';
    return switch (_tool) {
      _Tool.select => _sel == null
          ? 'Toca una bola, un elemento o el final de una flecha para elegirlo; arrástralo para moverlo.'
          : 'Arrastra para mover. Toca otro elemento para elegirlo.',
      _Tool.blanca || _Tool.roja || _Tool.azul => 'Bola ${_tool.name}: toca la cancha para ponerla.',
      _Tool.cone => 'Cono: toca la cancha para poner uno; sigue poniendo hasta cambiar de herramienta.',
      _Tool.obstacle => 'Obstáculo: arrastra de un punto a otro para dibujar la barra (o toca para una barra de 1,4 m).',
      _Tool.zone => 'Zona objetivo: toca para ponerla o arrastra desde el centro para darle tamaño.',
      _Tool.throwBall => 'Lanzamiento: toca dónde queda la bola lanzada.',
      _Tool.via => 'Punto de paso: toca por dónde pasa la bola del lanzamiento elegido.',
    };
  }

  static const _tools = <(_Tool, String)>[
    (_Tool.blanca, 'Blanca'),
    (_Tool.roja, 'Roja'),
    (_Tool.azul, 'Azul'),
    (_Tool.cone, 'Cono'),
    (_Tool.obstacle, 'Obstáculo'),
    (_Tool.zone, 'Zona objetivo'),
    (_Tool.throwBall, 'Lanzamiento'),
    (_Tool.via, 'Punto de paso'),
    (_Tool.select, 'Mover / seleccionar'),
  ];

  Widget _toolIcon(_Tool t) => switch (t) {
        _Tool.blanca || _Tool.roja || _Tool.azul => Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: playBallColor(t.name),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
        _Tool.cone => const Icon(Icons.change_history_rounded, size: 18, color: BocciaCourt.coneColor),
        _Tool.obstacle => const Icon(Icons.horizontal_rule_rounded, size: 20, color: BocciaCourt.obstacleColor),
        _Tool.zone => const Icon(Icons.adjust_rounded, size: 18, color: BocciaCourt.zoneColor),
        _Tool.throwBall => const Icon(Icons.call_made_rounded, size: 18),
        _Tool.via => const Icon(Icons.radio_button_unchecked_rounded, size: 18, color: AppColors.primary),
        _Tool.select => const Icon(Icons.pan_tool_alt_outlined, size: 18),
      };

  void _pickTool(_Tool t) => setState(() {
        _tool = t;
        _placing = null;
        _playing = false;
      });

  Widget _palette() {
    Widget section(String t) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 2),
          child: Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.neutral5, letterSpacing: 0.6)),
        );
    Widget tile(_Tool t, String label) {
      final on = _tool == t;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Material(
          color: on ? AppColors.primary.withValues(alpha: 0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _pickTool(t),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: on ? AppColors.primary : AppColors.neutral8, width: on ? 2 : 1),
              ),
              child: Row(children: [
                SizedBox(width: 22, child: Center(child: _toolIcon(t))),
                const SizedBox(width: 8),
                Expanded(child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
        ),
      );
    }

    return _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Herramientas', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      section('BOLAS'),
      for (final (t, l) in _tools.take(3)) tile(t, l),
      section('ELEMENTOS'),
      for (final (t, l) in _tools.skip(3).take(3)) tile(t, l),
      section('ACCIONES'),
      for (final (t, l) in _tools.skip(6)) tile(t, l),
      const SizedBox(height: 10),
      Text(_hint, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    ]));
  }

  Widget _toolChips() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (t, l) in _tools)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                avatar: _toolIcon(t),
                label: Text(l == 'Mover / seleccionar' ? 'Mover' : l),
                selected: _tool == t,
                onSelected: (_) => _pickTool(t),
              ),
            ),
        ]),
      );

  Widget _card(Widget child, {EdgeInsets padding = const EdgeInsets.all(14)}) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: child,
      );

  Widget _court(double maxWidth) {
    final w = math.min(maxWidth, 900.0);
    final h = w * BocciaCourt.width / BocciaCourt.length;
    final k = w / BocciaCourt.length;
    Offset m(Offset local) => local / k;
    if (_playing) {
      _preview ??= sc.copy();
      return SizedBox(
        width: w,
        child: BocciaShotAnimation(
          code: null,
          name: '',
          partName: '',
          setup: SectionSetup.empty,
          ownDiagonal: false,
          script: _preview,
        ),
      );
    }
    return GestureDetector(
      onTapUp: (d) => _tap(m(d.localPosition)),
      onPanStart: (d) => _panStart(m(d.localPosition)),
      onPanUpdate: (d) => _panUpdate(m(d.localPosition)),
      onPanEnd: (_) => _panEnd(),
      child: MouseRegion(
        cursor: _tool == _Tool.select ? SystemMouseCursors.basic : SystemMouseCursors.precise,
        child: CustomPaint(
          size: Size(w, h),
          painter: _EditorPainter(sc, _sel, _ownBox, playBallColor(_ownColor)),
        ),
      ),
    );
  }

  Widget _toolbar() => Wrap(spacing: 6, runSpacing: 6, children: [
        ActionChip(
          avatar: Icon(_playing ? Icons.edit_rounded : Icons.play_arrow_rounded, size: 18),
          label: Text(_playing ? 'Editar' : 'Reproducir'),
          onPressed: sc.isEmpty ? null : () => setState(() => _playing = !_playing),
        ),
        ActionChip(
          avatar: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Deshacer'),
          onPressed: _undo.isEmpty || _playing ? null : _restore,
        ),
        FilterChip(
          avatar: const Icon(Icons.grid_4x4_rounded, size: 16),
          label: const Text('Ajustar a la cuadrícula'),
          selected: _snap,
          onSelected: (v) => setState(() => _snap = v),
        ),
        if (_sel != null && !_playing)
          ActionChip(
            avatar: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
            label: const Text('Borrar'),
            onPressed: _deleteSelected,
          ),
      ]);

  Widget _steps() {
    final cones = sc.elements.where((e) => e.type == 'cono').length;
    final bars = sc.elements.where((e) => e.type == 'obstaculo').length;
    final zones = sc.zones.length;
    final extras = [
      if (cones > 0) '$cones ${cones == 1 ? 'cono' : 'conos'}',
      if (bars > 0) '$bars ${bars == 1 ? 'obstáculo' : 'obstáculos'}',
      if (zones > 0) zones == 1 ? 'zona objetivo' : '$zones zonas objetivo',
    ];
    final selThrow = _selThrow;
    final offset = sc.balls.isEmpty && extras.isEmpty ? 1 : 2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Pasos de la jugada', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      if (sc.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Elige una herramienta y toca la cancha para empezar.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ),
      if (sc.balls.isNotEmpty || extras.isNotEmpty)
        _stepTile(
          '1',
          'Inicio',
          [
            for (final b in sc.balls) '${sc.ballLabel(b.id)} a ${_m(b.x - 2.5)}',
            ...extras,
          ].join(' · '),
        ),
      for (var i = 0; i < sc.throws.length; i++)
        _stepTile(
          '${i + offset}',
          '${_cap(sc.throws[i].color)} · cajón ${sc.throws[i].box} · ${PlayScript.kindLabels[sc.throws[i].kind]}',
          describeThrow(sc, i),
          dot: playBallColor(sc.throws[i].color),
          selected: selThrow == i,
          onTap: () => setState(() {
            _sel = _H(_Kind.target, i: i);
            _tool = _Tool.select;
          }),
          onEdit: () {
            setState(() => _sel = _H(_Kind.target, i: i));
            if (!_wide) _openActionSheet(i);
          },
        ),
    ]);
  }

  Widget _stepTile(String n, String title, String body,
          {Color? dot, bool selected = false, VoidCallback? onTap, VoidCallback? onEdit}) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.primary : AppColors.neutral8, width: selected ? 1.6 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 11,
              backgroundColor: AppColors.primary,
              child: Text(n, style: const TextStyle(color: AppColors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (dot != null) ...[CircleAvatar(radius: 6, backgroundColor: dot), const SizedBox(width: 5)],
                  Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
                ]),
                const SizedBox(height: 2),
                Text(body, style: const TextStyle(fontSize: 12.5)),
              ]),
            ),
            if (onEdit != null) TextButton(onPressed: onEdit, child: const Text('Editar')),
          ]),
        ),
      );

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Salir sin guardar'),
        content: const Text('Los cambios de la jugada se pierden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir editando')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final wide = _wide;
    final selThrow = _selThrow;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.white,
          elevation: 0,
          centerTitle: true,
          title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed: () {
                  _dirty = false;
                  Navigator.of(context).pop(sc);
                },
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                child: const Text('Listo'),
              ),
            ),
          ],
        ),
        body: wide
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 200, child: SingleChildScrollView(child: _palette())),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _card(LayoutBuilder(
                          builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              const Expanded(
                                child: Text('Cancha', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              ),
                              _toolbar(),
                            ]),
                            const SizedBox(height: 10),
                            Center(child: _court(box.maxWidth)),
                            if (_placing != null) ...[
                              const SizedBox(height: 6),
                              Text(_hint, style: const TextStyle(fontSize: 12, color: AppColors.primary)),
                            ],
                          ]),
                        )),
                        if (selThrow != null && !_playing) ...[
                          const SizedBox(height: 12),
                          _card(_actionPanel(selThrow, update: (fn) => setState(fn))),
                        ],
                      ]),
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(width: 330, child: SingleChildScrollView(child: _card(_steps()))),
                ]),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                children: [
                  _toolChips(),
                  const SizedBox(height: 8),
                  _card(LayoutBuilder(builder: (context, box) => Center(child: _court(box.maxWidth))),
                      padding: const EdgeInsets.all(8)),
                  const SizedBox(height: 6),
                  Text(_hint,
                      style: TextStyle(fontSize: 12, color: _placing != null ? AppColors.primary : AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  _toolbar(),
                  if (selThrow != null && !_playing) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openActionSheet(selThrow),
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text('Acción del lanzamiento ${selThrow + 1}'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _card(_steps(), padding: const EdgeInsets.all(12)),
                ],
              ),
      ),
    );
  }
}

class _EditorPainter extends CustomPainter {
  final PlayScript sc;
  final _H? sel;
  final int ownBox;
  final Color ownColor;
  _EditorPainter(this.sc, this.sel, this.ownBox, this.ownColor);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / BocciaCourt.length;
    Offset p(Offset m) => m * k;
    BocciaCourt.clip(canvas, size);
    BocciaCourt.paintBase(canvas, size, box: ownBox, highlight: ownColor, grid: true);
    BocciaCourt.paintAthlete(canvas, k, box: ownBox, shirt: ownColor);

    for (final e in sc.elements) {
      BocciaCourt.paintElement(canvas, k, e.type, e.at,
          end: e.end, radius: e.radius, selected: sel?.kind == _Kind.element && sel?.id == e.id);
      if (e.type == 'zona') {
        final tp = TextPainter(
          text: TextSpan(
            text: sc.zones.length > 1 ? 'ZONA ${sc.zones.indexOf(e) + 1}' : 'ZONA OBJETIVO',
            style: const TextStyle(color: BocciaCourt.zoneColor, fontSize: 10, fontWeight: FontWeight.w800),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, p(e.at) - Offset(tp.width / 2, e.radius * k + tp.height + 2));
      }
      if (sel?.id == e.id && e.type == 'obstaculo') {
        for (final q in [e.at, e.end]) {
          canvas.drawRect(Rect.fromCenter(center: p(q), width: 9, height: 9), Paint()..color = AppColors.primary);
        }
      }
      if (sel?.id == e.id && e.type == 'zona') {
        canvas.drawCircle(p(e.at + Offset(e.radius, 0)), 5, Paint()..color = AppColors.primary);
      }
    }

    final r = math.max(0.2 * k, 6.0);
    final line = Paint()
      ..color = const Color(0xFF1F2A33).withValues(alpha: 0.55)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    void arrowHead(Offset from, Offset to, Color color) {
      final d = to - from;
      if (d.distance < 1) return;
      final u = d / d.distance;
      final n = Offset(-u.dy, u.dx);
      final tip = to - u * r;
      final a = tip - u * 9 + n * 5;
      final b = tip - u * 9 - n * 5;
      canvas.drawPath(
          Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy)
            ..close(),
          Paint()..color = color);
    }

    void dashed(Path path, Paint paint) {
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 11) {
          canvas.drawPath(metric.extractPath(d, math.min(d + 6, metric.length)), paint);
        }
      }
    }

    void badge(Offset at, String text) {
      canvas.drawCircle(at, 9, Paint()..color = AppColors.primary);
      final tp = TextPainter(
        text: TextSpan(text: text, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }

    final arrow = const Color(0xFF1F2A33).withValues(alpha: 0.7);
    for (var i = 0; i < sc.throws.length; i++) {
      final t = sc.throws[i];
      final before = sc.positionsBefore(i);
      final from = p(t.from);
      final end = t.kind == 'montar' && before[t.onBallId] != null ? p(before[t.onBallId]!) : p(t.to);
      final path = Path()..moveTo(from.dx, from.dy);
      var last = from;
      Offset label;
      switch (t.kind) {
        case 'aerea' || 'montar':
          final mid = (from + end) / 2 - Offset(0, 1.1 * k);
          path.quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy);
          label = (from + end) / 2 - Offset(0, 0.65 * k);
          last = mid;
          dashed(path, line);
        case 'banda':
          final wall = p(Offset((t.from.dx + t.toX) / 2 + 0.4, t.toY < 3 ? 0.15 : 5.85));
          path
            ..lineTo(wall.dx, wall.dy)
            ..lineTo(end.dx, end.dy);
          label = wall + Offset(0, t.toY < 3 ? 12 : -12);
          last = wall;
          canvas.drawPath(path, line);
        default:
          final via = t.via == null ? null : p(t.via!);
          if (via != null) {
            path.quadraticBezierTo(2 * via.dx - (from.dx + end.dx) / 2, 2 * via.dy - (from.dy + end.dy) / 2, end.dx, end.dy);
            last = via;
            label = (from + via) / 2 - const Offset(0, 11);
          } else {
            path.lineTo(end.dx, end.dy);
            label = (from + end) / 2 - const Offset(0, 11);
          }
          canvas.drawPath(path, line);
      }
      arrowHead(last, end, arrow);
      badge(label, '${i + 1}');

      if (t.via != null && t.kind != 'aerea' && t.kind != 'montar' && t.kind != 'banda') {
        final v = p(t.via!);
        canvas.drawCircle(v, 6, Paint()..color = Colors.white);
        canvas.drawCircle(v, 6, Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }

      for (final h in t.hits) {
        final at = before[h.ballId];
        if (at == null) continue;
        final hp = Path()
          ..moveTo(p(at).dx, p(at).dy)
          ..lineTo(p(h.to).dx, p(h.to).dy);
        dashed(hp, Paint()
          ..color = const Color(0xFF6D7580)
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke);
        arrowHead(p(at), p(h.to), const Color(0xFF6D7580));
        final c = playBallColor(sc.colorOf(h.ballId) ?? 'blanca');
        // Donde estaba (fantasma) y donde termina.
        canvas.drawCircle(p(at), r, Paint()..color = c.withValues(alpha: 0.28));
        BocciaCourt.paintBall(canvas, p(h.to), r, c);
      }
    }

    // Bolas iniciales (si no fueron desplazadas se ven en su lugar) y lanzadas.
    final moved = {for (final t in sc.throws) ...t.hits.map((h) => h.ballId)};
    for (final b in sc.balls) {
      if (!moved.contains(b.id)) BocciaCourt.paintBall(canvas, p(b.at), r, playBallColor(b.color));
    }
    for (var i = 0; i < sc.throws.length; i++) {
      final t = sc.throws[i];
      if (moved.contains(t.id)) continue;
      final on = t.kind == 'montar' ? sc.positionsBefore(i)[t.onBallId] : null;
      if (on != null) {
        BocciaCourt.paintBall(canvas, p(on) + const Offset(-2, -4), r * 1.12, playBallColor(t.color));
      } else {
        BocciaCourt.paintBall(canvas, p(t.to), r, playBallColor(t.color));
      }
    }

    // Elemento elegido.
    final s = sel;
    Offset? at;
    if (s != null) {
      switch (s.kind) {
        case _Kind.ball:
          for (final b in sc.balls) {
            if (b.id == s.id) at = b.at;
          }
        case _Kind.target:
          if (s.i < sc.throws.length) at = sc.throws[s.i].to;
        case _Kind.via:
          if (s.i < sc.throws.length) at = sc.throws[s.i].via;
        case _Kind.hit:
          if (s.i < sc.throws.length && s.j < sc.throws[s.i].hits.length) at = sc.throws[s.i].hits[s.j].to;
        default:
          break;
      }
    }
    if (at != null) {
      canvas.drawCircle(p(at), r + 5, Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5);
    }
    BocciaCourt.paintBorder(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _EditorPainter old) => true;
}
