import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/providers/feature_provider.dart';
import '../../data/providers/onboarding_provider.dart';
import '../../data/providers/session_provider.dart';
import 'app_button.dart';

/// Un paso del recorrido: resalta [target] (si es null, el globo va centrado)
/// y explica qué es y dónde está.
class TourStep {
  final GlobalKey? target;
  final String title;
  final String body;

  /// Ícono grande arriba del título; para los pasos sin destino (bienvenida
  /// y cierre).
  final IconData? icon;

  /// Otras partes que se resaltan junto con [target] (un solo recuadro que
  /// las abarca), para explicar en un paso dos bloques vecinos.
  final List<GlobalKey> also;

  /// Funcionalidad del plan que muestra el paso (ver `FeatureKeys`). Si está
  /// apagada, el paso no aparece y los demás se renumeran.
  final String? feature;
  const TourStep({this.target, required this.title, required this.body, this.icon, this.also = const [], this.feature});
}

/// Recorrido corto por una pantalla («dónde está cada cosa»).
///
/// - [FeatureTour.maybeStart]: la primera vez que el usuario entra.
/// - [FeatureTour.start]: siempre (botón «?» de la barra).
///
/// Se recuerda por [id] y por usuario en el dispositivo (en una tablet
/// compartida, cada persona ve sus recorridos).
abstract final class FeatureTour {
  static String _prefKey(BuildContext context, String id) {
    String user = '';
    try {
      user = Provider.of<SessionProvider>(context, listen: false).session?.userId ?? '';
    } catch (_) {}
    return 'feature_tour_seen_v2_${user}_$id';
  }

  static bool _running = false;

  /// La bienvenida (carrusel) todavía no se vio o se está por abrir: el
  /// recorrido espera para no quedar debajo de ella.
  static bool _introPending(BuildContext context) {
    try {
      final user = context.read<SessionProvider>().session?.userId;
      if (user == null) return false;
      final onboarding = context.read<OnboardingProvider>();
      return onboarding.userId != user || !onboarding.introSeen;
    } catch (_) {
      return false;
    }
  }

  /// Quita los pasos de funcionalidades apagadas para este usuario.
  static List<TourStep> _enabled(BuildContext context, List<TourStep> steps) {
    FeatureProvider? features;
    try {
      features = context.read<FeatureProvider>();
    } catch (_) {}
    if (features == null) return steps;
    return [for (final s in steps) if (s.feature == null || features.isEnabled(s.feature!)) s];
  }

