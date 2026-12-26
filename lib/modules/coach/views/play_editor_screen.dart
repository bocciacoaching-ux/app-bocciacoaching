import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import '../../shared/widgets/court_drawing.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
  final force = t.force == null ? '' : ' (${(PlayScript.forceLabels[t.force] ?? t.force!).toLowerCase()})';
  parts.add(switch (t.kind) {
    'aerea' when t.land != null => 'playEditor.entraAereaPicaSigue'.trParams({'a': '$force', 'b': '${_m(t.land!.dx - 2.5)}'}),
    'aerea' => 'playEditor.entraAerea'.trParams({'a': '$force'}),
    'banda' => 'playEditor.rebotaBanda'.tr,
    'desplaza' => 'pe.desplaza'.tr,
    'montar' => 'pe.sube'.tr,
    'empuja' => 'playEditor.empujaBlanca'.tr,
    'bloquea' => 'playEditor.bloqueaRuedaTapaPaso'.tr,
    _ => 'pe.rueda'.tr,
  });
  if (t.kind != 'aerea' && t.force != null) parts[0] = '${parts[0]}$force';
  // "…pica a 6,3 m y sigue rodando, choca la azul…"
  if (t.land != null && t.hits.isNotEmpty) parts[0] = '${parts[0]},';
  if (t.via != null) parts.add('playEditor.pasandoPorPuntoPaso'.tr);
  final before = sc.positionsBefore(i);
  if (t.hits.isNotEmpty) {
    String hitText(PlayHit h) {
      final name = sc.ballLabel(h.ballId).toLowerCase();
      if (h.out) return 'playEditor.saleCancha'.trParams({'a': '$name'});
      final leaves = sc.zones.any((z) => before[h.ballId] != null && z.contains(before[h.ballId]!) && !z.contains(h.to));
      return 'pe.terminaA'.trParams({'a': name, 'b': _m(h.toX - 2.5), 'c': leaves ? 'pe.fueraZona'.tr : ''});
    }

    final direct = t.hits.where((h) => h.by == null).map(hitText).join(', ');
    if (direct.isNotEmpty) parts.add('${'pe.choca'.tr} $direct');
    for (final h in t.hits.where((h) => h.by != null)) {
      parts.add('playEditor.suVezMueve'.trParams({'a': '${sc.ballLabel(h.by!).toLowerCase()}', 'b': '${hitText(h)}'}));
    }
  }
  if (t.kind == 'montar' && t.onBallId != null) {
    parts.add('playEditor.quedaEncima'.trParams({'a': '${sc.ballLabel(t.onBallId!).toLowerCase()}'}));
  } else if (t.out) {
    parts.add('playEditor.saleCancha2'.tr);
  } else {
    parts.add('playEditor.queda'.trParams({'a': '${_m(t.toX - 2.5)}'}));
  }
  var text = parts
      .join(' ')
      .replaceFirst('${'pe.desplaza'.tr} ${'pe.choca'.tr}', 'pe.chocaCap'.tr)
      .replaceAll(' ; ', '; ');
  if (t.successZoneId != null) text += 'playEditor.valeSiQueda'.trParams({'a': '${sc.zoneLabel(t.successZoneId!)}'});
  if (t.failZoneId != null) text += 'playEditor.noValeSiQueda'.trParams({'a': '${sc.zoneLabel(t.failZoneId!)}'});
  return text;
}

enum _Tool { select, blanca, roja, azul, cone, obstacle, zone, forbidden, arrow, measure, line, text, throwBall, via }

enum _Kind { ball, element, elementEnd, zoneRadius, target, via, land, hit }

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
/// obstáculos, zonas objetivo y prohibidas, flechas, medidas, líneas en el piso, textos,
/// lanzamientos, puntos de paso), acciones de cada lanzamiento (rodando, aérea con o sin pique, banda,
/// desplaza, montar, empuja la blanca, bloquea), carambolas, bolas que salen,
/// dónde terminan las bolas y cuándo vale. Devuelve la jugada al tocar "Listo".
class PlayEditorScreen extends StatefulWidget {
  final PlayScript initial;
  final String? _title;
  String get title => _title ?? 'pe.jugada'.tr;

  /// Color y cajón del atleta para los lanzamientos nuevos.
  final String ownColor;
  final int ownBox;

