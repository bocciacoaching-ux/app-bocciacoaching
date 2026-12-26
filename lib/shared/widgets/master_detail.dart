import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

// ═══════════════════════════════════════════════════════════════════════
// LISTA + DETALLE
// ═══════════════════════════════════════════════════════════════════════

/// Lista y detalle en la misma pantalla cuando hay espacio (tablet horizontal
/// y escritorio); en el celular el detalle se abre como siempre, encima.
///
/// - Sin nada seleccionado la lista ocupa todo el ancho (p. ej. la tabla de
///   atletas). Al abrir un elemento la lista se angosta a la izquierda y el
///   detalle aparece a la derecha, sin cambiar de pantalla.
/// - El detalle vive en su propio navegador: lo que se abra desde él
///   (subpantallas con `Navigator.push`) también queda en el panel derecho.
///   Las rutas con nombre (`pushNamed`) se abren a pantalla completa.
/// - "Atrás" (flecha del detalle o botón del sistema) cierra primero el
///   detalle y deja la lista sola.
///
/// Las pantallas de lista abren el detalle con:
/// ```dart
/// MasterDetail.open(context, (_) => DetalleScreen(id: id), key: id);
/// ```
/// y resaltan el elemento abierto con `MasterDetail.selectedKey(context)`.
class MasterDetailLayout extends StatefulWidget {
  final Widget master;

  /// Opcional: para abrir el detalle o saber cuál está abierto desde el
  /// `State` de la pantalla (cuyo `context` queda por encima del layout).
  final MasterDetailController? controller;

  /// Ancho disponible desde el que se muestran lado a lado.
  final double breakpoint;

  /// Ancho de la lista cuando hay un detalle abierto.
  final double masterWidth;

  /// Con un detalle abierto, la lista se puede ocultar para que el detalle use
  /// todo el ancho (el detalle pone el botón con [MasterDetail.toggleMaster]).
  final bool collapsible;

  const MasterDetailLayout({
    super.key,
    required this.master,
    this.breakpoint = 980,
    this.masterWidth = 380,
    this.controller,
    this.collapsible = false,
  });

  @override
  State<MasterDetailLayout> createState() => _MasterDetailLayoutState();
}

class _MasterDetailLayoutState extends State<MasterDetailLayout> {
  final _navKey = GlobalKey<NavigatorState>();
  late final _observer = _PaneObserver(_onPaneChanged);
  late final ValueNotifier<Object?> _selected = widget.controller?.selected ?? ValueNotifier<Object?>(null);

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  /// Hay un detalle abierto en el panel (la pila tiene más que el vacío).
  bool _hasDetail = false;
  bool _split = false;

  /// Lista oculta (solo si [MasterDetailLayout.collapsible]). Se mantiene al
  /// abrir otro elemento.
  bool _collapsed = false;

  void _toggleCollapsed() => setState(() => _collapsed = !_collapsed);

  /// Estados con detalle abierto: el "atrás" del menú los consulta primero.
  static final Set<_MasterDetailLayoutState> _open = {};

  @override
  void dispose() {
    _open.remove(this);
    MasterDetail.openDetails.value = _open.length;
    if (widget.controller?._state == this) widget.controller!._state = null;
    if (widget.controller == null) _selected.dispose();
    super.dispose();
  }

