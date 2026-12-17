import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';

/// Un paso del recorrido: resalta [target] (si es null, el globo va centrado)
/// y explica qué es y dónde está.
class TourStep {
  final GlobalKey? target;
  final String title;
  final String body;
  const TourStep({this.target, required this.title, required this.body});
}

/// Recorrido corto por una pantalla («dónde está cada cosa»).
///
/// - [FeatureTour.maybeStart]: la primera vez que el usuario entra.
/// - [FeatureTour.start]: siempre (botón «?» de la barra).
///
/// Se recuerda por [id] en el dispositivo.
abstract final class FeatureTour {
  static String _prefKey(String id) => 'feature_tour_seen_v1_$id';
  static bool _running = false;

  /// Lo muestra solo si el usuario todavía no lo vio.
  static Future<void> maybeStart(
    BuildContext context, {
    required String id,
    required List<TourStep> steps,
    ScrollController? scroll,
  }) async {
    if (_running) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefKey(id)) ?? false) return;
    } catch (_) {
      return;
    }
    if (!context.mounted) return;
    await start(context, id: id, steps: steps, scroll: scroll);
  }

  /// Lo muestra siempre y lo marca como visto al terminar o saltar.
  static Future<void> start(
    BuildContext context, {
    required String id,
    required List<TourStep> steps,
    ScrollController? scroll,
  }) async {
    if (_running || steps.isEmpty) return;
    _running = true;
    try {
      await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        pageBuilder: (_, __, ___) => _TourOverlay(steps: steps, scroll: scroll),
        transitionsBuilder: (ctx, anim, __, child) => MediaQuery.of(ctx).disableAnimations
            ? child
            : FadeTransition(opacity: anim, child: child),
      ));
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_prefKey(id), true);
      } catch (_) {}
    } finally {
      _running = false;
    }
  }
}

/// Botón «?» para volver a ver el recorrido de la pantalla.
class FeatureTourButton extends StatelessWidget {
  final VoidCallback onPressed;
  const FeatureTourButton({required this.onPressed, super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Ver recorrido de esta pantalla',
        onPressed: onPressed,
        icon: Icon(Icons.help_outline_rounded, color: AppColors.primary),
      );
}

/// Lanza el recorrido automáticamente la primera vez, cuando [ready] pasa a
/// true (es decir, cuando la pantalla ya tiene su contenido).
class FeatureTourAutoStart extends StatefulWidget {
  final String id;
  final bool ready;
  final List<TourStep> Function() steps;
  final ScrollController? scroll;
  final Widget child;
  const FeatureTourAutoStart({
    required this.id,
    required this.ready,
    required this.steps,
    this.scroll,
    required this.child,
    super.key,
  });

  @override
  State<FeatureTourAutoStart> createState() => _FeatureTourAutoStartState();
}

class _FeatureTourAutoStartState extends State<FeatureTourAutoStart> {
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    _maybe();
  }

  @override
  void didUpdateWidget(FeatureTourAutoStart old) {
    super.didUpdateWidget(old);
    _maybe();
  }

