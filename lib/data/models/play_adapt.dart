import 'dart:ui' show Offset;

import 'play_script.dart';
import 'section_setup.dart';

/// Acomoda una jugada del banco al montaje de la tanda que definió el entrenador
/// en el planificador: color de las bolas, cajón, posición de la blanca o distancia,
/// y lado de la cancha (diagonal propia o contraria).
///
/// La jugada se arma alrededor de la blanca: se traslada para que la blanca quede
/// donde la ubicó el entrenador (o a la distancia pedida) y, si la blanca queda del
/// otro lado de la cancha respecto al cajón (contraria en vez de propia, o al revés),
/// se refleja a lo ancho para que las bolas mantengan la misma relación con el
/// cajón. Los lanzamientos del atleta salen del cajón del montaje y los del rival
/// conservan su posición relativa.
extension PlayAdapt on PlayScript {
  /// Distancia (m desde la línea de lanzamiento) de corta / media / larga.
  static double? distanceMeters(SectionSetup s) {
    if (s.meters != null) return s.meters!.clamp(1.0, 9.6).toDouble();
    return switch (s.distance) {
      'corta' => 3.5,
      'media' => 6.0,
      'larga' => 8.5,
      _ => null,
    };
  }

  /// Mitad de la cancha: true = arriba (cajones 1-3, y < 3).
  static bool _top(double y) => y < 3;

  /// Color del atleta en la jugada (el de su primer lanzamiento que no sea la blanca).
  String get ownColor {
    for (final t in throws) {
      if (t.color != 'blanca') return t.color;
    }
    return 'roja';
  }

  /// Cajón del atleta en la jugada.
  int get ownBox {
    final own = ownColor;
    for (final t in throws) {
      if (t.color == own) return t.box;
    }
    return throws.isEmpty ? 3 : throws.first.box;
  }

  /// Dónde está la blanca al empezar (o donde la lanzan primero). Null si no hay.
  Offset? get jackAt {
    for (final b in balls) {
      if (b.color == 'blanca') return b.at;
    }
    for (final t in throws) {
      if (t.color == 'blanca') return t.to;
    }
    return null;
  }

  /// Punto de referencia de la jugada: la blanca; sin blanca (p. ej. Propulsión), donde
  /// cae el primer lanzamiento del atleta, o la primera zona objetivo, o la primera bola.
  Offset? get anchorAt {
    final jack = jackAt;
    if (jack != null) return jack;
    final own = ownColor;
    for (final t in throws) {
      if (t.color == own) return t.to;
    }
    if (throws.isNotEmpty) return throws.first.to;
    if (zones.isNotEmpty) return zones.first.at;
    return balls.isEmpty ? null : balls.first.at;
  }

  /// La jugada acomodada a [setup]. Sin montaje devuelve la misma jugada.
  PlayScript adaptTo(SectionSetup setup) {
    final hasDistance = distanceMeters(setup) != null;
    if (setup.ballColor == null && setup.box == null && !setup.hasJack && !hasDistance) return this;
    final out = copy();

    // 1. Color: si el atleta juega con el otro color, se cambian rojas y azules.
    final fromColor = ownColor;
    final toColor = setup.ballColor ?? fromColor;
    final swap = toColor != fromColor && toColor != 'blanca' && fromColor != 'blanca';
    String col(String c) => !swap ? c : (c == 'roja' ? 'azul' : c == 'azul' ? 'roja' : c);

    // 2. Cajón del atleta.
    final fromBox = ownBox;
    var toBox = setup.box ?? fromBox;
    if (setup.box == null && swap) {
      // Individual: roja en el 3, azul en el 4.
      if (toColor == 'azul' && toBox == 3) toBox = 4;
      if (toColor == 'roja' && toBox == 4) toBox = 3;
    }

    // 3. Blanca (o punto de referencia): dónde estaba y dónde debe quedar. En
    // Propulsión la blanca del montaje marca dónde debe caer la bola del atleta.
    final jack = anchorAt;
    final propia = jack == null ? true : _top(jack.dy) == _top(fromBox - 0.5);
    Offset? target;
    if (jack != null) {
      if (setup.hasJack) {
        target = Offset(2.5 + setup.jackY! / 100, setup.jackX! / 100);
      } else {
        // Misma relación con el cajón (se mueve con él; si el cajón pasa a la otra
        // mitad, la jugada se ve en espejo) y a la distancia pedida.
        var y = _top(fromBox - 0.5) == _top(toBox - 0.5)
            ? jack.dy + (toBox - fromBox)
            : (6 - jack.dy) + (toBox - (7 - fromBox));
        if (_top(y) != (_top(toBox - 0.5) == propia)) y = 6 - y;
        final m = distanceMeters(setup);
        target = Offset(m == null ? jack.dx : 2.5 + m, y.clamp(0.3, 5.7).toDouble());
      }
    }

    // Se refleja a lo ancho si el cajón pasa a la otra mitad de la cancha o si la
    // diagonal cambia (propia ↔ contraria), pero no si pasan las dos cosas.
    final crossed = _top(fromBox - 0.5) != _top(toBox - 0.5);
    final turned = target != null && (_top(target.dy) == _top(toBox - 0.5)) != propia;
    final mirror = target != null && crossed != turned;
    Offset map(Offset p) {
      if (jack == null || target == null) {
        return Offset(p.dx, PlayScript.clampY(p.dy + (toBox - fromBox)));
      }
      final y = mirror ? 2 * jack.dy - p.dy : p.dy;
      return Offset(PlayScript.clampX(p.dx + target.dx - jack.dx), PlayScript.clampY(y + target.dy - jack.dy));
    }

    for (final b in out.balls) {
      final p = map(b.at);
      b
        ..color = col(b.color)
        ..x = p.dx
        ..y = p.dy;
    }
    for (final e in out.elements) {
      final p = map(e.at);
      if (e.hasEnd) {
        final q = map(e.end);
        e
          ..x2 = q.dx
          ..y2 = q.dy;
      }
      e
        ..x = p.dx
        ..y = p.dy;
    }
    final own = col(fromColor);
    for (final t in out.throws) {
      final wasOwn = t.color == fromColor;
      t.color = col(t.color);
      var p = map(t.to);
      if (t.out) p = PlayHit.edgeOf(p);
      t
        ..toX = p.dx
        ..toY = p.dy;
      final land = t.land;
      if (land != null) {
        final l = map(land);
        t
          ..landX = l.dx
          ..landY = l.dy;
      }
      final via = t.via;
      if (via != null) {
        final v = map(via);
        t
          ..viaX = v.dx
          ..viaY = v.dy;
      }
      for (final h in t.hits) {
        var q = map(h.to);
        if (h.out) q = PlayHit.edgeOf(q);
        h
          ..toX = q.dx
          ..toY = q.dy;
      }
      // Cajón: el atleta sale del cajón del montaje; los demás conservan su posición relativa.
      if (wasOwn || t.color == own) {
        t.box = toBox;
      } else {
        final rel = t.box - fromBox;
        var b = toBox + (mirror ? -rel : rel);
        if (b < 1 || b > 6) b = toBox - (mirror ? -rel : rel);
        t.box = b.clamp(1, 6);
        if (t.box == toBox && t.color != 'blanca') t.box = toBox <= 3 ? toBox + 1 : toBox - 1;
      }
    }
    return out;
  }
}