  const PlayEditorScreen({
    super.key,
    required this.initial,
    String? title,
    this.ownColor = 'roja',
    this.ownBox = 3,
  }) : _title = title;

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
        _Kind.target || _Kind.via || _Kind.land || _Kind.hit => _sel!.i,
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
      case _Kind.land:
        return h.i < sc.throws.length ? sc.throws[h.i].land : null;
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
        if (e.hasEnd) {
          // La barra o la flecha se mueve entera.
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
        // Una bola lanzada que sale queda en el borde de la cancha.
        final to = t.out ? PlayHit.edgeOf(m) : m;
        t
          ..toX = to.dx
          ..toY = to.dy;
      case _Kind.land:
        sc.throws[h.i]
          ..landX = m.dx
          ..landY = m.dy;
      case _Kind.via:
        sc.throws[h.i]
          ..viaX = m.dx
          ..viaY = m.dy;
      case _Kind.hit:
        final hit = sc.throws[h.i].hits[h.j];
        // Una bola que sale queda en el borde de la cancha.
        final to = hit.out ? PlayHit.edgeOf(m) : m;
        hit
          ..toX = to.dx
          ..toY = to.dy;
    }
  }

  List<_H> get _handles => [
        for (final e in sc.elements) ...[
          _H(_Kind.element, id: e.id),
          if (e.hasEnd) _H(_Kind.elementEnd, id: e.id),
          if (e.isArea && _sel == _H(_Kind.element, id: e.id)) _H(_Kind.zoneRadius, id: e.id),
        ],
        for (final b in sc.balls) _H(_Kind.ball, id: b.id),
        for (var i = 0; i < sc.throws.length; i++) ...[
          _H(_Kind.target, i: i),
          if (sc.throws[i].via != null) _H(_Kind.via, i: i),
          if (sc.throws[i].land != null) _H(_Kind.land, i: i),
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
      for (final z in sc.elements.reversed) {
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
      case _Tool.text:
        if (sc.elements.length >= PlayScript.maxElements) return _limit('elementos');
        _addText(m);
      case _Tool.cone || _Tool.obstacle || _Tool.zone || _Tool.forbidden || _Tool.arrow || _Tool.measure || _Tool.line:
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
          _Tool.arrow || _Tool.measure => PlayElement(
              id: id,
              type: _tool == _Tool.arrow ? 'flecha' : 'medida',
              x: PlayScript.clampX(m.dx - 0.6),
              y: m.dy,
              x2: PlayScript.clampX(m.dx + 0.6),
              y2: m.dy),
          // Línea en el piso: de banda a banda en esa distancia.
          _Tool.line => PlayElement(id: id, type: 'linea', x: m.dx, y: 0, x2: m.dx, y2: 6),
          _Tool.zone => PlayElement(id: id, type: 'zona', x: m.dx, y: m.dy, r: 0.6),
          _Tool.forbidden => PlayElement(id: id, type: 'prohibida', x: m.dx, y: m.dy, r: 0.6),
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
          _notice('playEditor.primeroAgregaLanzamiento'.tr);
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
    final twoPoints = {
      _Tool.obstacle: 'obstaculo',
      _Tool.arrow: 'flecha',
      _Tool.measure: 'medida',
      _Tool.line: 'linea',
    }[_tool];
    if (twoPoints != null && sc.elements.length < PlayScript.maxElements) {
      _snapshot();
      final id = sc.nextElementId();
      sc.elements.add(PlayElement(id: id, type: twoPoints, x: m.dx, y: m.dy, x2: m.dx, y2: m.dy));
      _dragging = _H(_Kind.elementEnd, id: id);
      _sel = _H(_Kind.element, id: id);
      setState(() {});
      return;
    }
    if ((_tool == _Tool.zone || _tool == _Tool.forbidden) && sc.elements.length < PlayScript.maxElements) {
      _snapshot();
      final id = sc.nextElementId();
      sc.elements
          .add(PlayElement(id: id, type: _tool == _Tool.forbidden ? 'prohibida' : 'zona', x: m.dx, y: m.dy, r: 0.2));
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
    // Una barra de largo cero se vuelve una barra vertical de 1,4 m; una flecha, una de 1,2 m.
    final d = _dragging!;
    if (d.kind == _Kind.elementEnd) {
      final e = sc.elementById(d.id);
      if (e != null && (e.end - e.at).distance < 0.2) {
        if (e.type == 'flecha' || e.type == 'medida') {
          e.x2 = PlayScript.clampX(e.x + 1.2);
          e.y2 = e.y;
        } else if (e.type == 'linea') {
          e
            ..y = 0
            ..x2 = e.x
            ..y2 = 6;
        } else {
          e
            ..y = PlayScript.clampY(e.y - 0.7)
            ..x2 = e.x
            ..y2 = PlayScript.clampY(e.y + 1.4);
        }
      }
    }
    _dragging = null;
    _changed();
  }

  void _limit(String what) => _notice('playEditor.llegasteMaximo'.trParams({'a': '$what'}));

  void _notice(String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  /// Pide el texto de una etiqueta. Null si se cancela.
  Future<String?> _askText(String title, {String initial = ''}) async {
    final c = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(hintText: 'playEditor.ejAbrirPorAqui'.tr),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, c.text), child: Text('athleteAddDialogs.listo'.tr)),
        ],
      ),
    );
    c.dispose();
    return r?.trim();
  }

  Future<void> _addText(Offset m) async {
    final text = await _askText('playEditor.textoCancha'.tr);
    if (!mounted || text == null || text.isEmpty) return;
    _snapshot();
    final id = sc.nextElementId();
    sc.elements.add(PlayElement(id: id, type: 'texto', x: m.dx, y: m.dy, label: text));
    _sel = _H(_Kind.element, id: id);
    _changed();
  }

  /// Elemento elegido (para su panel).
  PlayElement? get _selElement => switch (_sel?.kind) {
        _Kind.element || _Kind.elementEnd || _Kind.zoneRadius => sc.elementById(_sel!.id),
        _ => null,
      };

  Future<void> _renameElement(PlayElement e) async {
    final text = await _askText(e.type == 'texto' ? 'playEditor.textoCancha'.tr : 'playEditor.nombre'.trParams({'a': '${PlayElement.labels[e.type]!.toLowerCase()}'}),
        initial: e.label ?? '');
    if (!mounted || text == null) return;
    if (e.type == 'texto' && text.isEmpty) return;
    _snapshot();
    e.label = text.isEmpty ? null : text;
    _changed();
  }

  /// Panel del elemento elegido: nombre o texto, tamaño y borrar.
  Widget _elementPanel(PlayElement e) {
    final name = e.label?.trim() ?? '';
    final hint = switch (e.type) {
      'zona' => 'playEditor.eligelaExitoSiLanzamiento'.tr,
      'prohibida' => 'playEditor.eligelaNoValeSi'.tr,
      'flecha' => 'playEditor.indicaMovimientoIntencionArrastr'.tr,
      'obstaculo' => 'playEditor.arrastraPuntasParaCambiar'.tr,
      'medida' => 'playEditor.mideArrastraPuntasEntre'.trParams({'a': '${PlayElement.distanceText((e.end - e.at).distance)}'}),
      'linea' => 'playEditor.cintaMarcadaPisoEj'.tr,
      'texto' => 'playEditor.arrastraloParaMoverlo'.tr,
      _ => 'playEditor.arrastraloParaMoverlo'.tr,
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Text(PlayElement.labels[e.type]!, style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.body)),
        ),
        TextButton(
          onPressed: _deleteSelected,
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: Text('signatureEditor.borrar'.tr),
        ),
      ]),
      const SizedBox(height: AppSpace.s4),
      Row(children: [
        Expanded(
          child: Text(
            e.type == 'texto' ? '"$name"' : (name.isEmpty ? 'playEditor.sinNombre'.tr : name),
            style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm),
          ),
        ),
        TextButton.icon(
          onPressed: () => _renameElement(e),
          icon: const Icon(Symbols.edit_rounded, size: 18),
          label: Text(e.type == 'texto' ? 'playEditor.cambiarTexto'.tr : (name.isEmpty ? 'pe.ponerNombre' : 'pe.cambiarNombre').tr),
        ),
      ]),
      Text(hint, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
    ]);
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
      case _Kind.land:
        sc.throws[s.i]
          ..landX = null
          ..landY = null;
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
    if (kind != 'aerea') {
      t
        ..landX = null
        ..landY = null;
    }
    final before = sc.positionsBefore(i);
    if (kind == 'empuja' && !t.hits.any((h) => sc.colorOf(h.ballId) == 'blanca')) {
      final jack = sc.idsBefore(i).where((id) => sc.colorOf(id) == 'blanca').firstOrNull;
      if (jack != null) {
        final end = _defaultHitEnd(i, jack);
        t.hits.add(PlayHit(ballId: jack, toX: end.dx, toY: end.dy));
      } else {
        _notice('playEditor.ponBlancaCanchaPara'.tr);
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

  /// La bola lanzada sale de la cancha: queda en el borde y ningún lanzamiento posterior la golpea.
  void _setThrowOut(int i, bool out) {
    _snapshot();
    final t = sc.throws[i];
    t.out = out;
    if (out) {
      final e = PlayHit.edgeOf(t.to);
      t
        ..toX = e.dx
        ..toY = e.dy
        ..successZoneId = null;
    }
    sc.renumber();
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
      if (t.hits.length >= PlayScript.maxHits) {
        _notice('playEditor.maximoBolasDesplazadasPor'.trParams({'a': '${PlayScript.maxHits}'}));
        return;
      }
      final end = _defaultHitEnd(i, ballId);
      t.hits.add(PlayHit(ballId: ballId, toX: end.dx, toY: end.dy));
      // Una aérea con pique conserva su acción: pica y luego golpea (pique y golpe).
      if (t.kind == 'rodando' || (t.kind == 'aerea' && t.land == null) || t.kind == 'banda' || t.kind == 'bloquea') {
        t.kind = 'desplaza';
      }
    } else {
      t.hits.removeWhere((h) => h.ballId == ballId);
      // Las carambolas que dependían de esa bola las golpea ahora la lanzada.
      for (final h in t.hits) {
        if (h.by == ballId) h.by = null;
      }
    }
    _changed();
  }

  /// Quién golpea la bola [j]: la lanzada (null) u otra bola desplazada antes (carambola).
  void _setHitBy(int i, int j, String? by) {
    _snapshot();
    final t = sc.throws[i];
    final h = t.hits[j];
    h.by = by;
    if (by != null) {
      // El golpe sigue la dirección en que llega la bola que golpea.
      final from = t.hits.firstWhere((x) => x.ballId == by).to;
      final at = sc.positionsBefore(i)[h.ballId];
      if (at != null && !h.out) {
        final d = at - (sc.positionsBefore(i)[by] ?? from);
        final dir = d.distance == 0 ? const Offset(1, 0) : d / d.distance;
        final end = _clamp(at + dir * 0.8);
        h
          ..toX = end.dx
          ..toY = end.dy;
      }
    }
    _changed();
  }

  void _setHitOut(int i, int j, bool out) {
    _snapshot();
    final h = sc.throws[i].hits[j];
    h.out = out;
    final to = out ? PlayHit.edgeOf(h.to) : _defaultHitEnd(i, h.ballId);
    h
      ..toX = to.dx
      ..toY = to.dy;
    sc.renumber();
    _changed();
  }

  void _place(_H h) {
    setState(() {
      _placing = h;
      _sel = h;
      _tool = _Tool.select;
    });
    _notice(switch (h.kind) {
      _Kind.land => 'playEditor.tocaCanchaDondePica'.tr,
      _Kind.via => 'playEditor.tocaCanchaPorDonde'.tr,
      _ => 'playEditor.tocaCanchaDondeTermina'.tr,
    });
  }

  Future<void> _openActionSheet(int i) async {
    await showAppModal<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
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
        padding: const EdgeInsets.only(top: AppSpace.s12, bottom: AppSpace.s6),
        child: Text(t, style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w700, fontSize: AppType.label, color: AppColors.textSecondary)),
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
        const SizedBox(width: AppSpace.s6),
        Expanded(
          child: Text('playEditor.lanzamientoDesdeCajon'.trParams({'a': '${i + 1}', 'b': PlayScript.colorLabel(t.color), 'c': '${t.box}'}),
              style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.body)),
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
          child: Text('signatureEditor.borrar'.tr),
        ),
      ]),
      _label('playEditor.bolaCajon'.tr),
      Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
        for (final c in const ['roja', 'azul', 'blanca'])
          ChoiceChip(
            avatar: CircleAvatar(radius: 7, backgroundColor: playBallColor(c)),
            label: Text(_cap(PlayScript.colorLabel(c))),
            selected: t.color == c,
            onSelected: (_) => act(() => _setColor(i, c)),
          ),
        const SizedBox(width: AppSpace.s8),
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
      _label('playEditor.accion'.tr),
      Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
        for (final k in PlayScript.kinds)
          ChoiceChip(
            label: Text(PlayScript.kindLabels[k]!),
            selected: t.kind == k,
            onSelected: (_) => act(() => _setKind(i, k)),
          ),
      ]),
      if (t.kind == 'aerea') ...[
        _label('playEditor.comoCae'.tr),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          ChoiceChip(
            label: Text('playEditor.quedaDondeCae'.tr),
            selected: t.land == null,
            onSelected: (_) => act(() {
              _snapshot();
              t
                ..landX = null
                ..landY = null;
              _changed();
            }),
          ),
          ChoiceChip(
            avatar: const Icon(Symbols.south_east_rounded, size: 16),
            label: Text('playEditor.picaSigueRodando'.tr),
            selected: t.land != null,
            onSelected: (_) {
              close?.call();
              if (t.land == null) {
                _snapshot();
                // Pique a un 70 % del camino; luego el entrenador lo ubica.
                final l = _clamp(Offset(t.from.dx + (t.toX - t.from.dx) * 0.7, t.from.dy + (t.toY - t.from.dy) * 0.7));
                t
                  ..landX = l.dx
                  ..landY = l.dy;
                _changed();
              }
              _place(_H(_Kind.land, i: i));
            },
          ),
        ]),
        if (t.land != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s4),
            child: Text(
                'playEditor.picaLineaRuedaHasta'.trParams({'a': '${_m(t.land!.dx - 2.5)}'}),
                style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
          ),
      ],
      _label('tablero.fuerza'.tr),
      Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
        for (final f in PlayScript.forces)
          ChoiceChip(
            label: Text(PlayScript.forceLabels[f]!),
            selected: (t.force ?? 'media') == f,
            onSelected: (_) => act(() {
              _snapshot();
              t.force = f == 'media' ? null : f;
              _changed();
            }),
          ),
      ]),
      if (t.kind != 'aerea' && t.kind != 'montar' && t.kind != 'banda') ...[
        _label('playEditor.recorrido'.tr),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          ChoiceChip(
            avatar: const Icon(Symbols.radio_button_unchecked_rounded, size: 16),
            label: Text('playEditor.pasaPorPunto'.tr),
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
            label: Text('playEditor.recta'.tr),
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
        _label('playEditor.quedaEncima2'.tr),
        if (ids.isEmpty)
          Text('playEditor.noHayBolasCancha'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary))
        else
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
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
      _label('playEditor.bolasDesplazaDondeTerminan'.tr),
      if (ids.isEmpty)
        Text('playEditor.noHayOtrasBolas'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary))
      else ...[
        for (var j = 0; j < t.hits.length; j++)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s6),
            padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s6, AppSpace.s4, AppSpace.s8),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 7, backgroundColor: playBallColor(sc.colorOf(t.hits[j].ballId) ?? 'blanca')),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                      t.hits[j].out
                          ? 'playEditor.saleCancha3'.trParams({'a': '${sc.ballLabel(t.hits[j].ballId)}'})
                          : 'playEditor.termina'.trParams({'a': '${sc.ballLabel(t.hits[j].ballId)}', 'b': '${_m(t.hits[j].toX - 2.5)}'}),
                      style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm)),
                ),
                TextButton(
                  onPressed: () {
                    close?.call();
                    _place(_H(_Kind.hit, i: i, j: j));
                  },
                  child: Text('playEditor.ubicarFinal'.tr),
                ),
                IconButton(
                  tooltip: 'eq.quitar'.tr,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => act(() => _toggleHit(i, t.hits[j].ballId, false)),
                  icon: const Icon(Symbols.close_rounded, size: 18),
                ),
              ]),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('playEditor.golpea'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text('playEditor.lanzada'.trParams({'a': PlayScript.colorLabel(t.color)})),
                  selected: t.hits[j].by == null,
                  onSelected: (_) => act(() => _setHitBy(i, j, null)),
                ),
                for (final prev in t.hits.take(j))
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    avatar: CircleAvatar(radius: 6, backgroundColor: playBallColor(sc.colorOf(prev.ballId) ?? 'blanca')),
                    label: Text('playEditor.carambola'.trParams({'a': '${sc.ballLabel(prev.ballId)}'})),
                    selected: t.hits[j].by == prev.ballId,
                    onSelected: (_) => act(() => _setHitBy(i, j, prev.ballId)),
                  ),
                FilterChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Symbols.logout_rounded, size: 16),
                  label: Text('playEditor.saleCancha4'.tr),
                  selected: t.hits[j].out,
                  onSelected: (v) => act(() => _setHitOut(i, j, v)),
                ),
              ]),
            ]),
          ),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final id in ids.where((id) => !hitIds.contains(id)))
            ActionChip(
              avatar: CircleAvatar(radius: 7, backgroundColor: playBallColor(sc.colorOf(id) ?? 'blanca')),
              label: Text('＋ ${sc.ballLabel(id)}'),
              onPressed: () => act(() => _toggleHit(i, id, true)),
            ),
        ]),
      ],
      if (t.kind != 'montar') ...[
        _label('playEditor.dondeTermina'.trParams({'a': PlayScript.colorLabel(t.color)})),
        Row(children: [
          Expanded(
              child: Text(t.out ? 'playEditor.saleCancha4'.tr : 'playEditor.lineaLanzamiento'.trParams({'a': '${_m(t.toX - 2.5)}'}),
                  style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm))),
          FilterChip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Symbols.logout_rounded, size: 16),
            label: Text('playEditor.sale'.tr),
            selected: t.out,
            onSelected: (v) => act(() => _setThrowOut(i, v)),
          ),
          TextButton.icon(
            onPressed: () {
              close?.call();
              _place(_H(_Kind.target, i: i));
            },
            icon: const Icon(Symbols.place_rounded, size: 18),
            label: Text('playEditor.ubicar'.tr),
          ),
        ]),
      ],
      _label('playEditor.exitoSi'.tr),
      if (zones.isEmpty)
        Text('playEditor.agregaZonaObjetivoPara'.tr,
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary))
      else
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final z in zones)
            ChoiceChip(
              avatar: const Icon(Symbols.adjust_rounded, size: 16, color: BocciaCourt.zoneColor),
              label: Text('playEditor.queda2'.trParams({'a': PlayScript.colorLabel(t.color), 'b': '${sc.zoneLabel(z.id)}'})),
              selected: t.successZoneId == z.id,
              onSelected: (_) => act(() {
                _snapshot();
                t.successZoneId = z.id;
                _changed();
              }),
            ),
          ChoiceChip(
            label: Text('playEditor.sinCondicion'.tr),
            selected: t.successZoneId == null,
            onSelected: (_) => act(() {
              _snapshot();
              t.successZoneId = null;
              _changed();
            }),
          ),
        ]),
      if (sc.forbiddenZones.isNotEmpty) ...[
        _label('playEditor.noValeSi'.tr),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final z in sc.forbiddenZones)
            ChoiceChip(
              avatar: const Icon(Symbols.block_rounded, size: 16, color: BocciaCourt.forbiddenColor),
              label: Text('playEditor.queda2'.trParams({'a': PlayScript.colorLabel(t.color), 'b': '${sc.zoneLabel(z.id)}'})),
              selected: t.failZoneId == z.id,
              onSelected: (_) => act(() {
                _snapshot();
                t.failZoneId = z.id;
                _changed();
              }),
            ),
          ChoiceChip(
            label: Text('playEditor.sinCondicion'.tr),
            selected: t.failZoneId == null,
            onSelected: (_) => act(() {
              _snapshot();
              t.failZoneId = null;
              _changed();
            }),
          ),
        ]),
      ],
      if (close != null) ...[
        const SizedBox(height: AppSpace.s12),
        AppButton.primary(onPressed: close, child: Text('athleteAddDialogs.listo'.tr)),
      ],
    ]);
  }

  // ── UI ────────────────────────────────────────────────────────────

  String get _hint {
    if (_placing != null) return 'playEditor.tocaCanchaDondeTermina'.tr;
    return switch (_tool) {
      _Tool.select => _sel == null
          ? 'playEditor.tocaBolaElementoFinal'.tr
          : 'playEditor.arrastraParaMoverToca'.tr,
      _Tool.blanca || _Tool.roja || _Tool.azul => 'playEditor.bolaTocaCanchaPara'.trParams({'a': PlayScript.colorLabel(_tool.name)}),
      _Tool.cone => 'playEditor.conoTocaCanchaPara'.tr,
      _Tool.obstacle => 'playEditor.obstaculoArrastraPuntoOtro'.tr,
      _Tool.zone => 'playEditor.zonaObjetivoTocaPara'.tr,
      _Tool.forbidden => 'playEditor.zonaProhibidaNoVale'.tr,
      _Tool.arrow => 'playEditor.flechaArrastraPuntoOtro'.tr,
      _Tool.measure => 'playEditor.medidaArrastraPuntoOtro'.tr,
      _Tool.line => 'playEditor.lineaPisoTocaPara'.tr,
      _Tool.text => 'playEditor.textoTocaCanchaDonde'.tr,
      _Tool.throwBall => 'playEditor.lanzamientoTocaDondeQueda'.tr,
      _Tool.via => 'playEditor.puntoPasoTocaPor'.tr,
    };
  }

  static List<(_Tool, String)> get _tools => [
        (_Tool.blanca, _cap(PlayScript.colorLabel('blanca'))),
        (_Tool.roja, _cap(PlayScript.colorLabel('roja'))),
        (_Tool.azul, _cap(PlayScript.colorLabel('azul'))),
        (_Tool.cone, 'ps.el.cono'.tr),
        (_Tool.obstacle, 'ps.el.obstaculo'.tr),
        (_Tool.zone, 'ps.el.zona'.tr),
        (_Tool.forbidden, 'ps.el.prohibida'.tr),
        (_Tool.arrow, 'ps.el.flecha'.tr),
        (_Tool.measure, 'ps.el.medida'.tr),
        (_Tool.line, 'pe.linea'.tr),
        (_Tool.text, 'ps.el.texto'.tr),
        (_Tool.throwBall, 'pe.lanzamiento'.tr),
        (_Tool.via, 'pe.puntoPaso'.tr),
        (_Tool.select, 'pe.moverSel'.tr),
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
        _Tool.cone => const Icon(Symbols.change_history_rounded, size: 18, color: BocciaCourt.coneColor),
        _Tool.obstacle => const Icon(Symbols.horizontal_rule_rounded, size: 20, color: BocciaCourt.obstacleColor),
        _Tool.zone => const Icon(Symbols.adjust_rounded, size: 18, color: BocciaCourt.zoneColor),
        _Tool.forbidden => const Icon(Symbols.block_rounded, size: 18, color: BocciaCourt.forbiddenColor),
        _Tool.arrow => const Icon(Symbols.trending_flat_rounded, size: 20, color: BocciaCourt.arrowColor),
        _Tool.measure => const Icon(Symbols.straighten_rounded, size: 18, color: BocciaCourt.measureColor),
        _Tool.line => const Icon(Symbols.more_horiz_rounded, size: 20, color: BocciaCourt.tapeColor),
        _Tool.text => const Icon(Symbols.text_fields_rounded, size: 18, color: BocciaCourt.textColor),
        _Tool.throwBall => const Icon(Symbols.call_made_rounded, size: 18),
        _Tool.via => Icon(Symbols.radio_button_unchecked_rounded, size: 18, color: AppColors.primary),
        _Tool.select => const Icon(Symbols.pan_tool_alt_rounded, size: 18),
      };

  void _pickTool(_Tool t) => setState(() {
        _tool = t;
        _placing = null;
        _playing = false;
      });

  Widget _palette() {
    Widget section(String t) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.s12, bottom: AppSpace.s2),
          child: Text(t, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.6)),
        );
    Widget tile(_Tool t, String label) {
      final on = _tool == t;
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.s6),
        child: Material(
          color: on ? AppColors.primary.withValues(alpha: 0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => _pickTool(t),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: on ? AppColors.primary : AppColors.border, width: on ? 2 : 1),
              ),
              child: Row(children: [
                SizedBox(width: 22, child: Center(child: _toolIcon(t))),
                const SizedBox(width: AppSpace.s8),
                Expanded(child: Text(label, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
        ),
      );
    }

    return _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('playEditor.herramientas'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.body)),
      section('BOLAS'),
      for (final (t, l) in _tools.take(3)) tile(t, l),
      section('ELEMENTOS'),
      for (final (t, l) in _tools.skip(3).take(6)) tile(t, l),
      section('ACCIONES'),
      for (final (t, l) in _tools.skip(9)) tile(t, l),
      const SizedBox(height: AppSpace.s8),
      Text(_hint, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
    ]));
  }

  Widget _toolChips() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (t, l) in _tools)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s6),
              child: ChoiceChip(
                avatar: _toolIcon(t),
                label: Text(t == _Tool.select ? 'playEditor.mover'.tr : l),
                selected: _tool == t,
                onSelected: (_) => _pickTool(t),
              ),
            ),
        ]),
      );

  Widget _card(Widget child, {EdgeInsets padding = const EdgeInsets.all(AppSpace.s12)}) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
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

  Widget _toolbar() => Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
        ActionChip(
          avatar: Icon(_playing ? Symbols.edit_rounded : Symbols.play_arrow_rounded, size: 18),
          label: Text(_playing ? 'comp.editar'.tr : 'playEditor.reproducir'.tr),
          onPressed: sc.isEmpty ? null : () => setState(() => _playing = !_playing),
        ),
        ActionChip(
          avatar: const Icon(Symbols.undo_rounded, size: 18),
          label: Text('changePassword.deshacer'.tr),
          onPressed: _undo.isEmpty || _playing ? null : _restore,
        ),
        FilterChip(
          avatar: const Icon(Symbols.grid_4x4_rounded, size: 16),
          label: Text('playEditor.ajustarCuadricula'.tr),
          selected: _snap,
          onSelected: (v) => setState(() => _snap = v),
        ),
        if (_sel != null && !_playing)
          ActionChip(
            avatar: Icon(Symbols.delete_outline_rounded, size: 18, color: AppColors.error),
            label: Text('signatureEditor.borrar'.tr),
            onPressed: _deleteSelected,
          ),
      ]);

  Widget _steps() {
    final cones = sc.elements.where((e) => e.type == 'cono').length;
    final bars = sc.elements.where((e) => e.type == 'obstaculo').length;
    final zones = sc.zones.length;
    final banned = sc.forbiddenZones.length;
    final arrows = sc.elements.where((e) => e.type == 'flecha').length;
    final texts = sc.elements.where((e) => e.type == 'texto').length;
    final measures = sc.elements.where((e) => e.type == 'medida').length;
    final lines = sc.elements.where((e) => e.type == 'linea').length;
    final extras = [
      if (cones > 0) (cones == 1 ? 'pe.cono1' : 'pe.conosN').trParams({'a': '$cones'}),
      if (bars > 0) (bars == 1 ? 'pe.obst1' : 'pe.obstN').trParams({'a': '$bars'}),
      if (zones > 0) zones == 1 ? 'pe.zona1'.tr : 'pe.zonasN'.trParams({'a': '$zones'}),
      if (banned > 0) banned == 1 ? 'pe.proh1'.tr : 'pe.prohN'.trParams({'a': '$banned'}),
      if (arrows > 0) (arrows == 1 ? 'pe.flecha1' : 'pe.flechasN').trParams({'a': '$arrows'}),
      if (texts > 0) (texts == 1 ? 'pe.texto1' : 'pe.textosN').trParams({'a': '$texts'}),
      if (measures > 0) (measures == 1 ? 'pe.medida1' : 'pe.medidasN').trParams({'a': '$measures'}),
      if (lines > 0) (lines == 1 ? 'pe.linea1' : 'pe.lineasN').trParams({'a': '$lines'}),
    ];
    final selThrow = _selThrow;
    final offset = sc.balls.isEmpty && extras.isEmpty ? 1 : 2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('playEditor.pasosJugada'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.body)),
      if (sc.isEmpty)
        Padding(
          padding: EdgeInsets.only(top: AppSpace.s6),
          child: Text('playEditor.eligeHerramientaTocaCancha'.tr,
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary)),
        ),
      if (sc.balls.isNotEmpty || extras.isNotEmpty)
        _stepTile(
          '1',
          'tmx.inicio'.tr,
          [
            for (final b in sc.balls) 'pe.aDist'.trParams({'a': sc.ballLabel(b.id), 'b': _m(b.x - 2.5)}),
            ...extras,
          ].join(' · '),
        ),
      for (var i = 0; i < sc.throws.length; i++)
        _stepTile(
          '${i + offset}',
          'playEditor.cajon'.trParams({'a': _cap(PlayScript.colorLabel(sc.throws[i].color)), 'b': '${sc.throws[i].box}', 'c': '${PlayScript.kindLabels[sc.throws[i].kind]}'}),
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
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: AppSpace.s8),
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.6 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 11,
              backgroundColor: AppColors.primaryFill,
              child: Text(n, style: const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontSize: AppType.caption, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (dot != null) ...[CircleAvatar(radius: 6, backgroundColor: dot), const SizedBox(width: AppSpace.s4)],
                  Expanded(child: Text(title, style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.bodySm))),
                ]),
                const SizedBox(height: AppSpace.s2),
                Text(body, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label)),
              ]),
            ),
            if (onEdit != null) TextButton(onPressed: onEdit, child: Text('comp.editar'.tr)),
          ]),
        ),
      );

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('playEditor.salirSinGuardar'.tr),
        content: Text('playEditor.cambiosJugadaPierden'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('communityProfileEdit.seguirEditando'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('changePassword.salir'.tr)),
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
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          centerTitle: true,
          title: Text(widget.title, style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s12),
              child: AppButton.primary(onPressed: () {
                  _dirty = false;
                  Navigator.of(context).pop(sc);
                }, child: Text('athleteAddDialogs.listo'.tr)),
            ),
          ],
        ),
        body: wide
            ? Padding(
                padding: const EdgeInsets.all(AppSpace.s16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 200, child: SingleChildScrollView(child: _palette())),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _card(LayoutBuilder(
                          builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              Expanded(
                                child: Text('playEditor.cancha'.tr, style: TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800, fontSize: AppType.body)),
                              ),
                              _toolbar(),
                            ]),
                            const SizedBox(height: AppSpace.s8),
                            Center(child: _court(box.maxWidth)),
                            if (_placing != null) ...[
                              const SizedBox(height: AppSpace.s6),
                              Text(_hint, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.primary)),
                            ],
                          ]),
                        )),
                        if (selThrow != null && !_playing) ...[
                          const SizedBox(height: AppSpace.s12),
                          _card(_actionPanel(selThrow, update: (fn) => setState(fn))),
                        ],
                        if (_selElement != null && !_playing) ...[
                          const SizedBox(height: AppSpace.s12),
                          _card(_elementPanel(_selElement!)),
                        ],
                      ]),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  SizedBox(width: 330, child: SingleChildScrollView(child: _card(_steps()))),
                ]),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s24),
                children: [
                  _toolChips(),
                  const SizedBox(height: AppSpace.s8),
                  _card(LayoutBuilder(builder: (context, box) => Center(child: _court(box.maxWidth))),
                      padding: const EdgeInsets.all(AppSpace.s8)),
                  const SizedBox(height: AppSpace.s6),
                  Text(_hint,
                      style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: _placing != null ? AppColors.primary : AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s8),
                  _toolbar(),
                  if (selThrow != null && !_playing) ...[
                    const SizedBox(height: AppSpace.s8),
                    AppButton.secondary(onPressed: () => _openActionSheet(selThrow), icon: const Icon(Symbols.tune_rounded, size: 18), child: Text('playEditor.accionLanzamiento'.trParams({'a': '${selThrow + 1}'}))),
                  ],
                  if (_selElement != null && !_playing) ...[
                    const SizedBox(height: AppSpace.s8),
                    _card(_elementPanel(_selElement!), padding: const EdgeInsets.all(AppSpace.s12)),
                  ],
                  const SizedBox(height: AppSpace.s12),
                  _card(_steps(), padding: const EdgeInsets.all(AppSpace.s12)),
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
          end: e.end,
          radius: e.radius,
          label: sc.courtLabel(e),
          selected: sel?.kind == _Kind.element && sel?.id == e.id);
      if (sel?.id == e.id && e.hasEnd) {
        for (final q in [e.at, e.end]) {
          canvas.drawRect(Rect.fromCenter(center: p(q), width: 9, height: 9), Paint()..color = AppColors.primary);
        }
      }
      if (sel?.id == e.id && e.isArea) {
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
        text: TextSpan(text: text, style: const TextStyle(fontFamily: AppType.fontFamily, color: Colors.white, fontSize: AppType.caption, fontWeight: FontWeight.w800)),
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
      final land = t.land == null ? null : p(t.land!);
      switch (t.kind) {
        case 'aerea' when land != null:
          // Vuela hasta el pique (punteado) y rueda hasta el final (continuo).
          final mid = (from + land) / 2 - Offset(0, 1.1 * k);
          final air = Path()
            ..moveTo(from.dx, from.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, land.dx, land.dy);
          dashed(air, line);
          canvas.drawLine(land, end, line);
          BocciaCourt.paintLanding(canvas, k, t.land!);
          label = (from + land) / 2 - Offset(0, 0.65 * k);
          last = land;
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
        // Donde estaba (fantasma) y donde termina (o por dónde sale, tenue).
        canvas.drawCircle(p(at), r, Paint()..color = c.withValues(alpha: 0.28));
        if (h.out) {
          canvas.drawCircle(p(h.to), r, Paint()..color = c.withValues(alpha: 0.35));
          final tp = TextPainter(
            text: const TextSpan(
                text: 'SALE', style: TextStyle(fontFamily: AppType.fontFamily, color: BocciaCourt.forbiddenColor, fontSize: AppType.caption, fontWeight: FontWeight.w800)),
            textDirection: TextDirection.ltr,
          )..layout();
          final q = p(h.to);
          final dy = h.toY <= 0.01 ? r + 2 : -(r + tp.height + 2);
          tp.paint(canvas, Offset((q.dx - tp.width / 2).clamp(0.0, size.width - tp.width).toDouble(), q.dy + dy));
        } else {
          BocciaCourt.paintBall(canvas, p(h.to), r, c);
        }
        if (h.by != null) {
          // Carambola: marca de choque entre la bola que golpea y la golpeada.
          canvas.drawCircle(p(at), r + 3, Paint()
            ..color = const Color(0xFF6D7580)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4);
        }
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
      if (t.out) {
        // Sale de la cancha: se ve tenue en el borde.
        canvas.drawCircle(p(t.to), r, Paint()..color = playBallColor(t.color).withValues(alpha: 0.35));
      } else if (on != null) {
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
        case _Kind.land:
          if (s.i < sc.throws.length) at = sc.throws[s.i].land;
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
