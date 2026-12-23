import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/play_adapt.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../shared/widgets/court_drawing.dart';
import '../../../core/theme/app_dimens.dart';

/// Cancha de boccia animada que muestra cómo se hace el ejercicio de la tanda:
/// en la salida se lanza la bola blanca y luego la de color; en la aproximación
/// la bola de color se arrima a la blanca; en el golpe saca la bola rival, etc.
///
/// Usa el montaje de la tanda: cajón de lanzamiento, color de la bola, distancia
/// (metros o corta / media / larga) y si es con oponente o en diagonal propia.
///
/// La cancha se dibuja en horizontal: a la izquierda la zona de lanzamiento
/// (6 cajones de 1 m × 2,5 m) y a la derecha el campo de juego (10 m).
class BocciaShotAnimation extends StatefulWidget {
  /// Código del ejercicio ("S", "Ap", "Rb"…) y su nombre.
  final String? code;
  final String name;

  /// Bloque (Propulsión, SAREMAS+, 2x1…): ayuda a elegir la animación.
  final String partName;
  final SectionSetup setup;
  final bool ownDiagonal;

  /// false = cuadro fijo (p. ej. la tarjeta de atrás).
  final bool animate;

  /// Texto que explica la jugada debajo de la cancha.
  final bool caption;

  const BocciaShotAnimation({
    super.key,
    required this.code,
    required this.name,
    required this.partName,
    required this.setup,
    required this.ownDiagonal,
    this.animate = true,
    this.caption = true,
    this.script,
  });

  /// Jugada definida por el entrenador: si está, se anima esa y no la genérica.
  final PlayScript? script;

  @override
  State<BocciaShotAnimation> createState() => _BocciaShotAnimationState();
}

class _BocciaShotAnimationState extends State<BocciaShotAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late _Play _play;

  @override
  void initState() {
    super.initState();
    _play = _Play.build(widget);
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
    if (widget.animate) {
      _c.repeat();
    } else {
      _c.value = 0.95;
    }
  }

  @override
  void didUpdateWidget(covariant BocciaShotAnimation old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code ||
        old.name != widget.name ||
        old.setup != widget.setup ||
        old.ownDiagonal != widget.ownDiagonal ||
        !identical(old.script, widget.script)) {
      _play = _Play.build(widget);
      if (widget.animate) {
        // Nueva tanda: la jugada arranca de cero y se sigue repitiendo.
        _c
          ..reset()
          ..repeat();
      }
    }
    if (old.animate != widget.animate) {
      if (widget.animate) {
        _c.repeat();
      } else {
        _c
          ..stop()
          ..value = 0.95;
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // En pantallas bajas se encoge la cancha; si no cabe, se omite el texto.
      if (c.maxHeight.isFinite && c.maxHeight < 36) return const SizedBox.shrink();
      final showCaption = widget.caption && (!c.maxHeight.isFinite || c.maxHeight >= 90);
      return Semantics(
        label: _play.caption,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: AspectRatio(
              aspectRatio: _Court.length / _Court.width,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => CustomPaint(painter: _CourtPainter(_play, _c.value)),
                ),
              ),
            ),
          ),
          if (showCaption) ...[
            const SizedBox(height: AppSpace.s6),
            Text(
              _play.caption,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
            if (_play.success != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s4),
                child: Text(
                  _play.success!,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, color: Color(0xFF2E7D32), fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ]),
      );
    });
  }
}

// ════════════════════════════════════════════════════════════════════
// GUION DE LA JUGADA
// ════════════════════════════════════════════════════════════════════

abstract final class _Court {
  static const length = 12.5; // m (2,5 zona de lanzamiento + 10 campo)
  static const width = 6.0; // m
  static const line = 2.5; // línea de lanzamiento
  static const ballR = 0.2; // radio visual de la bola (m)
}

const _jackColor = Color(0xFFFDFDFD);
const _red = Color(0xFFD32F2F);
const _blue = Color(0xFF1565C0);

/// Un movimiento de una bola entre dos instantes (0..1 del ciclo).
class _Move {
  final double t0;
  final double t1;
  final Offset to;
  final bool aerial;
  final Curve curve;

