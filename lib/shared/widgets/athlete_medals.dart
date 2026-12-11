import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/achievement_service.dart';
import '../../data/models/achievement.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Medallero en cache de los atletas que se muestran en pantalla.
///
/// Cada [AthleteMedals] pide su atleta; las peticiones de un mismo frame se
/// agrupan en una sola llamada a `GET /v1/achievements/medals`.
class MedalTallyStore extends ChangeNotifier {
  MedalTallyStore._();
  static final MedalTallyStore instance = MedalTallyStore._();

  /// Tiempo tras el que un medallero se vuelve a pedir al mostrarse.
  static const _maxAge = Duration(minutes: 5);

  final Map<String, MedalTally> _tallies = {};
  final Map<String, DateTime> _fetchedAt = {};
  final Set<String> _requested = {};
  final Set<String> _pending = {};
  Timer? _debounce;

  /// Mientras haya medallas en pantalla se refrescan cada [_maxAge]: así
  /// aparece lo que registren los deportistas sin recargar.
  Timer? _auto;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _auto ??= Timer.periodic(_maxAge, (_) => refreshAll());
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _auto?.cancel();
      _auto = null;
    }
  }

  MedalTally? of(String athleteId) => _tallies[athleteId];

  /// Pide el medallero si no se tiene o si ya es viejo (mientras llega se
  /// sigue mostrando el anterior).
  void ensure(String athleteId) {
    if (athleteId.isEmpty) return;
    if (_requested.contains(athleteId)) {
      final at = _fetchedAt[athleteId];
      if (at == null || DateTime.now().difference(at) < _maxAge) return;
    }
    _requested.add(athleteId);
    _pending.add(athleteId);
    _debounce ??= Timer(const Duration(milliseconds: 60), _flush);
  }

  /// Actualiza un atleta (p. ej. al guardar un logro).
  void put(MedalTally t) {
    if (t.athleteId.isEmpty) return;
    _requested.add(t.athleteId);
    _tallies[t.athleteId] = t;
    _fetchedAt[t.athleteId] = DateTime.now();
    notifyListeners();
  }

  /// Vuelve a pedir el medallero de un atleta (p. ej. llegó la notificación
  /// de un logro nuevo). Lo que se muestra no desaparece mientras llega.
  void refresh(String athleteId) {
    if (athleteId.isEmpty) return;
    _requested.add(athleteId);
    _pending.add(athleteId);
    _debounce ??= Timer(const Duration(milliseconds: 60), _flush);
  }

  /// Vuelve a pedir, sin borrar lo que se muestra, todos los que haya.
  void refreshAll() {
    for (final id in _tallies.keys.toList()) {
      refresh(id);
    }
  }

  /// Vuelve a pedir todo lo que se muestre a continuacion.
  void invalidate() {
    _requested.clear();
    _tallies.clear();
    _fetchedAt.clear();
    notifyListeners();
  }

  Future<void> _flush() async {
    _debounce = null;
    final ids = _pending.toList();
    _pending.clear();
    if (ids.isEmpty) return;
    for (var i = 0; i < ids.length; i += 100) {
      final chunk = ids.sublist(i, (i + 100).clamp(0, ids.length).toInt());
      final res = await AchievementService.instance.medals(chunk);
      if (!res.ok) {
        // Se podra reintentar la proxima vez que se muestren.
        _requested.removeAll(chunk);
        continue;
      }
      final now = DateTime.now();
      for (final id in chunk) {
        _tallies[id] = MedalTally(athleteId: id);
        _fetchedAt[id] = now;
      }
      for (final t in res.data ?? const <MedalTally>[]) {
        _tallies[t.athleteId] = t;
      }
    }
    notifyListeners();
  }
}

/// Medallas del atleta: una medalla por tipo con el numero dentro.
/// No ocupa espacio si el atleta no tiene medallas.
class AthleteMedals extends StatefulWidget {
  final String athleteId;
  final double size;
  final WrapAlignment alignment;

  /// Muestra los torneos sin medalla cuando no hay medallas.
  final bool showTournaments;

  /// Un espacio fijo por tipo (oro, plata, bronce): en tablas las medallas
  /// quedan alineadas en columnas.
  final bool fixedSlots;

  /// Lo que se muestra si no tiene medallas (p. ej. un guion en tablas).
  final Widget? placeholder;

  const AthleteMedals({
    super.key,
    required this.athleteId,
    this.size = 22,
    this.alignment = WrapAlignment.start,
    this.showTournaments = false,
    this.fixedSlots = false,
    this.placeholder,
  });

  @override
  State<AthleteMedals> createState() => _AthleteMedalsState();
}

