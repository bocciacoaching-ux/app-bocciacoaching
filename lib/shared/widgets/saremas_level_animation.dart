import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/saremas_plan.dart';
import '../../core/theme/app_dimens.dart';

/// Color de cada nivel 0..5 (de rojo a verde).
Color saremasLevelColor(int level) => const [
      Color(0xFFD32F2F),
      Color(0xFFF4511E),
      Color(0xFFFB8C00),
      Color(0xFFF9A825),
      Color(0xFF7CB342),
      Color(0xFF2E7D32),
    ][level.clamp(0, 5).toInt()];

const _red = Color(0xFFE53935);
const _blue = Color(0xFF1E88E5);

// ══════════════════════════════════════════════════════════════════════
// SELECTOR DE NIVEL: 6 animaciones (0 a 5)
// ══════════════════════════════════════════════════════════════════════

/// Cuadrícula con las 6 representaciones animadas del componente; el
/// entrenador toca la que corresponde a lo que hizo el atleta.
class SaremasLevelPicker extends StatelessWidget {
  final String component;

  /// Roja | Azul: color de la bola del atleta.
  final String diagonal;
  final List<String> rubric;
  final int? selected;
  final ValueChanged<int> onSelected;

  const SaremasLevelPicker({
    super.key,
    required this.component,
    required this.diagonal,
    required this.rubric,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 760 ? 3 : 2;
      const gap = 10.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var level = 0; level <= 5; level++)
            SizedBox(
              width: w,
              child: _LevelCard(
                component: component,
                diagonal: diagonal,
                level: level,
                text: rubric.length > level ? rubric[level] : '',
                selected: selected == level,
                dimmed: selected != null && selected != level,
                onTap: () => onSelected(level),
              ),
            ),
        ],
      );
    });
  }
}

class _LevelCard extends StatelessWidget {
  final String component;
  final String diagonal;
  final int level;
  final String text;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  const _LevelCard({
    required this.component,
    required this.diagonal,
    required this.level,
    required this.text,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = saremasLevelColor(level);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: dimmed ? 0.55 : 1,
      child: Material(
        color: selected ? color.withValues(alpha: 0.10) : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          onLongPress: () => showSaremasLevelDetail(context, component: component, diagonal: diagonal, level: level, text: text),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: selected ? color : AppColors.border, width: selected ? 2.5 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Stack(children: [
                SaremasLevelAnimation(component: component, diagonal: diagonal, level: level),
                Positioned(
                  left: 6,
                  top: 6,
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.white, width: 2),
                    ),
                    child: Text('$level',
                        style: const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontWeight: FontWeight.w900, fontSize: AppType.body)),
                  ),
                ),
                if (selected)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Icon(Symbols.check_circle_rounded, fill: 1, color: color, size: 24),
                  ),
              ]),
              const SizedBox(height: AppSpace.s6),
              Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: AppType.fontFamily, 
                  fontSize: AppType.label,
                  height: 1.25,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Vista ampliada de un nivel (mantener presionada la tarjeta).
Future<void> showSaremasLevelDetail(
  BuildContext context, {
  required String component,
  required String diagonal,
  required int level,
  required String text,
}) {
  final color = saremasLevelColor(level);
  return showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, 0),
      title: Row(children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: color,
          child: Text('$level', style: const TextStyle(fontFamily: AppType.fontFamily, color: AppColors.white, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(child: Text(component, style: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800))),
      ]),
      content: SizedBox(
        width: 460,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SaremasLevelAnimation(component: component, diagonal: diagonal, level: level),
          const SizedBox(height: AppSpace.s12),
          Text(text, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.body, height: 1.35)),
          const SizedBox(height: AppSpace.s8),
          const _Legend(),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text('comun.cerrar'.tr))],
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, String label, {bool border = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: border ? Border.all(color: AppColors.borderStrong) : null,
            ),
          ),
          const SizedBox(width: AppSpace.s4),
          Text(label, style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]);
    return Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s4, children: [
      dot(AppColors.white, 'Blanca', border: true),
      dot(const Color(0xFF4E9A3D), 'saremasLevelAnimation.menos25Cm'.tr),
      dot(const Color(0xFFC2D6A8), 'saremasLevelAnimation.menos50Cm'.tr),
      dot(_red, 'saremasLevelAnimation.rojaSaleSuLado'.tr),
      dot(_blue, 'Azul: lado contrario'),
      Text('saremasLevelAnimation.otraBolaColorEs'.tr,
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
    ]);
  }
}