  /// Lo muestra solo si el usuario todavía no lo vio.
  static Future<void> maybeStart(
    BuildContext context, {
    required String id,
    required List<TourStep> steps,
    ScrollController? scroll,
  }) async {
    if (_running) return;
    try {
      final key = _prefKey(context, id);
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) ?? false) return;
    } catch (_) {
      return;
    }
    if (!context.mounted || _running || _introPending(context)) return;
    await start(context, id: id, steps: steps, scroll: scroll);
  }

  /// Lo muestra siempre y lo marca como visto al terminar o saltar.
  static Future<void> start(
    BuildContext context, {
    required String id,
    required List<TourStep> steps,
    ScrollController? scroll,
  }) async {
    steps = _enabled(context, steps);
    if (_running || steps.isEmpty) return;
    _running = true;
    final key = _prefKey(context, id);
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
        await prefs.setBool(key, true);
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
        tooltip: 'tour.ver'.tr,
        onPressed: onPressed,
        icon: Icon(Symbols.help_rounded, color: AppColors.primary),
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
    _attempt(0);
  }

  /// Deja que la pantalla termine de dibujarse antes de medir. Si hay otra
  /// pantalla encima (p. ej. el cuestionario de bienestar), espera a que se
  /// cierre.
  void _attempt(int tries) {
    Future.delayed(Duration(milliseconds: tries == 0 ? 600 : 1000), () {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      final covered = (route != null && !route.isCurrent) ||
          FeatureTour._running ||
          FeatureTour._introPending(context);
      if (covered) {
        if (tries < 300) _attempt(tries + 1);
        return;
      }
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
  Size? _size;
  final _nextFocus = FocusNode();

  /// Pasos que se muestran: los que tienen su parte en pantalla (se buscan al
  /// empezar), para que «Paso X de Y» y los puntos cuenten solo esos.
  late final List<TourStep> _steps = [...widget.steps];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  /// Quita los pasos cuya parte no existe (p. ej. «Entrenando ahora» cuando
  /// nadie entrena, o una funcionalidad que no está en esta versión). Si la
  /// pantalla tiene lista con desplazamiento, la recorre para encontrarlas y
  /// vuelve arriba.
  Future<void> _prepare() async {
    final scroll = widget.scroll;
    final start = scroll != null && scroll.hasClients ? scroll.position.pixels : 0.0;
    bool built(TourStep s) => s.target == null || s.target!.currentContext != null;
    if (!_steps.every(built) && scroll != null && scroll.hasClients) {
      scroll.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
      final found = <TourStep>{for (final s in _steps) if (built(s)) s};
      for (var tries = 0; found.length < _steps.length && tries < 30 && mounted && scroll.hasClients; tries++) {
        final p = scroll.position;
        if (p.pixels >= p.maxScrollExtent) break;
        scroll.jumpTo((p.pixels + p.viewportDimension * 0.8).clamp(0, p.maxScrollExtent));
        await WidgetsBinding.instance.endOfFrame;
        found.addAll(_steps.where(built));
      }
      if (!mounted) return;
      _steps.retainWhere(found.contains);
      if (scroll.hasClients) scroll.jumpTo(start.clamp(0, scroll.position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    } else {
      _steps.retainWhere(built);
    }
    if (!mounted) return;
    if (_steps.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    _goTo(0, forward: true);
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
      final rect = _rectOf(key, _steps[i].also);
      if (rect != null) {
        setState(() {
          _index = i;
          _rect = rect;
          _measuring = false;
        });
        _announce();
        return;
      }
      // La parte dejó de estar (p. ej. terminó la sesión en vivo): se quita el
      // paso para que la numeración siga siendo correcta.
      setState(() => _steps.removeAt(i));
      if (!forward) i -= 1;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _announce() {
    final s = _steps[_index];
    SemanticsService.sendAnnouncement(View.of(context), '${'tour.paso'.trParams({'n': '${_index + 1}', 'total': '${_steps.length}'})}. ${s.title}. ${s.body}', TextDirection.ltr);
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

  /// Recuadro de [key] y de las partes de [also] que estén en pantalla.
  Rect? _rectOf(GlobalKey key, [List<GlobalKey> also = const []]) {
    var r = _rectOne(key);
    if (r == null) return null;
    for (final k in also) {
      final o = _rectOne(k);
      if (o != null) r = r!.expandToInclude(o);
    }
    return r;
  }

  Rect? _rectOne(GlobalKey key) {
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Giro del iPad o cambio de tamaño de la ventana: se vuelve a medir.
    final size = MediaQuery.sizeOf(context);
    if (_size != null && _size != size && !_measuring) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goTo(_index, forward: true);
      });
    }
    _size = size;
  }

  void _next() => _index >= _steps.length - 1 ? _close() : _goTo(_index + 1, forward: true);
  void _back() => _goTo(_index - 1, forward: false);
  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    if (_steps.isEmpty) return const SizedBox.shrink();
    if (_index >= _steps.length) _index = _steps.length - 1;
    final step = _steps[_index];
    final mq = MediaQuery.of(context);
    final last = _index == _steps.length - 1;
    // Destinos más altos que media pantalla: se resalta la parte de arriba
    // para que el globo entre debajo sin taparlo.
    var hole = _rect?.inflate(6);
    final maxHole = mq.size.height * 0.5;
    if (hole != null && hole.height > maxHole) {
      hole = Rect.fromLTWH(hole.left, hole.top, hole.width, maxHole);
    }

    final card = Material(
      color: AppColors.surface,
      elevation: AppElevation.lg,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      // Con letra grande el globo puede no entrar: se desplaza.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s8, AppSpace.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text('tour.paso'.trParams({'n': '${_index + 1}', 'total': '${_steps.length}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: 'tour.cerrar'.tr,
                visualDensity: VisualDensity.compact,
                onPressed: _close,
                icon: Icon(Symbols.close_rounded, color: AppColors.textSecondary, size: 20),
              ),
            ]),
            if (step.icon != null && _rect == null) ...[
              ExcludeSemantics(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Icon(step.icon, color: AppColors.primary, size: 26),
                ),
              ),
              const SizedBox(height: AppSpace.s12),
            ],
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
              // Con muchos pasos se achican para dejar lugar a los botones.
              Flexible(
                child: ExcludeSemantics(
                child: Wrap(runSpacing: AppSpace.s4, children: [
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
              ),
              const SizedBox(width: AppSpace.s8),
              if (_index > 0)
                AppButton.tertiary(onPressed: _back, size: AppButtonSize.sm, child: Text('tour.atras'.tr))
              else
                AppButton.tertiary(onPressed: _close, size: AppButtonSize.sm, child: Text('tour.saltar'.tr)),
              const SizedBox(width: AppSpace.s4),
              // Botón principal con el foco, para avanzar con Enter o con el
              // lector de pantalla sin buscarlo.
              FilledButton(
                focusNode: _nextFocus,
                onPressed: _next,
                style: AppButton.styleFor(AppButtonVariant.primary, size: AppButtonSize.sm),
                child: Text(last ? 'tour.listo'.tr : 'tour.siguiente'.tr),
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
        label: 'tour.semantica'.tr,
        child: Stack(children: [
          // Capa oscura con el hueco del destino. Tocar fuera no hace nada.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(painter: _HolePainter(hole, AppColors.isDark)),
            ),
          ),
          // El hueco se mide en coordenadas de toda la pantalla; el globo se
          // mantiene dentro del área segura (muesca, barra de inicio).
          if (!_measuring)
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _CardLayout(hole, mq.padding),
                child: card,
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
  final EdgeInsets safe;
  _CardLayout(this.hole, this.safe);

  static const _margin = 16.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) {
    final w = (c.maxWidth - safe.horizontal - _margin * 2).clamp(0.0, 400.0);
    return BoxConstraints(minWidth: w, maxWidth: w, maxHeight: (c.maxHeight - safe.vertical - _margin * 2).clamp(0.0, double.infinity));
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final top = safe.top + _margin;
    final bottom = size.height - safe.bottom - _margin;
    final left = safe.left + _margin;
    final right = size.width - safe.right - _margin;
    final h = hole;
    if (h == null) {
      return Offset((left + right - child.width) / 2, ((top + bottom - child.height) / 2).clamp(top, bottom));
    }
    // Alineado con el destino, sin salirse de la pantalla.
    final x = (h.center.dx - child.width / 2).clamp(left, (right - child.width).clamp(left, right));
    final below = h.bottom + 12;
    final above = h.top - 12 - child.height;
    final double y;
    if (below + child.height <= bottom) {
      y = below;
    } else if (above >= top) {
      y = above;
    } else {
      y = (bottom - child.height).clamp(top, bottom);
    }
    return Offset(x.toDouble(), y);
  }

  @override
  bool shouldRelayout(_CardLayout old) => old.hole != hole || old.safe != safe;
}
