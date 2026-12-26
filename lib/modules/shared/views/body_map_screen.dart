import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../shared/widgets/app_button.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/body_map_widget.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/body_muscle_shapes.dart'
    show findMuscleDef, kBackMuscles, kBodyBackAsset, kBodyFrontAsset, kFrontMuscles, viewOfMuscle;

/// Pantalla interactiva del cuerpo humano.
///
/// Permite:
/// - Ver el cuerpo de frente o de espalda.
/// - Seleccionar los musculos principales tocandolos (con zoom para las
///   zonas pequenas) o desde una lista agrupada por region corporal.
/// - Revisar, enfocar y quitar las zonas marcadas.
///
/// Modo selector ([pickerMode]): se abre sin menú lateral, con las zonas de
/// [initialSelection] ya marcadas y un botón «Confirmar» que cierra la
/// pantalla devolviendo la selección (id → nombre legible). Usar [pick].
class BodyMapScreen extends StatefulWidget {
  /// Zonas marcadas al abrir (id → nombre legible).
  final Map<String, String> initialSelection;

  /// Muestra el botón de confirmar y devuelve la selección al cerrar.
  final bool pickerMode;

  const BodyMapScreen({
    super.key,
    this.initialSelection = const {},
    this.pickerMode = false,
  });

  /// Abre el mapa en modo selector. Devuelve las zonas confirmadas (id →
  /// nombre, en orden de selección) o `null` si se cerró sin confirmar.
  static Future<Map<String, String>?> pick(
    BuildContext context, {
    Map<String, String> initialSelection = const {},
  }) {
    return Navigator.of(context).push<Map<String, String>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => BodyMapScreen(
          pickerMode: true,
          initialSelection: initialSelection,
        ),
      ),
    );
  }

  @override
  State<BodyMapScreen> createState() => _BodyMapScreenState();
}

/// Mensaje breve que confirma la ultima accion sobre un musculo.
class _TapFeedback {
  final String label;
  final bool added;
  const _TapFeedback(this.label, this.added);
}

class _BodyMapScreenState extends State<BodyMapScreen> {
  BodyView _view = BodyView.front;

  /// Muestra el contorno de las zonas disponibles para tocar.
  bool _showHints = true;

  /// Musculos seleccionados: id -> nombre legible (en orden de seleccion).
  final Map<String, String> _selected = {};

  /// Ultima zona tocada (se resalta en el mapa).
  String? _focused;
  _TapFeedback? _feedback;
  int _feedbackToken = 0;

  final TransformationController _zoom = TransformationController();
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _selected.addAll(widget.initialSelection);
    _zoom.addListener(_onZoomChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ambas caras precargadas: el giro frente/espalda no muestra un hueco
    // mientras se decodifica la imagen.
    precacheImage(const AssetImage(kBodyFrontAsset), context);
    precacheImage(const AssetImage(kBodyBackAsset), context);
  }

  @override
  void dispose() {
    _zoom
      ..removeListener(_onZoomChanged)
      ..dispose();
    super.dispose();
  }