  void _onPaneChanged() {
    final nav = _navKey.currentState;
    final has = nav != null && nav.canPop();
    if (!has) _selected.value = null;
    if (has == _hasDetail) return;
    // El observador avisa durante la navegación: se actualiza después del frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _hasDetail = has);
      has ? _open.add(this) : _open.remove(this);
      MasterDetail.openDetails.value = _open.length;
    });
  }

  Future<T?> _openDetail<T>(WidgetBuilder builder, Object? key) {
    final nav = _navKey.currentState;
    if (!_split || nav == null) {
      return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: builder));
    }
    _selected.value = key;
    // Se abre el panel antes de empujar, así el detalle nunca se arma en 0 px.
    if (!_hasDetail) {
      setState(() => _hasDetail = true);
      _open.add(this);
      MasterDetail.openDetails.value = _open.length;
    }
    // Un solo detalle a la vez: se reemplaza lo que hubiera abierto.
    return nav.pushAndRemoveUntil<T>(
      PageRouteBuilder<T>(
        pageBuilder: (ctx, _, __) => builder(ctx),
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
      ),
      (r) => r.isFirst,
    );
  }

  void _closeDetail() => _navKey.currentState?.popUntil((r) => r.isFirst);

  /// Ancho real del layout (lo mide el delegado al acomodar; ver [_SplitDelegate]).
  double? _width;

  void _onMeasured(double w) {
    if (_width != null && (w - _width!).abs() < 0.5) return;
    _width = w;
    // Se mide durante el layout: el cambio se aplica después del frame, nunca dentro
    // de un LayoutBuilder (un Navigator anidado no puede activarse durante el layout).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = _width ?? mq.size.width;
    _split = width >= widget.breakpoint;
    final showPane = _split && _hasDetail;
    final collapsed = showPane && widget.collapsible && _collapsed;
    final shownMaster = collapsed ? 0.0 : widget.masterWidth;

    return _MasterDetailScope(
      state: this,
      selected: _selected,
      split: _split,
      collapsible: showPane && widget.collapsible,
      collapsed: collapsed,
      child: PopScope(
        canPop: !showPane,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _navKey.currentState?.maybePop();
        },
        // Al ocultar o mostrar la lista, su ancho se anima y el panel la acompaña.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: shownMaster),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, mw, _) {
          final paneWidth = showPane ? (width - mw).clamp(1.0, double.infinity) : 1.0;
          // Recorta la lista mientras sale hacia la izquierda (no pisa el menú).
          return ClipRect(child: CustomMultiChildLayout(
          delegate: _SplitDelegate(
            masterWidth: showPane ? mw : null,
            fullMasterWidth: widget.masterWidth,
            onMeasured: _onMeasured,
          ),
          children: [
            LayoutId(
              id: _Slot.master,
              child: showPane
                  // La lista se adapta a su ancho real (no al de la pantalla).
                  ? MediaQuery(
                      data: mq.copyWith(size: Size(widget.masterWidth, mq.size.height)),
                      // Oculta: fuera de la vista y sin foco ni lector de pantalla.
                      child: ExcludeFocus(
                        excluding: collapsed,
                        child: ExcludeSemantics(excluding: collapsed, child: widget.master),
                      ),
                    )
                  : widget.master,
            ),
            // El navegador del panel siempre existe (para poder abrir el primer
            // detalle); sin detalle mide 0 px.
            LayoutId(
              id: _Slot.pane,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: showPane ? Border(left: BorderSide(color: AppColors.border)) : null,
                ),
                child: ClipRect(
                  child: MediaQuery(
                    data: mq.copyWith(size: Size(paneWidth, mq.size.height)),
                    child: HeroControllerScope.none(
                      child: Navigator(
                        key: _navKey,
                        observers: [_observer],
                        onGenerateInitialRoutes: (_, __) => [
                          PageRouteBuilder<void>(
                            pageBuilder: (_, __, ___) => ColoredBox(color: AppColors.background),
                            transitionDuration: Duration.zero,
                          ),
                        ],
                        // Rutas con nombre: a pantalla completa en el navegador principal.
                        onGenerateRoute: (settings) => _RootRedirectRoute(settings),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ));
          },
        ),
      ),
    );
  }
}

enum _Slot { master, pane }

/// Acomoda lista y panel sin construir widgets durante el layout: con detalle,
/// lista de [masterWidth] y panel con el resto; sin detalle, lista a todo el ancho.
class _SplitDelegate extends MultiChildLayoutDelegate {
  final double? masterWidth;

  /// Ancho de la lista abierta: mientras se oculta, conserva ese ancho y se
  /// corre hacia la izquierda (así su contenido no se aprieta).
  final double fullMasterWidth;
  final void Function(double width) onMeasured;

  _SplitDelegate({required this.masterWidth, required this.fullMasterWidth, required this.onMeasured});

  @override
  void performLayout(Size size) {
    onMeasured(size.width);
    final mw = masterWidth == null ? size.width : masterWidth!.clamp(0.0, size.width);
    final lw = masterWidth == null ? mw : fullMasterWidth.clamp(0.0, size.width);
    layoutChild(_Slot.master, BoxConstraints.tight(Size(lw, size.height)));
    positionChild(_Slot.master, Offset(mw - lw, 0));
    layoutChild(_Slot.pane, BoxConstraints.tight(Size(size.width - mw, size.height)));
    positionChild(_Slot.pane, Offset(mw, 0));
  }

  @override
  bool shouldRelayout(_SplitDelegate old) =>
      old.masterWidth != masterWidth || old.fullMasterWidth != fullMasterWidth;
}

/// Controla una [MasterDetailLayout] desde fuera (el `State` de la pantalla).
class MasterDetailController {
  _MasterDetailLayoutState? _state;

  /// Elemento abierto en el panel (null si no hay). Escúchalo para resaltar.
  final ValueNotifier<Object?> selected = ValueNotifier<Object?>(null);

  /// Abre [builder] en el panel derecho (pantalla grande) o encima (celular).
  Future<T?> open<T>(BuildContext context, WidgetBuilder builder, {Object? key}) {
    final s = _state;
    if (s == null || !s.mounted) {
      return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: builder));
    }
    return s._openDetail<T>(builder, key);
  }

  void close() => _state?._closeDetail();

  /// Hay lista y detalle lado a lado y [key] está abierto.
  bool isSelected(Object? key) => key != null && (_state?._split ?? false) && selected.value == key;

  void dispose() => selected.dispose();
}