  /// Altura del arco en las aéreas (1 = vuelo completo; menos = un rebote).
  final double lift;
  const _Move(this.t0, this.t1, this.to, {this.aerial = false, this.curve = Curves.easeOutCubic, this.lift = 1});
}

class _Ball {
  final Color color;
  final Offset start;

  /// Desde cuándo se ve (antes de lanzarla no está en la cancha).
  final double appearAt;
  final List<_Move> moves;

  /// Bola montada sobre otra: se dibuja encima con sombra.
  final bool mountedAtEnd;

  /// Desde cuándo ya no se ve (salió de la cancha).
  final double? goneAt;
  const _Ball(this.color, this.start,
      {this.appearAt = 0, this.moves = const [], this.mountedAtEnd = false, this.goneAt});

  /// Posición y altura (0..1, para las bolas aéreas) en el instante [t].
  (Offset, double)? at(double t) {
    if (t < appearAt) return null;
    if (goneAt != null && t >= goneAt!) return null;
    var pos = start;
    for (final m in moves) {
      if (t >= m.t1) {
        pos = m.to;
        continue;
      }
      if (t <= m.t0) break;
      final u = ((t - m.t0) / (m.t1 - m.t0)).clamp(0.0, 1.0);
      final k = m.curve.transform(u);
      final p = Offset.lerp(pos, m.to, k)!;
      return (p, m.aerial ? math.sin(math.pi * u) * m.lift : 0);
    }
    return (pos, 0);
  }
}

class _Play {
  final List<_Ball> balls;
  final String caption;
  final int box;

  /// Punto objetivo (para marcar la distancia).
  final Offset target;
  final double meters;
  const _Play(this.balls, this.caption, this.box, this.target, this.meters, this.ownColor,
      {this.penaltyBox = false,
      this.ballScale = 1,
      this.showMark = true,
      this.elements = const [],
      this.elementLabels = const [],
      this.landings = const [],
      this.success});

  /// Puntos de pique de las bolas aéreas (se marcan en la cancha).
  final List<Offset> landings;

  /// Conos, obstáculos, zonas, flechas y textos de la jugada del entrenador.
  final List<PlayElement> elements;

  /// Rótulo de cada elemento (mismo orden que [elements]).
  final List<String?> elementLabels;

  /// Condición de éxito de la jugada (se muestra bajo la explicación).
  final String? success;

  /// Línea punteada de la distancia pedida (no en las jugadas del entrenador).
  final bool showMark;

  /// Penal: cuadro de 35 × 35 cm en el centro de la cancha (cruz).
  final bool penaltyBox;

  /// Escala de las bolas dibujadas (en el penal más pequeñas para que quepan en el cuadro).
  final double ballScale;

  /// Centro de la cancha, donde va el cuadro de penal.
  static const penaltyCenter = Offset(_Court.line + 5, 3);
  static const penaltySide = 0.35;

  /// Color de la camiseta del atleta (el de sus bolas).
  final Color ownColor;

  /// Lanzamientos del atleta: instante en que suelta la bola y su color.
  List<(double, Color)> get throws => [
        for (final b in balls)
          if (b.moves.isNotEmpty && (b.start - Offset(_Court.line, box - 0.5)).distance < 0.01)
            (b.moves.first.t0, b.color),
      ];

  static double _distance(SectionSetup s) {
    if (s.meters != null) return s.meters!.clamp(1.0, 9.6);
    return switch (s.distance) {
      'corta' => 3.5,
      'larga' => 8.5,
      _ => 6.0,
    };
  }

  static Color _colorOf(String c) => switch (c) {
        'blanca' => _jackColor,
        'azul' => _blue,
        _ => _red,
      };