  void _onZoomChanged() {
    final zoomed = _zoom.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _isZoomed) setState(() => _isZoomed = zoomed);
  }

  void _resetZoom() => _zoom.value = Matrix4.identity();

  // ── Seleccion ───────────────────────────────────────────────────────

  void _toggle(String id, String label) {
    HapticFeedback.selectionClick();
    final added = !_selected.containsKey(id);
    setState(() {
      if (added) {
        _selected[id] = label;
      } else {
        _selected.remove(id);
      }
      _focused = id;
      _feedback = _TapFeedback(findMuscleDef(id)?.displayLabel ?? label, added);
    });

    // Oculta el aviso despues de un momento (si no hubo otro toque).
    final token = ++_feedbackToken;
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted || token != _feedbackToken) return;
      setState(() {
        _feedback = null;
        _focused = null;
      });
    });
  }

  void _setView(BodyView view) {
    if (view == _view) return;
    setState(() => _view = view);
    _resetZoom();
  }

  /// Giro tipo tarjeta: la cara que sale rota hasta 90° y la que entra
  /// aparece desde 90°, con una leve perspectiva.
  Widget _flipTransition(Widget child, Animation<double> animation) {
    final rotation = Tween<double>(begin: math.pi, end: 0).animate(animation);
    return AnimatedBuilder(
      animation: rotation,
      child: child,
      builder: (context, w) {
        final isOutgoing = w!.key != ValueKey(_view);
        // La cara que entra solo se ve en la segunda mitad del giro.
        final angle =
            isOutgoing ? rotation.value : math.min(rotation.value, math.pi / 2);
        // Pasados los 90° la cara quedaría espejada: se oculta.
        final hidden = angle >= math.pi / 2 - 0.0001;
        // Gira hacia un lado al ir a la espalda y hacia el otro al volver.
        final dir = _view == BodyView.back ? 1.0 : -1.0;
        return Opacity(
          opacity: hidden ? 0 : 1,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle * dir),
            child: w,
          ),
        );
      },
    );
  }

  void _flip() => _setView(
      _view == BodyView.front ? BodyView.back : BodyView.front);

  void _clear() {
    setState(() {
      _selected.clear();
      _focused = null;
      _feedback = null;
    });
  }

  /// Lleva el mapa a la vista donde esta la zona y la resalta.
  void _focusMuscle(String id) {
    final view = viewOfMuscle(id);
    if (view != null) _setView(view);
    setState(() => _focused = id);
    final token = ++_feedbackToken;
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted || token != _feedbackToken) return;
      setState(() => _focused = null);
    });
  }

  int _countFor(BodyView view) {
    final defs = view == BodyView.front ? kFrontMuscles : kBackMuscles;
    return defs.where((d) => _selected.containsKey(d.id)).length;
  }

  // ── Lista de musculos ───────────────────────────────────────────────

  Future<void> _openMuscleList() async {
    await showAppModal<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => _MuscleListSheet(
          initialView: _view,
          selected: _selected,
          onToggle: (def) {
            _toggle(def.id, def.label);
            setSheetState(() {});
          },
        ),
      ),
    );
  }

  // ── UI ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isFront = _view == BodyView.front;

    // AppScaffold: en escritorio el menú queda fijo, como en las demás
    // secciones (con Scaffold desaparecía al entrar aquí).
    final picker = widget.pickerMode;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return AppScaffold(
      backgroundColor: AppColors.background,
      maxContentWidth: picker ? AppContentWidth.compact : null,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(
          picker ? 'bodyMap.zonasConDolor'.tr : 'bodyMap.mapaCorporal'.tr,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'bodyMap.listaMusculos'.tr,
            onPressed: _openMuscleList,
            icon: const Icon(Symbols.format_list_bulleted_rounded),
          ),
          IconButton(
            tooltip: _showHints ? 'bodyMap.ocultarGuias'.tr : 'bodyMap.mostrarGuias'.tr,
            onPressed: () => setState(() => _showHints = !_showHints),
            icon: Icon(_showHints
                ? Symbols.visibility_rounded
                : Symbols.visibility_off_rounded),
          ),
          IconButton(
            tooltip: isFront ? 'bodyMap.verEspalda'.tr : 'bodyMap.verFrente'.tr,
            onPressed: _flip,
            icon: const Icon(Symbols.flip_camera_android_rounded),
          ),
          if (!picker) ...[
            NotificationBell(),
            const ProfileMenuButton(),
          ],
          const SizedBox(width: AppSpace.s4),
        ],
      ),
      drawer: picker
          ? null
          : const AppDrawer(activeRoute: AppDrawerRoute.mapaCorporal),
      body: SafeArea(
        child: Column(
          children: [
            // ── Selector frente / espalda ──────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s6),
              child: _ViewToggle(
                isFront: isFront,
                frontCount: _countFor(BodyView.front),
                backCount: _countFor(BodyView.back),
                onChanged: (front) =>
                    _setView(front ? BodyView.front : BodyView.back),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.s16),
              child: Text(
                'bodyMap.tocaMusculosDondeSientes'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
              ),
            ),

            // ── Cuerpo interactivo ─────────────────────────────────────
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRect(
                      child: InteractiveViewer(
                        transformationController: _zoom,
                        minScale: 1,
                        maxScale: 4,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                          // Al cambiar frente/espalda el cuerpo gira sobre su
                          // eje vertical (sin animación con «reducir
                          // movimiento»).
                          child: AnimatedSwitcher(
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 550),
                            switchInCurve: Curves.easeInOutCubic,
                            switchOutCurve: Curves.easeInOutCubic,
                            transitionBuilder: _flipTransition,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.center,
                              children: [
                                // La cara que se va no recibe toques.
                                ...previous.map((w) => IgnorePointer(child: w)),
                                if (current != null) current,
                              ],
                            ),
                            child: HumanBodyMap(
                              key: ValueKey(_view),
                              view: _view,
                              selectedMuscles: _selected.keys.toSet(),
                              onMuscleTap: (m) => _toggle(m.id, m.label),
                              showHints: _showHints,
                              focusedMuscle: _focused,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Orientacion: lado del sujeto en cada borde.
                  Positioned(
                    left: 16,
                    bottom: 12,
                    child: _SideTag(isFront ? 'Der.' : 'Izq.'),
                  ),
                  Positioned(
                    right: 16,
                    bottom: 12,
                    child: _SideTag(isFront ? 'Izq.' : 'Der.'),
                  ),

                  // Confirmacion del ultimo toque.
                  Positioned(
                    top: 8,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          child: _feedback == null
                              ? const SizedBox.shrink()
                              : _FeedbackPill(
                                  key: ValueKey(_feedbackToken),
                                  feedback: _feedback!,
                                ),
                        ),
                      ),
                    ),
                  ),

                  // Restablecer zoom.
                  if (_isZoomed)
                    Positioned(
                      right: 12,
                      top: 8,
                      child: Material(
                        color: AppColors.surface,
                        shape: const CircleBorder(),
                        elevation: AppElevation.md,
                        child: IconButton(
                          tooltip: 'bodyMap.restablecerZoom'.tr,
                          onPressed: _resetZoom,
                          icon: Icon(Symbols.zoom_out_map_rounded,
                              color: AppColors.primary),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ── Panel de zonas seleccionadas ───────────────────────────
            _SelectedPanel(
              selected: _selected,
              onRemove: (id) => setState(() => _selected.remove(id)),
              onTapChip: _focusMuscle,
              onClear: _clear,
              onOpenList: _openMuscleList,
            ),
            if (picker)
              Container(
                width: double.infinity,
                color: AppColors.surface,
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s12),
                child: SizedBox(
                  height: 48,
                  child: AppButton.primary(
                    onPressed: () => Navigator.of(context)
                        .pop<Map<String, String>>(Map.of(_selected)),
                    expand: true,
                    icon: const Icon(Symbols.check_rounded),
                    child: Text(_selected.isEmpty
                        ? 'bodyMap.confirmarSinZonas'.tr
                        : 'bodyMap.confirmarZonas'.trParams({'a': '${_selected.length}'})),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Interruptor segmentado para alternar entre frente y espalda.
class _ViewToggle extends StatelessWidget {
  final bool isFront;
  final int frontCount;
  final int backCount;
  final ValueChanged<bool> onChanged;

  const _ViewToggle({
    required this.isFront,
    required this.frontCount,
    required this.backCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      padding: const EdgeInsets.all(AppSpace.s4),
      child: Row(
        children: [
          _segment('bodyMap.frente'.tr, frontCount, isFront, () => onChanged(true)),
          _segment('bodyMap.espalda'.tr, backCount, !isFront, () => onChanged(false)),
        ],
      ),
    );
  }

  Widget _segment(String label, int count, bool active, VoidCallback onTap) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: active ? AppColors.primaryFill : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: active ? Colors.white : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: AppSpace.s6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
                    decoration: BoxDecoration(
                      color: active ? Colors.white : kMuscleSelectedColor,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: AppType.label,
                        fontWeight: FontWeight.w700,
                        color: active ? kMuscleSelectedColor : Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta pequena que indica el lado del sujeto.
class _SideTag extends StatelessWidget {
  final String text;
  const _SideTag(this.text);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: AppType.caption,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Aviso flotante con el musculo agregado o quitado.
class _FeedbackPill extends StatelessWidget {
  final _TapFeedback feedback;
  const _FeedbackPill({super.key, required this.feedback});

  @override
  Widget build(BuildContext context) {
    final color = feedback.added ? kMuscleSelectedColor : AppColors.textSecondary;
    return Container(
      constraints: const BoxConstraints(maxWidth: 300),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: color.withValues(alpha: 0.4)),
        boxShadow: AppShadow.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            feedback.added
                ? Symbols.add_circle_rounded
                : Symbols.remove_circle_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: AppSpace.s8),
          Flexible(
            child: Text(
              feedback.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: AppType.bodySm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Panel inferior con la lista de zonas marcadas.
class _SelectedPanel extends StatelessWidget {
  final Map<String, String> selected;
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onTapChip;
  final VoidCallback onClear;
  final VoidCallback onOpenList;

  const _SelectedPanel({
    required this.selected,
    required this.onRemove,
    required this.onTapChip,
    required this.onClear,
    required this.onOpenList,
  });

  Widget _zoneChip(String id, String name) {
    final isBack = viewOfMuscle(id) == BodyView.back;
    return InputChip(
      onPressed: () => onTapChip(id),
      backgroundColor: AppColors.error.withAlpha(0x1A),
      side: BorderSide(color: AppColors.error.withAlpha(0x33)),
      avatar: Icon(
        isBack ? Symbols.flip_to_back_rounded : Symbols.flip_to_front_rounded,
        size: 16,
        color: AppColors.error,
      ),
      tooltip: isBack ? 'bodyMap.vistaPosterior'.tr : 'bodyMap.vistaFrontal'.tr,
      label: Text(name),
      labelStyle: TextStyle(
        color: AppColors.error,
        fontWeight: FontWeight.w600,
      ),
      deleteIcon: const Icon(Symbols.close_rounded, size: 16),
      deleteIconColor: AppColors.error,
      onDeleted: () => onRemove(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        boxShadow: AppShadow.sm,
      ),
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
      // Altura máxima fija: con letra grande el contenido se desplaza en vez
      // de cortarse.
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Alto fijo también en el encabezado (aparezca o no «Limpiar»).
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
            children: [
              Icon(Symbols.healing_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'bodyMap.zonasConMolestia'.trParams({'a': '${selected.length}'}),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: AppType.body,
                  ),
                ),
              ),
              if (selected.isNotEmpty)
                TextButton(
                  onPressed: onClear,
                  child: Text('bodyMap.limpiar'.tr),
                ),
            ],
          ),
          ),
          // Una sola fila de alto fijo (vacía o con chips): el panel no
          // crece al agregar zonas y el cuerpo conserva su tamaño. Con varias
          // zonas, los chips se deslizan de lado.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: selected.isEmpty
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text(
                          'bodyMap.aunNoMarcasteZonas'.tr,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        const SizedBox(width: AppSpace.s8),
                        TextButton.icon(
                          onPressed: onOpenList,
                          icon: const Icon(Symbols.format_list_bulleted_rounded,
                              size: 18),
                          label: Text('bodyMap.elegirLista'.tr),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final e in selected.entries) ...[
                          _zoneChip(e.key, findMuscleDef(e.key)?.displayLabel ?? e.value),
                          const SizedBox(width: AppSpace.s8),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Hoja inferior con todos los musculos agrupados por region corporal.
class _MuscleListSheet extends StatefulWidget {
  final BodyView initialView;
  final Map<String, String> selected;
  final ValueChanged<MuscleDef> onToggle;

  const _MuscleListSheet({
    required this.initialView,
    required this.selected,
    required this.onToggle,
  });

  @override
  State<_MuscleListSheet> createState() => _MuscleListSheetState();
}

class _MuscleListSheetState extends State<_MuscleListSheet> {
  late BodyView _view = widget.initialView;
  String _query = '';

  String _normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  @override
  Widget build(BuildContext context) {
    final defs = _view == BodyView.front ? kFrontMuscles : kBackMuscles;
    final q = _normalize(_query.trim());
    final filtered =
        defs.where((d) => q.isEmpty || _normalize(d.displayLabel).contains(q) || _normalize(d.label).contains(q));

    final byGroup = <BodyGroup, List<MuscleDef>>{};
    for (final d in filtered) {
      byGroup.putIfAbsent(d.group, () => []).add(d);
    }

    return DraggableScrollableSheet(
      expand: false,
      // En el modal centrado ocupa todo el alto disponible.
      initialChildSize: 1,
      minChildSize: 1,
      maxChildSize: 1,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: AppSpace.s8),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'bodyMap.musculosPrincipales'.tr,
                      style:
                          TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('athleteAddDialogs.listo'.tr),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
              child: SegmentedButton<BodyView>(
                segments: [
                  ButtonSegment(value: BodyView.front, label: Text('bodyMap.frente'.tr)),
                  ButtonSegment(value: BodyView.back, label: Text('bodyMap.espalda'.tr)),
                ],
                selected: {_view},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _view = s.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s4),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Symbols.search_rounded),
                  hintText: 'bodyMap.buscarMusculo'.tr,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
              ),
            ),
            Expanded(
              child: byGroup.isEmpty
                  ? Center(
                      child: Text(
                        'athletes.sinResultados'.tr,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.only(bottom: AppSpace.s24),
                      children: [
                        for (final group in BodyGroup.values)
                          if (byGroup[group] != null) ...[
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s4),
                              child: Text(
                                group.label.toUpperCase(),
                                style: TextStyle(
                                  fontSize: AppType.label,
                                  letterSpacing: 0.6,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            for (final d in byGroup[group]!)
                              CheckboxListTile(
                                dense: true,
                                value: widget.selected.containsKey(d.id),
                                activeColor: kMuscleSelectedColor,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(d.displayLabel),
                                onChanged: (_) => widget.onToggle(d),
                              ),
                          ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