/// Acceso a la lista + detalle desde las pantallas de lista y de detalle.
abstract final class MasterDetail {
  /// Abre [builder] en el panel derecho (pantalla grande) o encima (celular).
  /// [key] identifica el elemento para resaltarlo en la lista.
  static Future<T?> open<T>(BuildContext context, WidgetBuilder builder, {Object? key}) {
    final scope = context.getInheritedWidgetOfExactType<_MasterDetailScope>();
    if (scope == null) {
      return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: builder));
    }
    return scope.state._openDetail<T>(builder, key);
  }

  /// Cierra el detalle (vuelve a la lista sola).
  static void close(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MasterDetailScope>()?.state._closeDetail();

  /// Elemento abierto en el panel (null si no hay o si es celular). Reconstruye al cambiar.
  static Object? selectedKey(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_MasterDetailScope>();
    if (scope == null || !scope.split) return null;
    return scope.selected.value;
  }

  /// La lista del lado se puede ocultar (hay detalle abierto lado a lado y
  /// la pantalla lo permite).
  static bool canCollapseMaster(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MasterDetailScope>()?.collapsible ?? false;

  /// La lista del lado está oculta.
  static bool isMasterCollapsed(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MasterDetailScope>()?.collapsed ?? false;

  /// Oculta o muestra la lista del lado.
  static void toggleMaster(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MasterDetailScope>()?.state._toggleCollapsed();

  /// Hay lista y detalle lado a lado.
  static bool isSplit(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MasterDetailScope>()?.split ?? false;

  /// Cuántos detalles hay abiertos en paneles: sirve para ocultar el botón
  /// flotante de la lista mientras el detalle ocupa la derecha.
  static final ValueNotifier<int> openDetails = ValueNotifier<int>(0);

  /// Hay un detalle abierto en alguna lista + detalle (su "atrás" lo cierra primero).
  static bool get hasOpenDetail => _MasterDetailLayoutState._open.isNotEmpty;
}

class _MasterDetailScope extends InheritedNotifier<ValueNotifier<Object?>> {
  final _MasterDetailLayoutState state;
  final ValueNotifier<Object?> selected;
  final bool split;
  final bool collapsible;
  final bool collapsed;

  const _MasterDetailScope({
    required this.state,
    required this.selected,
    required this.split,
    required this.collapsible,
    required this.collapsed,
    required super.child,
  }) : super(notifier: selected);

  @override
  bool updateShouldNotify(_MasterDetailScope oldWidget) =>
      oldWidget.split != split ||
      oldWidget.collapsible != collapsible ||
      oldWidget.collapsed != collapsed ||
      super.updateShouldNotify(oldWidget);
}

class _PaneObserver extends NavigatorObserver {
  final VoidCallback onChange;
  _PaneObserver(this.onChange);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => onChange();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => onChange();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => onChange();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => onChange();
}

/// `pushNamed` dentro del panel: abre la ruta en el navegador principal y,
/// cuando se cierra, devuelve su resultado a quien la abrió.
class _RootRedirectRoute extends PageRouteBuilder<Object?> {
  _RootRedirectRoute(RouteSettings settings)
      : super(
          settings: settings,
          opaque: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, __, ___) => _RootRedirect(settings: settings),
        );
}

class _RootRedirect extends StatefulWidget {
  final RouteSettings settings;
  const _RootRedirect({required this.settings});

  @override
  State<_RootRedirect> createState() => _RootRedirectState();
}

class _RootRedirectState extends State<_RootRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final pane = Navigator.of(context);
      final result = await Navigator.of(context, rootNavigator: true)
          .pushNamed(widget.settings.name ?? '/', arguments: widget.settings.arguments);
      if (mounted && pane.canPop()) pane.pop(result);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// ═══════════════════════════════════════════════════════════════════════
// VENTANA FLOTANTE EN PANTALLAS GRANDES
// ═══════════════════════════════════════════════════════════════════════

/// Abre una pantalla secundaria (ajustes, formularios cortos): en tablet y
/// escritorio como ventana flotante sobre la pantalla actual; en el celular
/// como pantalla completa. La pantalla no cambia: su `Navigator.pop(valor)`
/// cierra la ventana y devuelve el valor igual que antes.
Future<T?> openAdaptive<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double maxWidth = 720,
  double breakpoint = 840,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < breakpoint) {
    return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: builder));
  }
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      final height = (size.height - 56).clamp(360.0, 900.0);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s32, vertical: AppSpace.s24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: SizedBox(
          width: maxWidth,
          height: height,
          child: MediaQuery(
            // La pantalla se diseña para el ancho de la ventana, no el de la pantalla.
            data: MediaQuery.of(ctx).copyWith(size: Size(maxWidth, height)),
            child: Builder(builder: builder),
          ),
        ),
      );
    },
  );
}