  /// Anima la jugada del entrenador: bolas iniciales y lanzamientos en orden, con
  /// las bolas que golpea cada uno.
  static _Play fromScript(PlayScript sc) {
    final starts = <String, (Color, Offset, double)>{};
    final moves = <String, List<_Move>>{};
    for (final b in sc.balls) {
      starts[b.id] = (_colorOf(b.color), b.at, 0);
      moves[b.id] = [];
    }
    final n = sc.throws.length;
    final slot = n == 0 ? 0.0 : 0.86 / n;
    final mounted = <String>{};
    final gone = <String, double>{};
    final pos = <String, Offset>{for (final b in sc.balls) b.id: b.at};
    final landings = <Offset>[];
    for (var i = 0; i < n; i++) {
      final t = sc.throws[i];
      final t0 = 0.06 + i * slot;
      // La fuerza cambia la velocidad: suave tarda más; fuerte, menos.
      final speed = switch (t.force) { 'suave' => 1.25, 'fuerte' => 0.7, _ => 1.0 };
      final t1 = t0 + slot * 0.62 * speed;
      final from = t.from;
      final ms = <_Move>[];
      var contact = t1;
      final via = t.via;
      // Recorrido hasta [end]: recto o pasando por el punto de paso.
      void travel(double a, double b, Offset end, Curve curve) {
        if (via == null) {
          ms.add(_Move(a, b, end, curve: curve));
          return;
        }
        final m = a + (b - a) * 0.5;
        ms
          ..add(_Move(a, m, via, curve: Curves.easeInSine))
          ..add(_Move(m, b, end, curve: curve));
      }

      final firstHit = t.hits.isEmpty ? null : pos[t.hits.first.ballId];
      switch (t.kind) {
        case 'aerea' when t.land != null:
          // Pique: vuela hasta el punto de pique, rebota un poco y sigue rodando hasta el
          // final o hasta la primera bola que golpea.
          final land = t.land!;
          landings.add(land);
          final ta = t0 + (t1 - t0) * 0.45;
          ms.add(_Move(t0, ta, land, aerial: true, curve: Curves.easeInOutSine));
          final rollTo = firstHit ?? t.to;
          final d = rollTo - land;
          final dir = d.distance == 0 ? const Offset(1, 0) : d / d.distance;
          final hop = land + dir * math.min(0.35, d.distance * 0.3);
          final tb = ta + (t1 - ta) * 0.18;
          ms.add(_Move(ta, tb, hop, aerial: true, lift: 0.22, curve: Curves.linear));
          if (firstHit != null) {
            contact = tb + (t1 - tb) * 0.6;
            ms
              ..add(_Move(tb, contact, firstHit - dir * 0.4, curve: Curves.linear))
              ..add(_Move(contact, t1, t.to, curve: Curves.easeOut));
          } else {
            ms.add(_Move(tb, t1, t.to, curve: Curves.easeOutCubic));
          }
        case 'aerea':
          ms.add(_Move(t0, t1, t.to, aerial: true, curve: Curves.easeInOutSine));
        case 'montar':
          // Sube por el aire y queda encima de la otra bola.
          final on = pos[t.onBallId] ?? t.to;
          ms.add(_Move(t0, t1, on + const Offset(-0.02, -0.12), aerial: true, curve: Curves.easeInOutSine));
          mounted.add(t.id);
        case 'banda':
          final mid = t0 + (t1 - t0) * 0.5;
          final wall = Offset((from.dx + t.toX) / 2 + 0.4, t.toY < 3 ? 0.2 : 5.8);
          ms
            ..add(_Move(t0, mid, wall, curve: Curves.easeInSine))
            ..add(_Move(mid, t1, t.to, curve: Curves.easeOutCubic));
        case 'desplaza' || 'empuja' when firstHit != null:
          final last = via ?? from;
          final d = firstHit - last;
          final dir = d.distance == 0 ? const Offset(1, 0) : d / d.distance;
          final hitAt = firstHit - dir * 0.4;
          contact = t0 + (t1 - t0) * 0.7;
          travel(t0, contact, hitAt, Curves.easeInQuad);
          ms.add(_Move(contact, t1, t.to, curve: Curves.easeOut));
        default:
          travel(t0, t1, t.to, Curves.easeOutQuart);
      }
      starts[t.id] = (_colorOf(t.color), from, t0 - 0.02);
      moves[t.id] = ms;
      // Bolas desplazadas: las golpea la lanzada al contacto; en una carambola, la que
      // golpea otra bola desplazada sale cuando esa va a mitad de camino.
      final dur = slot * 0.3 * speed;
      final startOf = <String, double>{};
      for (final h in t.hits) {
        final list = moves[h.ballId];
        if (list == null) continue;
        final by = h.by == null ? null : startOf[h.by];
        final a = math.min(by == null ? contact : by + dur * 0.45, 0.95);
        final b = math.min(a + dur, 0.97);
        startOf[h.ballId] = a;
        list.add(_Move(a, b, h.to, curve: Curves.easeOutCubic));
        pos[h.ballId] = h.to;
        if (h.out) gone[h.ballId] = math.min(b + 0.02, 0.99);
      }
      if (t.out) {
        // La bola lanzada sale de la cancha: se ve llegar al borde y se retira.
        gone[t.id] = math.min(t1 + 0.02, 0.99);
      } else {
        pos[t.id] = t.to;
      }
    }
    final balls = [
      for (final e in starts.entries)
        _Ball(e.value.$1, e.value.$2,
            appearAt: e.value.$3,
            moves: moves[e.key] ?? const [],
            mountedAtEnd: mounted.contains(e.key),
            goneAt: gone[e.key]),
    ];
    final first = sc.throws.isEmpty ? null : sc.throws.first;
    final box = first?.box ?? 3;
    final own = first == null || first.color == 'blanca' ? _red : _colorOf(first.color);
    final target = sc.throws.isEmpty ? (sc.balls.isEmpty ? const Offset(8, 3) : sc.balls.first.at) : sc.throws.last.to;
    var caption = (sc.caption ?? '').trim();
    if (caption.isEmpty) {
      final d = (sc.description ?? '').trim();
      final dot = d.indexOf('.');
      caption = d.isEmpty ? 'bocciaShotAnimation.jugadaEntrenador'.tr : (dot > 0 ? d.substring(0, dot) : d);
    }
    // Condición: "Vale si tu roja queda en la zona · no vale si queda en la zona prohibida".
    return _Play(balls, caption, box, target, target.dx - _Court.line, own,
        showMark: false,
        elements: sc.elements,
        elementLabels: [for (final e in sc.elements) sc.courtLabel(e)],
        landings: landings,
        success: sc.successText);
  }