class _AthleteMedalsState extends State<AthleteMedals> {
  @override
  void initState() {
    super.initState();
    MedalTallyStore.instance.ensure(widget.athleteId);
  }

  @override
  void didUpdateWidget(covariant AthleteMedals old) {
    super.didUpdateWidget(old);
    if (old.athleteId != widget.athleteId) MedalTallyStore.instance.ensure(widget.athleteId);
  }

  @override
  Widget build(BuildContext context) {
    final store = MedalTallyStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        // Lo pide si falta o si ya es viejo (se invalidó o pasó el tiempo).
        store.ensure(widget.athleteId);
        final t = store.of(widget.athleteId);
        if (t == null) return const SizedBox.shrink();
        if (!t.hasMedals) {
          if (!widget.showTournaments || t.tournaments == 0) return widget.placeholder ?? const SizedBox.shrink();
          return Text(
            '${t.tournaments} ${t.tournaments == 1 ? 'torneo' : 'torneos'}',
            style: TextStyle(fontSize: widget.size * 0.5, color: AppColors.borderStrong),
          );
        }
        return MedalTallyRow(tally: t, size: widget.size, alignment: widget.alignment, fixedSlots: widget.fixedSlots);
      },
    );
  }
}

/// Fila de medallas (oro, plata, bronce) a partir de un [MedalTally].
class MedalTallyRow extends StatelessWidget {
  final MedalTally tally;
  final double size;
  final WrapAlignment alignment;

  /// Un espacio fijo por tipo aunque no tenga de ese tipo.
  final bool fixedSlots;

  const MedalTallyRow({
    super.key,
    required this.tally,
    this.size = 22,
    this.alignment = WrapAlignment.start,
    this.fixedSlots = false,
  });

  @override
  Widget build(BuildContext context) {
    final all = [
      (Medal.oro, tally.gold),
      (Medal.plata, tally.silver),
      (Medal.bronce, tally.bronze),
    ];
    final message = '${tally.gold} oro · ${tally.silver} plata · ${tally.bronze} bronce';
    if (fixedSlots) {
      return Tooltip(
        message: message,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < all.length; i++) ...[
              if (i > 0) SizedBox(width: size * 0.3),
              all[i].$2 > 0
                  ? MedalCountBadge(medal: all[i].$1, count: all[i].$2, size: size)
                  : SizedBox(width: size, height: size + size * 0.42 * 0.55),
            ],
          ],
        ),
      );
    }
    final items = all.where((e) => e.$2 > 0);
    return Tooltip(
      message: message,
      child: Wrap(
        alignment: alignment,
        spacing: size * 0.2,
        runSpacing: AppSpace.s4,
        children: [for (final e in items) MedalCountBadge(medal: e.$1, count: e.$2, size: size)],
      ),
    );
  }
}

/// Medalla con cinta y el numero de medallas de ese tipo dentro.
class MedalCountBadge extends StatelessWidget {
  final Medal medal;
  final int count;
  final double size;
  const MedalCountBadge({super.key, required this.medal, required this.count, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final c = medal.color;
    final dark = Color.lerp(c, Colors.black, 0.25)!;
    final ribbon = size * 0.42;
    final label = count > 99 ? '99+' : '$count';
    return Semantics(
      label: '$count ${medal.label.toLowerCase()}',
      child: SizedBox(
        width: size,
        height: size + ribbon * 0.55,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            // Cinta
            Positioned(
              top: 0,
              child: CustomPaint(
                size: Size(size * 0.62, ribbon),
                painter: _RibbonPainter(dark),
              ),
            ),
            // Disco
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color.lerp(c, Colors.white, 0.45)!, c, dark],
                  stops: const [0, 0.55, 1],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white, width: size * 0.07),
                boxShadow: [BoxShadow(color: dark.withValues(alpha: 0.35), blurRadius: 3, offset: const Offset(0, 1))],
              ),
              child: FittedBox(
                child: Padding(
                  padding: EdgeInsets.all(size * 0.12),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.5,
                      height: 1,
                      shadows: [Shadow(color: dark, blurRadius: 2)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  final Color color;
  _RibbonPainter(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = color;
    final w = s.width;
    final h = s.height;
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(w * 0.42, 0)
          ..lineTo(w * 0.62, h)
          ..lineTo(w * 0.2, h)
          ..close(),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(w, 0)
          ..lineTo(w * 0.58, 0)
          ..lineTo(w * 0.38, h)
          ..lineTo(w * 0.8, h)
          ..close(),
        p..color = Color.lerp(color, Colors.white, 0.18)!);
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter old) => old.color != color;
}