  void _maybe() {
    if (_tried || !widget.ready) return;
    _tried = true;
    // Deja que la pantalla termine de dibujarse antes de medir.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      // Solo si esta pantalla es la que está arriba (no detrás de otra ruta).
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      FeatureTour.maybeStart(context, id: widget.id, steps: widget.steps(), scroll: widget.scroll);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ─────────────────────────────────────────────────────────────────────────

class _TourOverlay extends StatefulWidget {
  final List<TourStep> steps;
  final ScrollController? scroll;
  const _TourOverlay({required this.steps, this.scroll});

  @override
  State<_TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<_TourOverlay> {
  int _index = 0;
  Rect? _rect;
  bool _measuring = true;
  final _nextFocus = FocusNode();

  List<TourStep> get _steps => widget.steps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(0, forward: true));
  }

  @override
  void dispose() {
    _nextFocus.dispose();
    super.dispose();
  }

  /// Lleva a la vista el destino del paso [i]; si no existe, salta al siguiente
  /// (o al anterior si se va hacia atrás).
  Future<void> _goTo(int i, {required bool forward}) async {
    while (i >= 0 && i < _steps.length) {
      setState(() => _measuring = true);
      final key = _steps[i].target;
      if (key == null) {
        setState(() {
          _index = i;
          _rect = null;
          _measuring = false;
        });
        _announce();
        return;
      }
      await _reveal(key);
      if (!mounted) return;
      final rect = _rectOf(key);
      if (rect != null) {
        setState(() {
          _index = i;
          _rect = rect;
          _measuring = false;
        });
        _announce();
        return;
      }
      i += forward ? 1 : -1;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _announce() {
    final s = _steps[_index];
    SemanticsService.sendAnnouncement(View.of(context), 'Paso ${_index + 1} de ${_steps.length}. ${s.title}. ${s.body}', TextDirection.ltr);
    _nextFocus.requestFocus();
  }

  /// Desplaza la pantalla hasta que el destino esté visible. Si la lista aún no
  /// lo construyó, vuelve arriba y baja de a una pantalla hasta encontrarlo.
  Future<void> _reveal(GlobalKey key) async {
    final scroll = widget.scroll;
    final reduce = MediaQuery.of(context).disableAnimations;
    if (key.currentContext == null && scroll != null && scroll.hasClients && scroll.position.pixels > 0) {
      scroll.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
    }
    for (var tries = 0; key.currentContext == null && scroll != null && scroll.hasClients && tries < 12; tries++) {
      final p = scroll.position;
      if (p.pixels >= p.maxScrollExtent) break;
      scroll.jumpTo((p.pixels + p.viewportDimension * 0.8).clamp(0, p.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await Scrollable.ensureVisible(
      ctx,
      alignment: 0.15,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
    );
    await WidgetsBinding.instance.endOfFrame;
  }

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    final overlay = context.findRenderObject() as RenderBox?;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final r = topLeft & box.size;
    final screen = Offset.zero & (overlay?.size ?? MediaQuery.sizeOf(context));
    final visible = r.intersect(screen);
    if (visible.isEmpty || visible.width <= 0 || visible.height <= 0) return null;
    return visible;
  }

  void _next() => _index >= _steps.length - 1 ? _close() : _goTo(_index + 1, forward: true);
  void _back() => _goTo(_index - 1, forward: false);
  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final step = _steps[_index];
    final hole = _rect?.inflate(6);
    final last = _index == _steps.length - 1;

    final card = Material(
      color: AppColors.surface,
      elevation: AppElevation.lg,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s8, AppSpace.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text('Paso ${_index + 1} de ${_steps.length}',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: 'Cerrar recorrido',
                visualDensity: VisualDensity.compact,
                onPressed: _close,
                icon: Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 20),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s8),
              child: Text(step.title,
                  style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
            ),
            const SizedBox(height: AppSpace.s4),
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s8),
              child: Text(step.body,
                  style: TextStyle(fontSize: AppType.body, height: 1.4, color: AppColors.textPrimary)),
            ),
            const SizedBox(height: AppSpace.s12),
            Row(children: [
              // Puntos de progreso (decorativos: el texto ya dice el paso).
              ExcludeSemantics(
                child: Row(children: [
                  for (var i = 0; i < _steps.length; i++)
                    Container(
                      width: i == _index ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: AppSpace.s4),
                      decoration: BoxDecoration(
                        color: i == _index ? AppColors.primary : AppColors.border,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                    ),
                ]),
              ),
              const Spacer(),
              if (_index > 0)
                AppButton.tertiary(onPressed: _back, size: AppButtonSize.sm, child: const Text('Atrás'))
              else
                AppButton.tertiary(onPressed: _close, size: AppButtonSize.sm, child: const Text('Saltar')),
              const SizedBox(width: AppSpace.s4),
              Focus(
                focusNode: _nextFocus,
                child: AppButton.primary(
                    onPressed: _next, size: AppButtonSize.sm, child: Text(last ? 'Listo' : 'Siguiente')),
              ),
            ]),
          ],
        ),
      ),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _close,
        const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (_index > 0) _back();
        },
      },
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: 'Recorrido de la pantalla',
        child: Stack(children: [
          // Capa oscura con el hueco del destino. Tocar fuera no hace nada.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(painter: _HolePainter(hole, AppColors.isDark)),
            ),
          ),
          if (!_measuring)
            Positioned.fill(
              child: SafeArea(
                child: CustomSingleChildLayout(
                  delegate: _CardLayout(hole, MediaQuery.sizeOf(context).width),
                  child: card,
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _HolePainter extends CustomPainter {
  final Rect? hole;
  final bool dark;
  _HolePainter(this.hole, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = Colors.black.withValues(alpha: dark ? 0.70 : 0.55);
    final all = Path()..addRect(Offset.zero & size);
    if (hole == null) {
      canvas.drawPath(all, dim);
      return;
    }
    final rr = RRect.fromRectAndRadius(hole!, const Radius.circular(AppRadius.md));
    canvas.drawPath(Path.combine(PathOperation.difference, all, Path()..addRRect(rr)), dim);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.hole != hole || old.dark != dark;
}

/// Pone el globo debajo del destino si entra; si no, arriba; si tampoco,
/// abajo de la pantalla. Sin destino, centrado.
class _CardLayout extends SingleChildLayoutDelegate {
  final Rect? hole;
  final double screenWidth;
  _CardLayout(this.hole, this.screenWidth);

  static const _margin = 16.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) {
    final w = (c.maxWidth - _margin * 2).clamp(0.0, 380.0);
    return BoxConstraints(minWidth: w, maxWidth: w, maxHeight: c.maxHeight - _margin * 2);
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final h = hole;
    if (h == null) return Offset((size.width - child.width) / 2, (size.height - child.height) / 2);
    // Alineado con el destino, sin salirse de la pantalla.
    final x = (h.center.dx - child.width / 2).clamp(_margin, size.width - child.width - _margin);
    final below = h.bottom + 12;
    final above = h.top - 12 - child.height;
    final double y;
    if (below + child.height <= size.height - _margin) {
      y = below;
    } else if (above >= _margin) {
      y = above;
    } else {
      y = size.height - child.height - _margin;
    }
    return Offset(x.toDouble(), y);
  }

  @override
  bool shouldRelayout(_CardLayout old) => old.hole != hole || old.screenWidth != screenWidth;
}