  static _Play build(BocciaShotAnimation w) {
    // La jugada del banco se acomoda al montaje de la tanda (color, cajón, blanca o
    // distancia y diagonal propia o contraria).
    if (w.script != null && !w.script!.isEmpty) return fromScript(w.script!.adaptTo(w.setup));
    final s = w.setup;
    final box = (s.box ?? 3).clamp(1, 6);
    final own = s.ballColor == 'azul' ? _blue : _red;
    final rival = s.ballColor == 'azul' ? _red : _blue;
    final ownName = (s.ballColor == 'azul' ? 'bsa.azul' : 'bsa.roja').tr;
    // Con la blanca ubicada en la cancha, se usa esa distancia (diagonal desde el cajón).
    final meters = s.hasJack ? (s.diagonalMeters ?? _distance(s)) : _distance(s);

    // Punto de salida: el frente del cajón.
    final launch = Offset(_Court.line, box - 0.5);
    // Objetivo: en diagonal propia va hacia el lado de la cancha de mi cajón;
    // con oponente (diagonal contraria) va hacia el lado del cajón del rival.
    final mySideUp = box <= 3; // cajones 1-3 arriba, 4-6 abajo
    final ty = w.ownDiagonal == mySideUp ? 1.8 : 4.2;
    // La blanca va donde el entrenador la ubicó; si no, se calcula según la diagonal.
    final jack = s.hasJack
        ? Offset(_Court.line + s.jackY! / 100, s.jackX! / 100)
        : Offset((_Court.line + meters).clamp(4.8, 12.0), ty);
    // La bola del oponente se queda delante del objetivo; la nuestra se arrima.
    final rivalPos = jack + const Offset(-0.45, 0.18);
    final near = jack + const Offset(-0.32, -0.2);
    final dir = (jack - launch) / (jack - launch).distance;

    final balls = <_Ball>[];
    String caption;

    void jackStatic() => balls.add(_Ball(_jackColor, jack));
    void rivalStatic([Offset? at]) => balls.add(_Ball(rival, at ?? rivalPos));

    final code = (w.code ?? '').trim();
    final name = w.name.toLowerCase();
    final part = w.partName.toLowerCase();

    // Penal: bola de color al cuadro de 35 × 35 cm del centro; válida si queda
    // dentro sin tocar las líneas. No hay blanca.
    if (code == '+' || name.contains('penal') || part.contains('penal')) {
      balls.add(_Ball(own, launch,
          appearAt: 0.04, moves: [_Move(0.06, 0.50, _Play.penaltyCenter, curve: Curves.easeOutQuart)]));
      return _Play(
        balls,
        'bocciaShotAnimation.penalLanzaBolaCuadro'.trParams({'a': '$ownName'}),
        box,
        _Play.penaltyCenter,
        5,
        own,
        penaltyBox: true,
        ballScale: 0.42,
      );
    }

    switch (code) {
      case 'S': // Salida / apertura: primero la blanca y luego la de color.
        balls
          ..add(_Ball(_jackColor, launch, moves: [_Move(0.05, 0.33, jack, curve: Curves.easeOutQuart)]))
          ..add(_Ball(own, launch, appearAt: 0.40, moves: [_Move(0.42, 0.70, near, curve: Curves.easeOutQuart)]));
        caption = 'bocciaShotAnimation.salidaLanzaBolaBlanca'.trParams({'a': '$ownName'});
      case 'Rb': // Golpe / abrir por abajo: saca la bola rival.
        jackStatic();
        rivalStatic();
        final out = rivalPos + Offset(1.1, jack.dy >= 3 ? 1.3 : -1.3);
        balls
          ..removeLast()
          ..add(_Ball(rival, rivalPos, moves: [_Move(0.40, 0.62, out, curve: Curves.easeOutCubic)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [
            _Move(0.08, 0.40, rivalPos - dir * 0.4, curve: Curves.easeInQuad),
            _Move(0.40, 0.50, rivalPos, curve: Curves.easeOut),
          ]));
        caption = 'bocciaShotAnimation.golpeAbrePorAbajo'.tr;
      case 'Ra': // Bola aérea por encima de la que tapa.
        jackStatic();
        rivalStatic(jack - dir * 1.0);
        balls.add(_Ball(own, launch,
            appearAt: 0.06, moves: [_Move(0.08, 0.50, near, aerial: true, curve: Curves.easeInOutSine)]));
        caption = 'bocciaShotAnimation.bolaAereaPasaPor'.tr;
      case 'Rr': // Rastrera: rodando pegada al piso.
        jackStatic();
        if (!w.ownDiagonal) rivalStatic();
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.62, near, curve: Curves.linear)]));
        caption = 'bocciaShotAnimation.rastreraBolaRuedaDespacio'.tr;
      case 'Ez': // Empujar la blanca hacia adentro.
        balls
          ..add(_Ball(_jackColor, jack, moves: [_Move(0.40, 0.62, jack + dir * 0.9)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.40, jack - dir * 0.4, curve: Curves.easeInQuad)]));
        caption = 'bocciaShotAnimation.empujarHaciaAdentroLleva'.trParams({'a': '$ownName'});
      case 'Ef': // Empujar hacia afuera.
        final side = Offset(0.7, jack.dy >= 3 ? 1.2 : -1.2);
        balls
          ..add(_Ball(_jackColor, jack, moves: [_Move(0.40, 0.62, jack + side)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.40, jack - dir * 0.4, curve: Curves.easeInQuad)]));
        caption = 'bocciaShotAnimation.empujarHaciaAfueraDesplaza'.tr;
      case 'El': // Empujar en la zona blanca.
        rivalStatic(jack + const Offset(1.0, 0.15));
        balls
          ..add(_Ball(_jackColor, jack, moves: [_Move(0.40, 0.62, jack + dir * 0.75)]))
          ..add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.40, jack - dir * 0.4, curve: Curves.easeInQuad)]));
        caption = 'bocciaShotAnimation.empujarZonaBlancaAcerca'.tr;
      case 'M': // Bola montada encima de otra.
        jackStatic();
        rivalStatic(jack - const Offset(0.4, 0));
        balls.add(_Ball(own, launch,
            appearAt: 0.06,
            mountedAtEnd: true,
            moves: [_Move(0.08, 0.52, jack - const Offset(0.4, 0.14), aerial: true, curve: Curves.easeInOutSine)]));
        caption = 'bocciaShotAnimation.bolaMontadaQuedaEncima'.trParams({'a': '$ownName'});
      case 'At': // Tabla: rebota en la banda.
        jackStatic();
        rivalStatic(jack - dir * 0.9);
        final wall = Offset((launch.dx + jack.dx) / 2 + 0.6, jack.dy >= 3 ? 5.8 : 0.2);
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [
          _Move(0.08, 0.32, wall, curve: Curves.easeInSine),
          _Move(0.32, 0.58, near, curve: Curves.easeOutCubic),
        ]));
        caption = 'bocciaShotAnimation.tablaBolaRebotaBanda'.tr;
      case 'Sa': // Pique aéreo.
        jackStatic();
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [
          _Move(0.08, 0.34, jack - dir * 1.3, aerial: true, curve: Curves.easeInOutSine),
          _Move(0.34, 0.55, near),
        ]));
        caption = 'bocciaShotAnimation.piqueAereoBolaCae'.tr;
      case 'Sb': // Pique por abajo.
        jackStatic();
        rivalStatic(jack - dir * 0.8);
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [
          _Move(0.08, 0.36, jack - dir * 1.1, curve: Curves.easeInQuad),
          _Move(0.36, 0.52, near, aerial: true, curve: Curves.easeOutSine),
        ]));
        caption = 'bocciaShotAnimation.piquePorAbajoSalta'.tr;
      case 'C4': // Defender / cerrar el juego: tapar delante.
        jackStatic();
        balls.add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.50, jack - dir * 1.1)]));
        caption = 'bocciaShotAnimation.cerrarJuegoDejaBola'.tr;
      default:
        if (part.contains('propul') || name.contains('fuerza') || name.contains('direcci')) {
          // Propulsión: lanzar a la distancia pedida.
          balls.add(_Ball(own, launch, appearAt: 0.04, moves: [_Move(0.06, 0.46, jack, curve: Curves.easeOutQuart)]));
          caption = 'bocciaShotAnimation.lanzaBola'.trParams({'a': '$ownName', 'b': '${_distLabel(s, meters)}'});
        } else {
          // Aproximación y demás: arrimarse a la blanca.
          jackStatic();
          if (!w.ownDiagonal) rivalStatic();
          balls.add(_Ball(own, launch, appearAt: 0.06, moves: [_Move(0.08, 0.48, near, curve: Curves.easeOutQuart)]));
          caption = code == 'Ap' || name.contains('aproxim')
              ? 'bocciaShotAnimation.aproximacionArrimaBolaBlanca'.trParams({'a': '$ownName'})
              : 'bocciaShotAnimation.lanzaBolaLoMas'.trParams({'a': '$ownName'});
        }
    }
    return _Play(balls, caption, box, jack, meters, own);
  }

  static String _distLabel(SectionSetup s, double m) =>
      s.meters != null
          ? SectionSetup.metersLabel(s.meters!)
          : 'bsa.distancia'.trParams({'a': SectionSetup.distanceLabel(s.distance).toLowerCase()});
}