// ══════════════════════════════════════════════════════════════════════
// ANIMACIÓN DE UN NIVEL
// ══════════════════════════════════════════════════════════════════════

/// Animación en bucle de lo que representa el [level] (0-5) de un componente.
class SaremasLevelAnimation extends StatefulWidget {
  final String component;
  final String diagonal;
  final int level;

  const SaremasLevelAnimation({super.key, required this.component, required this.diagonal, required this.level});

  @override
  State<SaremasLevelAnimation> createState() => _SaremasLevelAnimationState();
}

class _SaremasLevelAnimationState extends State<SaremasLevelAnimation> with SingleTickerProviderStateMixin {
  // 3,2 s de jugada + 1,4 s mostrando el resultado.
  static const _play = 3.2;
  static const _total = 4.6;
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4600))..repeat();

  @override
  void didUpdateWidget(covariant SaremasLevelAnimation old) {
    super.didUpdateWidget(old);
    if (old.component != widget.component || old.level != widget.level) {
      _c
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = saremasComponent(widget.component);
    final scene = _scenes(info.family, info.lift)[widget.level.clamp(0, 5).toInt()];
    final own = widget.diagonal == 'Azul' ? _blue : _red;
    final rival = own == _red ? _blue : _red;
    return AspectRatio(
      aspectRatio: _W / _H,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(
              painter: _ScenePainter(
                scene: scene,
                t: math.min(1.0, _c.value * _total / _play),
                own: own,
                rival: rival,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Modelo de la escena ──────────────────────────────────────────────

/// Ventana de 3 × 1,8 m alrededor de la blanca; el atleta lanza desde la izquierda.
const double _W = 3.0;
const double _H = 1.8;
const double _R = 0.1; // radio dibujado de las bolas
const double _zoneInner = 0.25; // círculo verde oscuro (25 cm)
const double _penaltyHalf = 0.175; // mitad del cuadro de penal (35 cm)
const double _zoneOuter = 0.5; // círculo verde claro (50 cm)

enum _Kind { own, rival, jack }

class _K {
  final double x, y, t;
  const _K(this.x, this.y, this.t);
}

class _Ball {
  final _Kind kind;
  final List<_K> keys;
  final double lift;
  final bool top;
  final bool thrown;

  const _Ball(this.kind, this.keys, {this.lift = 0, this.top = false, this.thrown = false});

  bool visible(double t) => !thrown || t >= keys.first.t;

  Offset at(double t) {
    if (t <= keys.first.t || keys.length == 1) return Offset(keys.first.x, keys.first.y);
    if (t >= keys.last.t) return Offset(keys.last.x, keys.last.y);
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i], b = keys[i + 1];
      if (t >= a.t && t < b.t) {
        var p = (t - a.t) / (b.t - a.t);
        if (i == keys.length - 2) p = Curves.easeOutCubic.transform(p);
        return Offset(a.x + (b.x - a.x) * p, a.y + (b.y - a.y) * p);
      }
    }
    return Offset(keys.last.x, keys.last.y);
  }

  /// Altura del vuelo (solo en el primer tramo de una bola aérea).
  double height(double t) {
    if (lift == 0 || keys.length < 2) return 0;
    final a = keys[0], b = keys[1];
    if (t <= a.t || t >= b.t) return 0;
    return math.sin(math.pi * (t - a.t) / (b.t - a.t)) * lift;
  }

  /// 0..1 mientras se monta sobre otra bola (último tramo).
  double climb(double t) {
    if (!top || keys.length < 2) return 0;
    final a = keys[keys.length - 2], b = keys.last;
    if (t <= a.t) return 0;
    if (t >= b.t) return 1;
    return (t - a.t) / (b.t - a.t);
  }
}

class _Scene {
  final List<_Ball> balls;

  /// Marca de jugada inválida.
  final Offset? cross;

  /// Muestra la línea de visión desde el box del rival hasta la blanca.
  final bool rivalView;

  /// Penal: cuadro de 35 × 35 cm en el centro de la cancha (sin blanca).
  /// [penaltyValid]: true = válido (borde verde), false = toca la línea (borde rojo).
  final bool penaltyBox;
  final bool? penaltyValid;

  const _Scene(this.balls, {this.cross, this.rivalView = false, this.penaltyBox = false, this.penaltyValid});
}

// ── Constructores de escenas ─────────────────────────────────────────

const _start = _K(-0.2, 0.9, 0);

_Ball _jack() => const _Ball(_Kind.jack, [_K(2.0, 0.9, 0)]);
_Ball _st(_Kind k, double x, double y) => _Ball(k, [_K(x, y, 0)]);
_Ball _mv(_Kind k, double x, double y, double x1, double y1, {double t0 = 0.5, double t1 = 0.8}) =>
    _Ball(k, [_K(x, y, t0), _K(x1, y1, t1)]);
_Ball _shot(List<_K> keys, {double lift = 0, bool top = false}) =>
    _Ball(_Kind.own, [_start, ...keys], lift: lift, top: top, thrown: true);

/// Las 6 escenas (nivel 0..5) de cada familia.
List<_Scene> _scenes(SaremasFamily f, double lift) {
  const o = _Kind.own, r = _Kind.rival, j = _Kind.jack;
  switch (f) {
    case SaremasFamily.salida:
      _Ball jkS(double x, double y) => _Ball(j, [const _K(-0.2, 0.9, 0), _K(x, y, 0.4)], thrown: true);
      _Ball col(double x, double y) => _Ball(o, [const _K(-0.2, 0.9, 0.45), _K(x, y, 0.9)], thrown: true);
      return [
        // Siempre bloquea la línea del rival; cambia la distancia a la blanca.
        _Scene([jkS(2.0, 0.9), col(1.97, 0.4)], rivalView: true), // no bloquea
        _Scene([jkS(2.0, 0.9), col(1.39, 1.13)], rivalView: true), // 40–50 cm
        _Scene([jkS(2.0, 0.9), col(1.49, 1.1)], rivalView: true), // 30–40 cm
        _Scene([jkS(2.0, 0.9), col(1.58, 1.06)], rivalView: true), // 20–30 cm
        _Scene([jkS(2.0, 0.9), col(1.67, 1.03)], rivalView: true), // 10–20 cm
        _Scene([jkS(2.0, 0.9), col(1.8, 0.98)], rivalView: true), // hasta 10 cm
      ];

    case SaremasFamily.romper:
      _Ball a([_K? to]) => to == null ? _st(r, 1.75, 0.76) : _mv(r, 1.75, 0.76, to.x, to.y, t1: 0.85);
      _Ball b([_K? to]) => to == null ? _st(r, 1.75, 1.04) : _mv(r, 1.75, 1.04, to.x, to.y, t1: 0.85);
      final c = _st(r, 2.4, 1.0);
      return [
        _Scene([_jack(), a(), b(), c, _shot(const [_K(3.3, 1.75, 0.75)], lift: lift)]),
        _Scene([_jack(), a(), b(const _K(1.82, 1.0, 0)), c,
          _shot(const [_K(1.57, 1.18, 0.5), _K(2.4, 1.6, 0.85)], lift: lift)]),
        _Scene([_jack(), a(const _K(2.6, 0.58, 0)), b(), c,
          _shot(const [_K(1.55, 0.8, 0.5), _K(1.62, 0.78, 0.7)], lift: lift)]),
        _Scene([_jack(), a(const _K(2.3, 0.25, 0)), b(const _K(2.4, 1.65, 0)), c,
          _shot(const [_K(1.55, 0.9, 0.5), _K(1.45, 0.9, 0.7)], lift: lift)]),
        _Scene([_jack(), a(const _K(2.3, 0.25, 0)), b(const _K(2.4, 1.65, 0)), c,
          _shot(const [_K(1.55, 0.9, 0.5), _K(1.57, 0.98, 0.8)], lift: lift)]),
        _Scene([_jack(), a(const _K(2.3, 0.25, 0)), b(const _K(2.4, 1.65, 0)), c,
          _shot(const [_K(1.55, 0.9, 0.5), _K(1.79, 0.9, 0.85)], lift: lift)]),
      ];

    case SaremasFamily.empujarAdentro:
      _Ball p([_K? to]) => to == null ? _st(o, 1.25, 0.95) : _mv(o, 1.25, 0.95, to.x, to.y, t1: 0.75);
      final rvA = _st(r, 2.3, 1.25);
      const hitA = _K(1.05, 0.93, 0.5);
      return [
        _Scene([_jack(), p(), rvA, _shot(const [_K(3.3, 0.35, 0.75)])]),
        _Scene([_jack(), p(const _K(1.35, 0.95, 0)), rvA, _shot(const [hitA, _K(1.1, 0.93, 0.65)])]),
        _Scene([_jack(), p(const _K(1.6, 1.45, 0)), rvA, _shot(const [hitA, _K(1.08, 0.95, 0.65)])]),
        _Scene([_jack(), p(const _K(1.52, 1.02, 0)), rvA, _shot(const [hitA, _K(1.1, 0.94, 0.65)])]),
        _Scene([_jack(), p(const _K(1.79, 0.95, 0)), rvA, _shot(const [hitA, _K(1.1, 0.94, 0.65)])]),
        _Scene([_jack(), p(const _K(1.79, 0.95, 0)), rvA, _shot(const [hitA, _K(1.6, 0.93, 0.85)])]),
      ];

    case SaremasFamily.empujarAfuera:
      _Ball rvF([_K? to]) => to == null ? _st(r, 1.78, 0.98) : _mv(r, 1.78, 0.98, to.x, to.y, t1: 0.8);
      final r2 = _st(r, 2.35, 0.62);
      const hitF = _K(1.62, 0.85, 0.5);
      return [
        _Scene([_jack(), rvF(), r2, _shot(const [_K(3.3, 0.1, 0.75)])]),
        _Scene([_jack(), rvF(const _K(1.84, 1.03, 0)), r2, _shot(const [hitF, _K(1.6, 0.84, 0.6)])]),
        _Scene([_jack(), rvF(const _K(1.95, 1.25, 0)), r2, _shot(const [hitF, _K(1.6, 0.84, 0.6)])]),
        _Scene([_jack(), rvF(const _K(2.3, 1.55, 0)), r2, _shot(const [hitF, _K(1.42, 0.9, 0.7)])]),
        _Scene([_jack(), rvF(const _K(2.3, 1.55, 0)), r2, _shot(const [hitF, _K(1.6, 0.9, 0.75)])]),
        _Scene([_jack(), rvF(const _K(2.3, 1.55, 0)), r2, _shot(const [hitF, _K(1.79, 0.92, 0.85)])]),
      ];

    case SaremasFamily.empujarBlanca:
      _Ball jkB([_K? to]) => to == null ? _jack() : _mv(j, 2.0, 0.9, to.x, to.y, t1: 0.75);
      final rvB = _st(r, 1.95, 0.62);
      final o1 = _st(o, 2.75, 1.05);
      const hitB = _K(1.8, 0.92, 0.5);
      return [
        _Scene([jkB(), rvB, o1, _shot(const [_K(3.3, 1.6, 0.75)])]),
        _Scene([jkB(const _K(2.06, 0.9, 0)), rvB, o1, _shot(const [hitB, _K(1.82, 0.92, 0.6)])]),
        _Scene([jkB(const _K(2.2, 0.62, 0)), rvB, o1, _shot(const [_K(1.84, 1.02, 0.5), _K(1.8, 1.05, 0.6)])]),
        _Scene([jkB(const _K(2.25, 0.9, 0)), rvB, o1, _shot(const [hitB, _K(1.85, 0.92, 0.6)])]),
        _Scene([jkB(const _K(2.5, 0.95, 0)), rvB, o1, _shot(const [hitB, _K(1.85, 0.92, 0.6)])]),
        _Scene([jkB(const _K(2.5, 0.95, 0)), rvB, o1, _shot(const [hitB, _K(2.25, 0.93, 0.85)])]),
      ];

    case SaremasFamily.sapito:
      final h = lift == 0 ? 0.3 : lift;
      return [
        _Scene([_jack(), _mv(r, 1.2, 0.9, 1.3, 0.92, t0: 0.45, t1: 0.6), _shot(const [_K(1.0, 0.9, 0.45)])]),
        _Scene([_jack(), _st(r, 1.2, 0.9), _shot(const [_K(1.7, 0.9, 0.5), _K(3.05, 1.0, 0.85)], lift: h)]),
        _Scene([_jack(), _st(r, 1.2, 0.9), _shot(const [_K(1.6, 1.0, 0.5), _K(2.65, 1.25, 0.85)], lift: h)]),
        _Scene([_jack(), _st(r, 1.2, 0.9), _shot(const [_K(1.55, 1.0, 0.5), _K(2.35, 1.05, 0.85)], lift: h)]),
        _Scene([_jack(), _st(r, 1.2, 0.9), _shot(const [_K(1.55, 0.95, 0.5), _K(1.77, 0.98, 0.85)], lift: h)]),
        _Scene([_jack(), _st(r, 1.2, 0.9), _shot(const [_K(1.5, 0.9, 0.5), _K(1.8, 0.9, 0.85)], lift: h)]),
      ];

    case SaremasFamily.montar:
      final tgM = _st(r, 1.8, 0.9);
      return [
        _Scene([_jack(), tgM, _shot(const [_K(1.0, 0.88, 0.75)])]),
        _Scene([_jack(), _mv(r, 1.8, 0.9, 1.82, 0.86, t1: 0.6), _shot(const [_K(1.6, 0.9, 0.5), _K(1.75, 1.45, 0.85)])]),
        _Scene([_jack(), tgM, _shot(const [_K(1.62, 1.12, 0.8)])]),
        _Scene([_jack(), tgM, _shot(const [_K(1.6, 0.9, 0.8)])]),
        _Scene([_jack(), tgM, _shot(const [_K(1.6, 0.92, 0.55), _K(1.72, 1.0, 0.85)], top: true)]),
        _Scene([_jack(), tgM, _shot(const [_K(1.6, 0.9, 0.55), _K(1.8, 0.92, 0.85)], top: true)]),
      ];

    case SaremasFamily.apoyar:
      final tgA = _st(r, 1.75, 0.85);
      return [
        _Scene([_jack(), tgA, _shot(const [_K(3.3, 1.6, 0.75)])]),
        _Scene([_jack(), tgA, _shot(const [_K(1.0, 1.1, 0.8)])]),
        _Scene([_jack(), tgA, _shot(const [_K(1.35, 1.05, 0.8)])]),
        _Scene([_jack(), tgA, _shot(const [_K(1.52, 0.92, 0.8)])]),
        _Scene([_jack(), _mv(r, 1.75, 0.85, 1.82, 0.8, t1: 0.7), _shot(const [_K(1.58, 0.84, 0.5), _K(1.62, 0.82, 0.7)])]),
        _Scene([_jack(), tgA, _shot(const [_K(1.55, 0.86, 0.8)])]),
      ];

    case SaremasFamily.arrimar:
      return [
        _Scene([_jack(), _shot(const [_K(3.3, 0.35, 0.7)], lift: lift)], rivalView: true),
        _Scene([_jack(), _shot(const [_K(1.05, 0.45, 0.8)], lift: lift)], rivalView: true),
        _Scene([_jack(), _shot(const [_K(1.45, 0.55, 0.8)], lift: lift)], rivalView: true),
        _Scene([_jack(), _shot(const [_K(1.62, 0.72, 0.8)], lift: lift)], rivalView: true),
        _Scene([_jack(), _shot(const [_K(1.97, 0.68, 0.8)], lift: lift)], rivalView: true),
        _Scene([_jack(), _shot(const [_K(1.81, 0.97, 0.8)], lift: lift)], rivalView: true),
      ];

    case SaremasFamily.penal:
      // Cuadro de 35 cm centrado en (2.0, 0.9); la bola se dibuja exagerada,
      // así que "dentro sin tocar" es con el centro muy cerca del centro del cuadro.
      _Scene pen(double x, double y, {bool? valid, double t = 0.8}) =>
          _Scene([_shot([_K(x, y, t)], lift: lift)], penaltyBox: true, penaltyValid: valid);
      return [
        pen(3.3, 0.35, t: 0.7),
        pen(1.0, 1.2),
        pen(1.5, 1.15),
        pen(1.72, 0.92, valid: false), // toca la línea desde afuera
        pen(1.86, 0.95, valid: false), // dentro, pero pisando la línea
        pen(2.0, 0.9, valid: true), // dentro sin tocar los bordes
      ];

    case SaremasFamily.libre:
      return [
        _Scene([_jack(), _shot(const [_K(3.3, 1.2, 0.7)], lift: lift)]),
        _Scene([_jack(), _shot(const [_K(1.05, 0.65, 0.8)], lift: lift)]),
        _Scene([_jack(), _shot(const [_K(1.45, 1.2, 0.8)], lift: lift)]),
        _Scene([_jack(), _shot(const [_K(1.62, 1.05, 0.8)], lift: lift)]),
        _Scene([_jack(), _shot(const [_K(1.76, 0.98, 0.8)], lift: lift)]),
        _Scene([_jack(), _shot(const [_K(1.8, 0.9, 0.8)], lift: lift)]),
      ];
  }
}

// ── Pintor ───────────────────────────────────────────────────────────

class _ScenePainter extends CustomPainter {
  final _Scene scene;
  final double t;
  final Color own;
  final Color rival;

  _ScenePainter({required this.scene, required this.t, required this.own, required this.rival});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _W;
    Offset px(Offset m) => Offset(m.dx * s, m.dy * s);

    // Las escenas están dibujadas para el atleta ROJO: hace la salida a su lado
    // (arriba) y el rival azul lanza desde el box del lado contrario (abajo).
    // Con el atleta AZUL todo se refleja: su lado abajo y el rival arriba.
    final mirror = own == _blue;
    canvas.save();
    if (mirror) {
      canvas
        ..translate(0, size.height)
        ..scale(1, -1);
    }

    // Cancha.
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF5E6C8));
    final grid = Paint()
      ..color = const Color(0x14000000)
      ..strokeWidth = 1;
    for (double x = 0.5; x < _W; x += 0.5) {
      canvas.drawLine(Offset(x * s, 0), Offset(x * s, size.height), grid);
    }
    for (double y = 0.5; y < _H; y += 0.5) {
      canvas.drawLine(Offset(0, y * s), Offset(size.width, y * s), grid);
    }
    // Flecha de dirección del lanzamiento.
    final arrow = Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final ay = 0.9 * s;
    canvas.drawLine(Offset(4, ay), Offset(0.35 * s, ay), arrow);
    canvas.drawPath(
      Path()
        ..moveTo(0.35 * s - 6, ay - 5)
        ..lineTo(0.35 * s, ay)
        ..lineTo(0.35 * s - 6, ay + 5),
      arrow,
    );

    // Penal: cuadro de 35 × 35 cm en el centro de la cancha.
    if (scene.penaltyBox) {
      const half = _penaltyHalf;
      final rect = Rect.fromLTRB((2.0 - half) * s, (0.9 - half) * s, (2.0 + half) * s, (0.9 + half) * s);
      canvas.drawRect(rect, Paint()..color = Colors.white.withValues(alpha: 0.75));
      final settled = t >= 0.82;
      final border = !settled || scene.penaltyValid == null
          ? const Color(0xFF394452)
          : scene.penaltyValid!
              ? const Color(0xFF2E7D32)
              : const Color(0xFFD32F2F);
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = settled && scene.penaltyValid != null ? 2.6 : 1.8
          ..color = border,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: 'saremasLevelAnimation.n35Cm'.tr,
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: math.max(7, 0.07 * s), fontWeight: FontWeight.w700, color: const Color(0xFF545D69)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // Fuera del espejo el texto saldría invertido: se compensa.
      canvas.save();
      final tc = Offset(rect.center.dx, rect.bottom + tp.height * 0.7);
      canvas.translate(tc.dx, tc.dy);
      if (own == _blue) canvas.scale(1, -1);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Zonas alrededor de la blanca, como en la prueba de fuerza:
    // verde oscuro = menos de 25 cm, verde claro = menos de 50 cm.
    final jackBall = scene.balls.where((b) => b.kind == _Kind.jack).firstOrNull;
    if (jackBall != null && jackBall.visible(t)) {
      final c = px(jackBall.at(t));
      canvas.drawCircle(c, _zoneOuter * s, Paint()..color = const Color(0xFFC2D6A8));
      canvas.drawCircle(c, _zoneInner * s, Paint()..color = const Color(0xFF4E9A3D).withValues(alpha: 0.85));
    }


    // Ángulo del rival: desde su box hasta la blanca; se corta si una bola propia lo tapa.
    if (scene.rivalView) _paintRivalView(canvas, size, s);

    // Rastro de las bolas lanzadas.
    for (final b in scene.balls.where((b) => b.thrown && b.visible(t))) {
      final path = Path();
      const steps = 30;
      final t0 = b.keys.first.t;
      for (var i = 0; i <= steps; i++) {
        final tt = t0 + (t - t0) * i / steps;
        final p = px(b.at(tt));
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = _colorOf(b.kind).withValues(alpha: b.kind == _Kind.jack ? 0.0 : 0.30),
      );
    }

    // Bolas: primero las del suelo, luego las que vuelan o se montan.
    final ordered = [...scene.balls.where((b) => b.visible(t))]
      ..sort((a, b) => _layer(a).compareTo(_layer(b)));
    final r = _R * s;
    for (final b in ordered) {
      final p = px(b.at(t));
      final h = b.height(t);
      final climb = b.climb(t);
      if (h > 0) {
        // Sombra en el suelo y bola elevada.
        canvas.drawOval(
          Rect.fromCenter(center: p, width: r * 2, height: r * 1.2),
          Paint()..color = Colors.black.withValues(alpha: 0.18),
        );
        _ball(canvas, p.translate(0, -h * s * 0.8), r * (1 + h * 0.6), b.kind);
      } else if (climb > 0) {
        canvas.drawCircle(p.translate(2, 3), r, Paint()..color = Colors.black.withValues(alpha: 0.18 * climb));
        _ball(canvas, p.translate(0, -r * 0.35 * climb), r * (1 + 0.14 * climb), b.kind);
      } else {
        _ball(canvas, p, r, b.kind);
      }
    }

    // Jugada inválida.
    if (scene.cross != null && t > 0.45) {
      final c = px(scene.cross!);
      final k = 0.12 * s;
      final x = Paint()
        ..color = const Color(0xFFD32F2F)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(c.translate(-k, -k), c.translate(k, k), x);
      canvas.drawLine(c.translate(-k, k), c.translate(k, -k), x);
    }
    canvas.restore();

    // Rótulo del box del rival (fuera del espejo para que el texto se lea bien).
    if (_rivalVisible) {
      final tp = TextPainter(
        text: TextSpan(
          text: 'saremasLevelAnimation.boxRival'.tr,
          style: TextStyle(fontFamily: AppType.fontFamily, fontSize: math.max(8, 0.075 * s), fontWeight: FontWeight.w800, color: rival),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(3, mirror ? 2 : size.height - tp.height - 2));
    }
  }

  bool get _rivalVisible {
    if (!scene.rivalView) return false;
    final jack = scene.balls.where((b) => b.kind == _Kind.jack).firstOrNull;
    if (jack == null || !jack.visible(t)) return false;
    return !(jack.thrown && t < jack.keys.last.t);
  }

  /// Box del rival: lado contrario al del atleta (abajo a la izquierda en la escena roja).
  static const _rivalOrigin = Offset(-0.05, 1.68);

  /// Línea de visión desde el box del rival hasta la blanca.
  void _paintRivalView(Canvas canvas, Size size, double s) {
    // En la salida la línea aparece cuando la blanca ya se detuvo.
    if (!_rivalVisible) return;
    final jack = scene.balls.firstWhere((b) => b.kind == _Kind.jack);
    const origin = _rivalOrigin;
    final j = jack.at(t);

    // ¿Alguna bola propia corta la línea antes de la blanca?
    final d = j - origin;
    final len2 = d.dx * d.dx + d.dy * d.dy;
    double? cut;
    for (final b in scene.balls.where((b) => b.kind == _Kind.own && b.visible(t))) {
      if (t < b.keys.last.t) continue; // solo bolas ya detenidas
      final p = b.at(t);
      final u = ((p.dx - origin.dx) * d.dx + (p.dy - origin.dy) * d.dy) / len2;
      if (u <= 0.2 || u >= 1) continue;
      final q = origin + d * u;
      if ((p - q).distance <= _R * 1.6) {
        final pu = u - (_R * 1.2) / math.sqrt(len2);
        cut = cut == null ? pu : math.min(cut, pu);
      }
    }

    // Box del rival.
    final box = Rect.fromLTWH(0, (_H - 0.24) * s, 0.42 * s, 0.24 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(4)),
      Paint()..color = rival.withValues(alpha: 0.18),
    );

    final end = origin + d * (cut ?? 1.0);
    final blocked = cut != null;
    final line = Paint()
      ..color = (blocked ? rival.withValues(alpha: 0.35) : rival.withValues(alpha: 0.8))
      ..strokeWidth = 1.6;
    // Línea discontinua.
    final a = Offset(origin.dx * s, origin.dy * s), b = Offset(end.dx * s, end.dy * s);
    final total = (b - a).distance;
    const dash = 5.0, gap = 4.0;
    final dir = total == 0 ? Offset.zero : (b - a) / total;
    for (double x = 0; x < total; x += dash + gap) {
      canvas.drawLine(a + dir * x, a + dir * math.min(x + dash, total), line);
    }
    if (blocked) {
      // Marca de bloqueo verde en el punto de corte.
      final c = b;
      final k = 0.06 * s;
      final g = Paint()
        ..color = const Color(0xFF2E7D32)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      final n = Offset(-dir.dy, dir.dx);
      canvas.drawLine(c - n * k * 1.4, c + n * k * 1.4, g);
    } else if (t > 0.9) {
      // Ángulo libre: punta de flecha sobre la blanca.
      final tip = Offset(j.dx * s, j.dy * s) - dir * (_R * s);
      final n = Offset(-dir.dy, dir.dx);
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo((tip - dir * 7 + n * 4).dx, (tip - dir * 7 + n * 4).dy)
          ..lineTo((tip - dir * 7 - n * 4).dx, (tip - dir * 7 - n * 4).dy)
          ..close(),
        Paint()..color = rival.withValues(alpha: 0.8),
      );
    }
  }

  int _layer(_Ball b) => (b.lift > 0 || b.top) ? 2 : (b.kind == _Kind.jack ? 0 : 1);

  Color _colorOf(_Kind k) => switch (k) {
        _Kind.own => own,
        _Kind.rival => rival,
        _Kind.jack => Colors.white,
      };

  void _ball(Canvas canvas, Offset c, double r, _Kind kind) {
    final color = _colorOf(kind);
    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = kind == _Kind.jack ? const Color(0xFF9E9E9E) : Color.lerp(color, Colors.black, 0.35)!,
    );
    canvas.drawCircle(c.translate(-r * 0.35, -r * 0.35), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.45));
  }


  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      old.t != t || old.scene != scene || old.own != own || old.rival != rival;
}
