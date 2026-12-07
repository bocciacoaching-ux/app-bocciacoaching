import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/achievement_service.dart';
import '../../data/models/achievement.dart';

/// Medallero en cache de los atletas que se muestran en pantalla.
///
/// Cada [AthleteMedals] pide su atleta; las peticiones de un mismo frame se
/// agrupan en una sola llamada a `GET /v1/achievements/medals`.
class MedalTallyStore extends ChangeNotifier {
  MedalTallyStore._();
  static final MedalTallyStore instance = MedalTallyStore._();

  final Map<String, MedalTally> _tallies = {};
  final Set<String> _requested = {};
  final Set<String> _pending = {};
  Timer? _debounce;

  MedalTally? of(String athleteId) => _tallies[athleteId];

  void ensure(String athleteId) {
    if (athleteId.isEmpty || _requested.contains(athleteId)) return;
    _requested.add(athleteId);
    _pending.add(athleteId);
    _debounce ??= Timer(const Duration(milliseconds: 60), _flush);
  }

  /// Actualiza un atleta (p. ej. al guardar un logro).
  void put(MedalTally t) {
    _requested.add(t.athleteId);
    _tallies[t.athleteId] = t;
    notifyListeners();
  }

  /// Vuelve a pedir todo lo que se muestre a continuacion.
  void invalidate() {
    _requested.clear();
    _tallies.clear();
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
      for (final id in chunk) {
        _tallies[id] = MedalTally(athleteId: id);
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

  const AthleteMedals({
    super.key,
    required this.athleteId,
    this.size = 22,
    this.alignment = WrapAlignment.start,
    this.showTournaments = false,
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
        final t = store.of(widget.athleteId);
        if (t == null) {
          // Puede que se haya invalidado: se vuelve a pedir.
          store.ensure(widget.athleteId);
          return const SizedBox.shrink();
        }
        if (!t.hasMedals) {
          if (!widget.showTournaments || t.tournaments == 0) return const SizedBox.shrink();
          return Text(
            '${t.tournaments} ${t.tournaments == 1 ? 'torneo' : 'torneos'}',
            style: TextStyle(fontSize: widget.size * 0.5, color: const Color(0xFF6B7785)),
          );
        }
        return MedalTallyRow(tally: t, size: widget.size, alignment: widget.alignment);
      },
    );
  }
}

/// Fila de medallas (oro, plata, bronce) a partir de un [MedalTally].
class MedalTallyRow extends StatelessWidget {
  final MedalTally tally;
  final double size;
  final WrapAlignment alignment;
  const MedalTallyRow({super.key, required this.tally, this.size = 22, this.alignment = WrapAlignment.start});

  @override
  Widget build(BuildContext context) {
    final items = [
      (Medal.oro, tally.gold),
      (Medal.plata, tally.silver),
      (Medal.bronce, tally.bronze),
    ].where((e) => e.$2 > 0);
    return Tooltip(
      message: '${tally.gold} oro · ${tally.silver} plata · ${tally.bronze} bronce',
      child: Wrap(
        alignment: alignment,
        spacing: size * 0.2,
        runSpacing: 4,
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