// ════════════════════════════════════════════════════════════════════
// DIBUJO
// ════════════════════════════════════════════════════════════════════

class _CourtPainter extends CustomPainter {
  final _Play play;
  final double t;
  _CourtPainter(this.play, this.t);

  static const _line = BocciaCourt.lines;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / _Court.length;
    Offset p(Offset m) => Offset(m.dx * k, m.dy * k);

    BocciaCourt.clip(canvas, size);
    BocciaCourt.paintBase(canvas, size, box: play.box);

    // Marca de la distancia pedida.
    if (play.showMark) {
      final mx = p(Offset(_Court.line + play.meters, 0)).dx;
      final dash = Paint()
        ..color = AppColors.primary.withValues(alpha: 0.35)
        ..strokeWidth = 1;
      for (var y = 0.0; y < size.height; y += 6) {
        canvas.drawLine(Offset(mx, y), Offset(mx, math.min(y + 3, size.height)), dash);
      }
    }

    // Cuadro de penal en el centro (35 × 35 cm): el borde se pone verde
    // cuando la bola queda dentro sin tocar las líneas.
    if (play.penaltyBox) {
      final c = p(_Play.penaltyCenter);
      final side = _Play.penaltySide * k;
      final sq = Rect.fromCenter(center: c, width: side, height: side);
      canvas.drawRect(sq, Paint()..color = Colors.white.withValues(alpha: 0.8));
      final done = t >= 0.52;
      canvas.drawRect(
        sq,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = done ? 2.2 : 1.4
          ..color = done ? const Color(0xFF2E7D32) : _line,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: 'bocciaShotAnimation.n3535Cm'.tr,
          style: TextStyle(fontFamily: AppType.fontFamily, color: _line, fontSize: (k * 0.26).clamp(7.0, 11.0), fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx - tp.width / 2, sq.bottom + 3));
    }

    for (var i = 0; i < play.elements.length; i++) {
      final e = play.elements[i];
      BocciaCourt.paintElement(canvas, k, e.type, e.at,
          end: e.end, radius: e.radius, label: i < play.elementLabels.length ? play.elementLabels[i] : e.label);
    }
    for (final l in play.landings) {
      BocciaCourt.paintLanding(canvas, k, l, opacity: 0.8);
    }

    _paintAthlete(canvas, k);

    // Bolas: primero las del piso, luego las aéreas o montadas (encima).
    final drawn = <(Offset, double, Color, bool)>[];
    for (final b in play.balls) {
      final s = b.at(t);
      if (s == null) continue;
      final mounted = b.mountedAtEnd && t >= b.moves.last.t1;
      drawn.add((s.$1, s.$2, b.color, mounted));
    }
    drawn.sort((a, b) => (a.$2 + (a.$4 ? 1 : 0)).compareTo(b.$2 + (b.$4 ? 1 : 0)));
    for (final (pos, h, color, mounted) in drawn) {
      final c = p(pos);
      final r = _Court.ballR * play.ballScale * k * (1 + 0.55 * h + (mounted ? 0.12 : 0));
      // Sombra (se separa cuando la bola va por el aire).
      canvas.drawCircle(
        c + Offset(r * 0.25 + h * r * 1.2, r * 0.35 + h * r * 1.6),
        _Court.ballR * play.ballScale * k,
        Paint()..color = Colors.black.withValues(alpha: 0.18 - h * 0.08),
      );
      canvas.drawCircle(c, r, Paint()..color = color);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color == _jackColor ? const Color(0xFF9E9E9E) : Colors.black.withValues(alpha: 0.25),
      );
      // Brillo.
      canvas.drawCircle(c - Offset(r * 0.35, r * 0.35), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.55));
    }
    BocciaCourt.paintBorder(canvas, size);
  }

  /// Atleta en silla de ruedas visto desde arriba, en su cajón, mirando a la cancha.
  /// Antes de cada lanzamiento lleva el brazo atrás y lo suelta hacia adelante.
  void _paintAthlete(Canvas canvas, double k) {
    // Brazo de lanzamiento (derecho: hacia abajo en la vista) según el instante.
    const rest = 0.75; // rad: brazo apoyado hacia adelante
    var angle = rest;
    Color? inHand;
    for (final (t0, color) in play.throws) {
      const wind = 0.14; // duración del gesto antes de soltar
      // El ciclo se repite: el gesto del primer lanzamiento empieza al final del ciclo anterior.
      final t = (t0 - 0.3 < 0 && this.t > 1 + t0 - 0.3) ? this.t - 1 : this.t;
      if (t >= t0 - wind && t < t0) {
        final u = (t - (t0 - wind)) / wind;
        // Atrás (≈170°) y luego adelante hacia la cancha (≈ -5°).
        angle = u < 0.45
            ? _lerp(rest, 2.95, Curves.easeOut.transform(u / 0.45))
            : _lerp(2.95, -0.1, Curves.easeIn.transform((u - 0.45) / 0.55));
        inHand = color;
        break;
      }
      if (t >= t0 && t < t0 + 0.06) {
        // Termina el gesto con el brazo estirado y vuelve a reposo.
        angle = _lerp(-0.1, rest, (t - t0) / 0.06);
        break;
      }
      if (t < t0 - 0.14 && t >= t0 - 0.3) {
        inHand = color; // ya tiene la bola en la mano esperando
      }
    }

    BocciaCourt.paintAthlete(canvas, k, box: play.box, shirt: play.ownColor, armAngle: angle, inHand: inHand);
  }

  static double _lerp(double a, double b, double u) => a + (b - a) * u.clamp(0.0, 1.0);

  @override
  bool shouldRepaint(covariant _CourtPainter old) => old.t != t || old.play != play;
}
