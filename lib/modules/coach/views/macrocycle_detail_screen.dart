import 'package:get/get.dart';
import 'package:flutter/material.dart';
import '../../../shared/widgets/master_detail.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/macro_collab_service.dart';
import '../../../core/services/mesocycle_distribution_service.dart';
import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/macro_collab.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/throw_time.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macro_collab_widgets.dart';
import '../widgets/macrocycle_export_actions.dart';
import '../widgets/macrocycle_overview.dart';
import '../widgets/macrocycle_style.dart';
import 'macro_collab_screen.dart';
import 'mesocycle_distribution_screen.dart';
import 'micro_planner_screen.dart';
import 'throw_time_screen.dart';
import '../widgets/macro_plan_chart.dart';
import '../../../shared/widgets/date_range_pick.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/features/feature_keys.dart';
import '../../../data/providers/feature_provider.dart';

/// Detalle de un macrociclo: resumen con la línea de tiempo de etapas,
/// eventos, mesociclos, semanas y distribución del entrenamiento.
///
/// En modo edición los cambios se acumulan y al guardar se envían a la API
/// (etapas, mesociclos, semanas, eventos y datos generales); luego se
/// recarga el macrociclo tal como quedó en el servidor.
class MacrocycleDetailScreen extends StatefulWidget {
  final Macrocycle macrocycle;

  const MacrocycleDetailScreen({super.key, required this.macrocycle});

  @override
  State<MacrocycleDetailScreen> createState() => _MacrocycleDetailScreenState();
}

class _MacrocycleDetailScreenState extends State<MacrocycleDetailScreen> {
  /// Versión guardada en el servidor (base para comparar los cambios).
  late Macrocycle _original;

  /// Versión que se muestra (con los cambios en curso).
  late Macrocycle _macrocycle;

  bool _isEditing = false;
  bool _hasChanges = false;
  bool _saving = false;
  bool _refreshing = false;

  /// Porcentajes por tipo de mesociclo definidos por el entrenador.
  Map<MesocycleType, TrainingDistribution> _mesoDistributions = const {};

  /// Secciones del detalle (barra de navegación superior).
  static List<(String, IconData)> get _sectionsNav => [
        ('st.tabResumen'.tr, Symbols.dashboard_rounded),
        ('det.mapa'.tr, Symbols.view_timeline_rounded),
        ('macrocycleDetail.mesociclos'.tr, Symbols.view_week_rounded),
        ('macrocycleOverview.semanas2'.tr, Symbols.grid_view_rounded),
        ('det.distribucion'.tr, Symbols.stacked_bar_chart_rounded),
        ('macrocycleDetail.eventos'.tr, Symbols.event_rounded),
        ('macrocycleDetail.etapas'.tr, Symbols.layers_rounded),
      ];
  final _sectionKeys = List.generate(7, (_) => GlobalKey());
  final Map<int, GlobalKey> _mesoKeys = {};
  int _activeSection = 0;

  /// Los chips funcionan como pestañas: cada uno muestra solo su sección.
  void _goTo(int i) {
    if (_activeSection == i) return;
    setState(() => _activeSection = i);
  }

  /// Pestaña visible (Etapas no existe en el modelo por bloques).
  int get _tab => (_activeSection == 6 && _macrocycle.isBlockModel) ? 0 : _activeSection;

  /// Semana abierta en el editor de cargas (se resalta en el plan).
  int? _editingWeek;

  /// Toca una semana del plan: entra en edición (si no lo estaba) y abre el editor de cargas.
  /// Los cambios quedan pendientes hasta "Guardar", como el resto de la edición.
  Future<void> _editWeekFromPlan(Microcycle week, int index) async {
    if (!_canEdit) return _proposeWeek(week);
    if (!_isEditing) setState(() => _isEditing = true);
    setState(() => _editingWeek = week.number);
    await _microDialog(week, index);
    if (mounted) setState(() => _editingWeek = null);
  }

  /// Macro compartido: quién lo edita, chat y solicitudes de cambio.
  MacroCollab? _collab;

  /// Solo quien edita el macro (o un administrador) lo cambia. Mientras carga se
  /// asume que sí (la API igual lo valida).
  bool get _canEdit => _collab?.canEdit ?? true;

  Future<void> _loadCollab() async {
    final id = _original.macrocycleId;
    if (id == null || id.isEmpty) return;
    final r = await MacroCollabService.instance.get(id);
    if (!mounted || !r.ok) return;
    setState(() {
      _collab = r.data;
      if (!r.data!.canEdit) _isEditing = false;
    });
  }

  Future<void> _openCollab({int tab = 0}) async {
    final id = _original.macrocycleId;
    if (id == null || id.isEmpty) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MacroCollabScreen(macroId: id, initialTab: tab)),
    );
    if (!mounted) return;
    if (changed == true) await _refresh();
    await _loadCollab();
  }

  /// Quien no edita el macro propone cómo debería quedar la semana.
  Future<void> _proposeWeek(Microcycle week) async {
    setState(() => _editingWeek = week.number);
    final sent = await proposeWeekChange(context, _macrocycle, week, editorName: _collab?.editor?.name);
    if (!mounted) return;
    setState(() => _editingWeek = null);
    if (sent) {
      showMacroSnack(context, 'mp.solicitudEnviada'.trParams({'a': _collab?.editor?.name ?? 'det.quienEdita'.tr}), success: true);
      await _loadCollab();
    }
  }

  Future<void> _proposeGeneral() async {
    final sent = await proposeGeneralChange(context, _macrocycle, editorName: _collab?.editor?.name);
    if (!mounted) return;
    if (sent) {
      showMacroSnack(context, 'mp.solicitudEnviada'.trParams({'a': _collab?.editor?.name ?? 'det.quienEdita'.tr}), success: true);
      await _loadCollab();
    }
  }

  /// Barra fija con las secciones del detalle.
  Widget _sectionBar() {
    if (_macrocycle.isSummary) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      height: 56,
      alignment: Alignment.centerLeft,
      child: _EdgeFadeScroll(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
        child: Row(children: [
          for (var i = 0; i < _sectionsNav.length; i++)
            // En el modelo por bloques (ATR) no hay etapas.
            if (!(i == 6 && _macrocycle.isBlockModel)) ...[
            if (i > 0) const SizedBox(width: AppSpace.s6),
            ChoiceChip(
              avatar: Icon(_sectionsNav[i].$2,
                  size: 16, color: _tab == i ? AppColors.white : AppColors.primary),
              label: Text(_sectionsNav[i].$1),
              selected: _tab == i,
              showCheckmark: false,
              selectedColor: AppColors.primaryFill,
              backgroundColor: AppColors.primary10,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
              labelStyle: TextStyle(
                fontSize: AppType.label,
                fontWeight: FontWeight.w700,
                color: _tab == i ? AppColors.white : AppColors.primaryStrong,
              ),
              onSelected: (_) => _goTo(i),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _original = widget.macrocycle;
    _macrocycle = widget.macrocycle;
    _refreshing = widget.macrocycle.isSummary;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
      _loadMesoDistributions();
      _loadThrowTime();
      _loadCollab();
    });
  }

  /// Sesión de referencia y tiempo por bola del atleta (para pasar los % a minutos y lanzamientos).
  AthleteThrowTime? _throwTime;

  Future<void> _loadThrowTime() async {
    if (_macrocycle.athleteId.isEmpty) return;
    final r = await MicroPlanService.instance.throwTime(_macrocycle.athleteId);
    if (mounted && r.data != null) setState(() => _throwTime = r.data);
  }

  String? _volume(int i, double share) => MacroStyle.componentVolume(
        i,
        share,
        sessionMinutes: _throwTime?.sessionMinutes,
        secondsPerBall: _throwTime?.secondsPerBall,
      );

  Future<void> _loadMesoDistributions() async {
    final map = await MesocycleDistributionService.instance.customMap();
    if (mounted) setState(() => _mesoDistributions = map);
  }

  Future<void> _openMesoDistributions() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MesocycleDistributionScreen()),
    );
    if (!mounted) return;
    await _loadMesoDistributions();
    await _refresh();
  }

  /// Reemplaza los porcentajes de todas las semanas por los de su tipo de mesociclo.
  Future<void> _applyMesoDistributions() async {
    final id = _original.macrocycleId;
    if (id == null || id.isEmpty) return;
    if (_mesoDistributions.isEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text('macrocycleDetail.sinDistribucionDefinida'.tr),
          content: Text(
              'macrocycleDetail.aunNoHasDefinido'.tr),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('macrocycleDetail.ahoraNo'.tr)),
            AppButton.primary(onPressed: () => Navigator.of(ctx).pop(true), child: Text('macrocycleDetail.definir'.tr)),
          ],
        ),
      );
      if (go == true && mounted) await _openMesoDistributions();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.tune_rounded, color: AppColors.primary, size: 30),
        title: Text('macrocycleDetail.aplicarDistribucionPorMesociclo'.tr),
        content: Text(
          'det.aplicarDist'.trParams({'a': _original.name, 'b': _mesoDistributions.keys.map((t) => t.label).join(', ')}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.of(ctx).pop(true), child: Text('sl.aplicar'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final result = await MesocycleDistributionService.instance.applyTo(id);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.ok) await _refresh();
    if (!mounted) return;
    showMacroSnack(context, result.ok ? (result.message ?? 'macrocycleDetail.distribucionAplicada'.tr) : result.error!,
        error: !result.ok, success: result.ok);
  }

  bool get _synced => (_original.macrocycleId ?? '').isNotEmpty;

  /// Replanifica todo el macrociclo con el otro modelo (bloques ⇄ clásico).
  Future<void> _changePlanningModel() async {
    final toBlocks = !_macrocycle.isBlockModel;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(toBlocks ? Symbols.view_week_rounded : Symbols.timeline_rounded,
            color: AppColors.primary, size: 30),
        title: Text(toBlocks ? 'macrocycleDetail.replanificarPorBloques'.tr : 'macrocycleDetail.cambiarModeloClasico'.tr),
        content: Text(
          toBlocks
              ? 'macrocycleDetail.etapasMesociclosTiposSemana'.tr
              : 'macrocycleDetail.etapasMesociclosRecalculanCon'.tr,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.of(ctx).pop(true), child: Text('macrocycleDetail.replanificar'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final provider = context.read<MacrocycleProvider>();
    final error = await provider.changePlanningModel(
        _original, toBlocks ? Macrocycle.blockModel : Macrocycle.classicModel);
    if (!mounted) return;
    setState(() => _saving = false);
    if (error == null) {
      await _refresh();
      if (!mounted) return;
    }
    showMacroSnack(
      context,
      error ?? (toBlocks ? 'macrocycleDetail.macrocicloReplanificadoPorBloque'.tr : 'macrocycleDetail.macrocicloReplanificadoConModelo'.tr),
      error: error != null,
      success: error == null,
    );
  }

  /// Trae la versión más reciente del servidor (ids de semanas, cambios
  /// hechos desde otro dispositivo...).
  Future<void> _refresh() async {
    final id = _original.macrocycleId;
    if (id == null || id.isEmpty || _hasChanges) return;
    setState(() => _refreshing = true);
    final fresh = await context.read<MacrocycleProvider>().refreshOne(id);
    if (!mounted) return;
    setState(() {
      _refreshing = false;
      if (fresh != null && !_hasChanges) {
        _original = fresh;
        _macrocycle = fresh;
      }
    });
  }

  void _update(Macrocycle updated) {
    setState(() {
      _macrocycle = updated;
      _hasChanges = true;
    });
  }

  Future<bool> _save() async {
    if (_saving) return false;
    setState(() => _saving = true);
    final provider = context.read<MacrocycleProvider>();
    final error = await provider.saveChanges(_original, _macrocycle);
    if (!mounted) return false;

    final id = _original.macrocycleId;
    final fresh = provider.macrocycles.where((m) => m.macrocycleId == id).firstOrNull;
    setState(() {
      _saving = false;
      if (fresh != null) {
        _original = fresh;
        _macrocycle = fresh;
      }
      if (error == null) {
        _hasChanges = false;
        _isEditing = false;
      }
    });
    showMacroSnack(
      context,
      error ?? 'macrocycleDetail.cambiosGuardadosEstructuraRecalc'.tr,
      error: error != null,
      success: error == null,
    );
    return error == null;
  }

  void _cancelEdit() {
    setState(() {
      _macrocycle = _original;
      _isEditing = false;
      _hasChanges = false;
    });
  }

  Future<bool> _confirmLeave() async {
    if (!_hasChanges) return true;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('communityProfileEdit.cambiosSinGuardar'.tr),
        content: Text('macrocycleDetail.quieresGuardarCambiosAntes'.tr),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('discard'),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text('ps.descartar'.tr),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('communityProfileEdit.seguirEditando'.tr),
          ),
          AppButton.primary(onPressed: () => Navigator.of(ctx).pop('save'), child: Text('comun.guardar'.tr)),
        ],
      ),
    );
    if (result == 'discard') return true;
    if (result == 'save') return _save();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: AppScaffold(
        backgroundColor: AppColors.background,
        appBar: _appBar(),
        body: Column(
          children: [
            if (_saving || _refreshing)
              LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _refresh,
                // Encabezado compacto (se va al bajar), pestañas fijas debajo
                // y el contenido de la pestaña.
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (_isEditing)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AppButton.secondary(
                                onPressed: _generalDialog,
                                size: AppButtonSize.sm,
                                icon: const Icon(Symbols.edit_rounded, size: 18),
                                child: Text('macrocycleDetail.editarNombreFechasNotas'.tr)),
                          ),
                        ),
                      ),
                    if (!_macrocycle.isSummary)
                      SliverPersistentHeader(pinned: true, delegate: _PinnedBar(height: 56, child: _sectionBar())),
                    SliverPadding(
                      // Cada pestaña abre desde arriba de su contenido.
                      key: ValueKey('macro-tab-$_tab'),
                      padding: EdgeInsets.fromLTRB(
                          AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32 + MediaQuery.of(context).padding.bottom),
                      sliver: SliverList(delegate: SliverChildListDelegate(_sections())),
                    ),
                  ],
                ),
              ),
            ),
            if (_isEditing && _hasChanges) _saveBar(),
          ],
        ),
      ),
    );
  }

  /// Móvil: menos íconos en la barra (Editar pasa al menú ⋮).
  bool get _narrow => MediaQuery.sizeOf(context).width < 600;

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: AppElevation.none,
      scrolledUnderElevation: 1,
      // Junto a la lista (iPad horizontal y escritorio): ocultar o mostrar la
      // lista para ver el macrociclo a todo el ancho. Si no, volver.
      leading: MasterDetail.canCollapseMaster(context)
          ? IconButton(
              tooltip: MasterDetail.isMasterCollapsed(context) ? 'ml.mostrarLista'.tr : 'ml.ocultarLista'.tr,
              icon: Icon(
                MasterDetail.isMasterCollapsed(context)
                    ? Symbols.left_panel_open_rounded
                    : Symbols.left_panel_close_rounded,
                color: AppColors.primary,
              ),
              onPressed: () => MasterDetail.toggleMaster(context),
            )
          : IconButton(tooltip: 'bn.volver'.tr,
        icon: Icon(Symbols.arrow_back_ios_new_rounded, size: 18, color: AppColors.textSecondary),
        onPressed: () async {
          if (await _confirmLeave() && mounted) Navigator.of(context).pop();
        },
      ),
      // «Macrociclo» como etiqueta y el nombre de la temporada como título:
      // la barra queda fija al bajar y siempre se sabe qué macro se mira.
      toolbarHeight: 88,
      titleSpacing: AppSpace.s4,
      centerTitle: false,
      title: _navTitle(),
      bottom: _macrocycle.isSummary
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(3),
              child: Tooltip(
                message: '${(MacroStyle.progress(_macrocycle) * 100).round()}%',
                child: LinearProgressIndicator(
                  value: MacroStyle.progress(_macrocycle),
                  minHeight: 3,
                  color: AppColors.primaryFill,
                  backgroundColor: AppColors.primary10,
                ),
              ),
            ),
      actions: [
        if (_isEditing)
          TextButton(
            onPressed: _saving ? null : _cancelEdit,
            child: Text('comun.cancelar'.tr),
          )
        else ...[
          // Acceso rápido: compartir el Excel sin abrir el menú.
          if (!context.read<FeatureProvider>().isHidden(FeatureKeys.coachMacrocyclesExport))
            IconButton(
              icon: Icon(Symbols.ios_share_rounded, color: AppColors.primary),
              tooltip: 'macrocycleDetail.compartirExcel'.tr,
              onPressed: () => exportMacrocycleToExcel(context, _macrocycle, share: true),
            ),
          // Chat y solicitudes del macrociclo; el número son las solicitudes pendientes.
          if (_synced && _collab != null)
            IconButton(
              tooltip: 'ml.chatSolicitudes'.tr,
              onPressed: () => _openCollab(
                  tab: _collab!.canEdit && _collab!.pendingRequests > 0 ? 1 : 0),
              icon: Badge(
                isLabelVisible: _collab!.pendingRequests > 0,
                label: Text('${_collab!.pendingRequests}'),
                backgroundColor: _collab!.canEdit ? AppColors.error : AppColors.primary,
                child: Icon(Symbols.forum_rounded, color: AppColors.primary),
              ),
            ),
          if (_synced && !_macrocycle.isSummary && _canEdit && !_narrow)
            IconButton(
              icon: Icon(Symbols.edit_rounded, color: AppColors.primary),
              tooltip: 'comp.editar'.tr,
              onPressed: () => setState(() => _isEditing = true),
            ),
          PopupMenuButton<String>(
            tooltip: 'macrocycleDetail.exportarDistribucion'.tr,
            icon: Icon(Symbols.more_vert_rounded, color: AppColors.primary),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            onSelected: (v) {
              switch (v) {
                case 'meso':
                  _openMesoDistributions();
                case 'apply':
                  _applyMesoDistributions();
                case 'edit':
                  setState(() => _isEditing = true);
                case 'model':
                  _changePlanningModel();
                default:
                  exportMacrocycleToExcel(context, _macrocycle, share: v == 'share');
              }
            },
            itemBuilder: (_) => [
              if (_synced && !_macrocycle.isSummary && _canEdit && _narrow) ...[
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.edit_rounded, color: AppColors.primary),
                    title: Text('comp.editar'.tr),
                  ),
                ),
                const PopupMenuDivider(),
              ],
              if (!context.read<FeatureProvider>().isHidden(FeatureKeys.coachMacrocyclesExport)) ...[
              PopupMenuItem(
                value: 'export',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Symbols.table_view_rounded, color: AppColors.primary),
                  title: Text('teamMacrocycle.exportarExcel'.tr),
                ),
              ),
              ],
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'meso',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Symbols.tune_rounded, color: AppColors.primary),
                  title: Text('macrocycleDetail.distribucionPorMesociclo'.tr),
                ),
              ),
              if (_synced && _canEdit)
                PopupMenuItem(
                  value: 'apply',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.sync_alt_rounded, color: AppColors.primary),
                    title: Text('macrocycleDetail.aplicarMiDistribucionEste'.tr),
                  ),
                ),
              if (_synced && !_macrocycle.isSummary && _canEdit) ...[
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'model',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _macrocycle.isBlockModel ? Symbols.timeline_rounded : Symbols.view_week_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(_macrocycle.isBlockModel
                        ? 'macrocycleDetail.cambiarModeloClasico'.tr
                        : 'macrocycleDetail.replanificarPorBloquesAtr'.tr),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(width: AppSpace.s4),
      ],
    );
  }

  Widget _saveBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadow.md,
      ),
      child: Row(
        children: [
          Icon(Symbols.edit_note_rounded, color: AppColors.warning),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text('macrocycleDetail.tienesCambiosSinGuardar'.tr,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600)),
          ),
          AppButton.primary(onPressed: _saving ? null : _save, icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                  )
                : const Icon(Symbols.save_rounded, size: 18), child: Text(_saving ? 'availability.guardando'.tr : 'comun.guardar'.tr)),
        ],
      ),
    );
  }

  List<Widget> _sections() {
    final m = _macrocycle;
    if (m.isSummary) {
      // Llegó solo el resumen desde la lista: se espera el detalle completo.
      return [
        if (_refreshing)
          Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpace.s24),
              child: Column(children: [
                CircularProgressIndicator(color: AppColors.primary),
                SizedBox(height: AppSpace.s12),
                Text('macrocycleDetail.cargandoSemanasMesociclos'.tr),
              ]),
            ),
          )
        else
          _notice(
            Symbols.cloud_off_rounded,
            AppColors.warning,
            'macrocycleDetail.noPudoCargarDetalle'.tr,
          ),
      ];
    }
    final events = [...m.events]..sort((a, b) => a.startDate.compareTo(b.startDate));
    final tab = _tab;
    return [
      if (!_synced) ...[
        _notice(
          Symbols.cloud_off_rounded,
          AppColors.warning,
          'macrocycleDetail.esteMacrocicloSoloEsta'.tr,
        ),
        const SizedBox(height: AppSpace.s12),
      ],
      if (_isEditing) ...[
        _notice(
          Symbols.touch_app_rounded,
          AppColors.primary,
          'macrocycleDetail.tocaEtapaEventoMesociclo'.tr,
        ),
        const SizedBox(height: AppSpace.s12),
      ],

      // ── Resumen: encabezado, colaboración, indicadores y notas ──
      if (tab == 0) ...[
        if (_synced && _collab != null)
          MacroCollabCard(
            collab: _collab!,
            onOpenChat: () => _openCollab(),
            onOpenRequests: () => _openCollab(tab: 1),
            onPropose: _proposeGeneral,
            showActions: false,
          ),
        // Sin título «Resumen»: ya lo dice la pestaña elegida.
        SizedBox(key: _sectionKeys[0]),
        MacroOverview(macrocycle: m),
        if ((m.notes ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.s16),
          MacroSectionTitle(title: 'tmx.notas'.tr, icon: Symbols.notes_rounded),
          MacroCard(child: Text(m.notes!.trim(), style: AppTextStyles.bodyMedium)),
        ],
      ],

      // ── Mapa de la temporada ──
      if (tab == 1) ...[
        // Plan anual como el Excel: tocar una semana abre el editor de sus cargas.
        // La ayuda va dentro del mapa, en la línea del zoom.
        MacroPlanChart(
          key: _sectionKeys[1],
          caption: (_synced && !_macrocycle.isSummary)
              ? (_canEdit
                  ? 'macrocycleDetail.planAnualPorSemana'.tr
                  : 'macrocycleDetail.planAnualPorSemana2'.tr)
              : 'macrocycleDetail.planAnualPorSemana3'.tr,
          macrocycle: m,
          highlightedWeek: _editingWeek,
          onWeekTap: (_synced && !_macrocycle.isSummary) ? _editWeekFromPlan : null,
        ),
      ],

      // ── Mesociclos ──
      if (tab == 2) ...[
        MacroSectionTitle(
          key: _sectionKeys[2],
          asTabIntro: true,
          title: 'macrocycleDetail.mesociclos'.tr,
          icon: Symbols.view_week_rounded,
          subtitle: 'macrocycleDetail.bloques4SemanasSu'.trParams({'a': '${m.mesocycles.length}'}),
          trailing: _isEditing
              ? null
              : TextButton.icon(
                  onPressed: _openMesoDistributions,
                  icon: const Icon(Symbols.tune_rounded, size: 18),
                  label: Text('macrocycleDetail.porcentajes'.tr),
                ),
        ),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 760 ? 2 : 1;
          const gap = 12.0;
          final w = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            children: [
              for (final e in m.mesocycles.asMap().entries)
                SizedBox(
                  key: _mesoKeys.putIfAbsent(e.key, () => GlobalKey()),
                  width: w,
                  child: _mesoCard(e.value, e.key),
                ),
            ],
          );
        }),
      ],

      // ── Semanas (microciclos) ──
      if (tab == 3) ...[
        MacroSectionTitle(
          key: _sectionKeys[3],
          asTabIntro: true,
          title: 'macrocycleDetail.semanasMicrociclos'.tr,
          icon: Symbols.grid_view_rounded,
          subtitle: _isEditing ? 'macrocycleDetail.tocaTipoSemanaPara'.tr : 'macrocycleDetail.tipoCadaSemanaSus'.tr,
        ),
        // Cada semana ya muestra su tipo; la lista de tipos solo al editar.
        if (_isEditing) ...[
          _microLegend(),
          const SizedBox(height: AppSpace.s8),
        ],
        _microTable(),
      ],

      // ── Distribución del entrenamiento ──
      if (tab == 4) ...[
        MacroSectionTitle(
          key: _sectionKeys[4],
          asTabIntro: true,
          title: 'macrocycleDetail.distribucionEntrenamiento'.tr,
          icon: Symbols.stacked_bar_chart_rounded,
          subtitle: 'macrocycleDetail.porcentajeCadaComponentePor'.tr,
        ),
        _distribution(),
      ],

      // ── Eventos ──
      if (tab == 5) ...[
        MacroSectionTitle(
          key: _sectionKeys[5],
          asTabIntro: true,
          title: 'macrocycleDetail.eventos'.tr,
          icon: Symbols.event_rounded,
          subtitle: events.isEmpty
              ? 'macrocycleDetail.competenciasConcentracionesEvalu'.tr
              : 'macrocycleDetail.eventosTemporada'.trParams({'a': '${events.length}'}),
          trailing: _isEditing
              ? TextButton.icon(
                  onPressed: () => _eventDialog(),
                  icon: const Icon(Symbols.add_rounded, size: 18),
                  label: Text('eq.agregar'.tr),
                )
              : null,
        ),
        if (events.isEmpty)
          _empty('macrocycleDetail.sinEventosRegistrados'.tr)
        else
          ...events.map(_eventCard),
      ],

      // ── Etapas (solo modelo clásico: el modelo por bloques ATR no tiene etapas) ──
      if (tab == 6 && !m.isBlockModel) ...[
        MacroSectionTitle(
          key: _sectionKeys[6],
          asTabIntro: true,
          title: 'macrocycleDetail.etapas'.tr,
          icon: Symbols.layers_rounded,
          subtitle: 'macrocycleDetail.etapasTemporada'.trParams({'a': '${m.periods.length}'}),
        ),
        ...m.periods.asMap().entries.map((e) => _periodCard(e.value, e.key)),
      ],

    ];
  }

  // ══════════════════════════════════════════════════════════════════
  // ENCABEZADO
  // ══════════════════════════════════════════════════════════════════

  /// Título de la barra: etiqueta «Macrociclo» (o «Editando») con el estado,
  /// el nombre y una línea con atleta, fechas, semana y avance.
  Widget _navTitle() {
    final m = _macrocycle;
    final status = MacroStyle.status(m);
    final week = MacroStyle.currentWeek(m);
    final meta = [
      m.athleteName.isEmpty ? 'macrocycleList.sinAtleta'.tr : m.athleteName,
      // En móvil, sin fechas ni porcentaje (el avance es la línea de abajo).
      if (!_narrow) MacroStyle.range(m.startDate, m.endDate),
      if (week != null) 'macrocycleDetail.semana'.trParams({'a': '$week', 'b': '${m.weekCount}'}),
      if (!_narrow) '${(MacroStyle.progress(m) * 100).round()}%',
    ].join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        MacroTag(
          label: _isEditing ? 'macrocycleDetail.editandoMacrociclo'.tr : 'tablero.macrociclo'.tr,
          color: _isEditing ? AppColors.warning : AppColors.primary,
          icon: _isEditing ? Symbols.edit_rounded : Symbols.calendar_month_rounded,
        ),
        const SizedBox(width: AppSpace.s6),
        MacroStatusTag(status),
      ]),
      const SizedBox(height: AppSpace.s8),
      Text(m.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.textStrong, height: 1.2)),
      const SizedBox(height: AppSpace.s4),
      Text(meta,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.3)),
    ]);
  }

  Widget _notice(IconData icon, Color color, String text) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: AppType.label, color: color, fontWeight: FontWeight.w600, height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.s20),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(message,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
    );
  }

  Widget _editHint() => Padding(
        padding: EdgeInsets.only(left: AppSpace.s6),
        child: Icon(Symbols.edit_rounded, size: 16, color: AppColors.iconMuted),
      );

  // ══════════════════════════════════════════════════════════════════
  // ETAPAS
  // ══════════════════════════════════════════════════════════════════

  Widget _periodCard(MacrocyclePeriod period, int index) {
    final color = MacroStyle.period(period.type);
    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      onTap: _isEditing ? () => _periodDialog(period, index) : null,
      child: Row(
        children: [
          Container(
            width: 6,
            height: 44,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(period.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                const SizedBox(height: AppSpace.s2),
                Text(MacroStyle.range(period.startDate, period.endDate),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ],
            ),
          ),
          MacroTag(label: 'macrocycleDetail.sem'.trParams({'a': '${period.weeks}'}), color: color),
          if (_isEditing) _editHint(),
        ],
      ),
    );
  }

  void _periodDialog(MacrocyclePeriod period, int index) {
    var selected = period.type;
    final nameCtrl = TextEditingController(text: period.name);
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text('macrocycleDetail.editarEtapa'.tr),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('macrocycleDetail.semanas'.trParams({'a': '${MacroStyle.range(period.startDate, period.endDate)}', 'b': '${period.weeks}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s16),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: 'macrocycleDetail.nombreEtapa'.tr),
                ),
                const SizedBox(height: AppSpace.s16),
                Text('tmx.tipo'.tr, style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: AppSpace.s8),
                Wrap(
                  spacing: AppSpace.s8,
                  runSpacing: AppSpace.s8,
                  children: PeriodType.values.map((t) {
                    final c = MacroStyle.period(t);
                    final sel = t == selected;
                    return ChoiceChip(
                      label: Text(t.label),
                      selected: sel,
                      showCheckmark: false,
                      selectedColor: c,
                      backgroundColor: c.withValues(alpha: 0.08),
                      labelStyle: TextStyle(
                          color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: AppType.label),
                      side: BorderSide(color: c.withValues(alpha: 0.5)),
                      onSelected: (_) => setD(() {
                        if (nameCtrl.text.trim() == selected.label) nameCtrl.text = t.label;
                        selected = t;
                      }),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () {
                final name = nameCtrl.text.trim().isEmpty ? selected.label : nameCtrl.text.trim();
                final periods = List<MacrocyclePeriod>.from(_macrocycle.periods);
                periods[index] = period.copyWith(type: selected, name: name);
                // Las semanas muestran el nombre de su etapa.
                final micros = _macrocycle.microcycles
                    .map((mi) => mi.periodName == period.name ? mi.copyWith(periodName: name) : mi)
                    .toList();
                _update(_macrocycle.copyWith(periods: periods, microcycles: micros));
                Navigator.of(ctx).pop();
              }, child: Text('sl.aplicar'.tr)),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // EVENTOS
  // ══════════════════════════════════════════════════════════════════

  Widget _eventCard(MacrocycleEvent event) {
    final color = MacroStyle.event(event.type);
    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s6, AppSpace.s12),
      onTap: _isEditing ? () => _eventDialog(event: event) : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(MacroStyle.eventIcon(event.type), color: color, size: 22),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  MacroTag(label: event.type.label, color: color),
                  if (event.level != null) ...[
                    const SizedBox(width: AppSpace.s6),
                    EventLevelTag(event.level),
                  ],
                  if (event.teamEventId != null) ...[
                    const SizedBox(width: AppSpace.s6),
                    Tooltip(
                      message: 'macrocycleDetail.vieneMacrocicloGeneralEquipo'.tr,
                      child: Icon(Symbols.account_tree_rounded, size: 16, color: AppColors.primary),
                    ),
                  ],
                  if ((event.location ?? '').isNotEmpty) ...[
                    const SizedBox(width: AppSpace.s8),
                    Icon(Symbols.location_on_rounded, size: 13, color: AppColors.iconMuted),
                    Flexible(
                      child: Text(' ${event.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                    ),
                  ],
                ]),
                const SizedBox(height: AppSpace.s4),
                Text(event.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.body)),
                Text(
                  '${MacroStyle.range(event.startDate, event.endDate)} · ${event.durationDays} ${event.durationDays == 1 ? 'día' : 'días'}',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (_isEditing)
            IconButton(
              onPressed: () => _deleteEvent(event),
              icon: Icon(Symbols.delete_outline_rounded, color: AppColors.error, size: 20),
              tooltip: 'macrocycleDetail.eliminarEvento'.tr,
            ),
        ],
      ),
    );
  }

  void _deleteEvent(MacrocycleEvent event) {
    _update(_macrocycle.copyWith(
      events: _macrocycle.events.where((e) => e.id != event.id).toList(),
    ));
  }

  void _eventDialog({MacrocycleEvent? event}) {
    final nameCtrl = TextEditingController(text: event?.name ?? '');
    final locationCtrl = TextEditingController(text: event?.location ?? '');
    final notesCtrl = TextEditingController(text: event?.notes ?? '');
    DateTime? start = event?.startDate;
    DateTime? end = event?.endDate;
    var type = event?.type ?? EventType.competencia;
    EventLevel? level = event?.level;
    String? error;
    final isNew = event == null;
    final first = _macrocycle.startDate;
    final last = _macrocycle.endDate;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text(isNew ? 'macrocycleDetail.agregarEvento'.tr : 'teamMacrocycle.editarEvento'.tr),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpace.s6,
                  runSpacing: AppSpace.s6,
                  children: EventType.values.map((t) {
                    final c = MacroStyle.event(t);
                    final sel = t == type;
                    return ChoiceChip(
                      avatar: Icon(MacroStyle.eventIcon(t), size: 16, color: sel ? AppColors.white : c),
                      label: Text(t.label),
                      selected: sel,
                      showCheckmark: false,
                      selectedColor: c,
                      backgroundColor: c.withValues(alpha: 0.08),
                      labelStyle: TextStyle(
                          color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: AppType.label),
                      side: BorderSide(color: c.withValues(alpha: 0.4)),
                      onSelected: (_) => setD(() => type = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpace.s12),
                EventLevelPicker(value: level, onChanged: (v) => setD(() => level = v)),
                const SizedBox(height: AppSpace.s12),
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                      labelText: 'teamMacrocycle.nombreEvento'.tr, hintText: 'teamMacrocycle.ejCampeonatoNacional'.tr),
                ),
                const SizedBox(height: AppSpace.s8),
                TextField(
                  controller: locationCtrl,
                  decoration: InputDecoration(labelText: 'macrocycleDetail.lugarOpcional'.tr, hintText: 'macrocycleDetail.ejBogota'.tr),
                ),
                const SizedBox(height: AppSpace.s8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: 'comp.notas'.tr),
                ),
                const SizedBox(height: AppSpace.s12),
                Row(children: [
                  Expanded(
                    child: _dateButton('tmx.inicio'.tr, start, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: first,
                        lastDate: last,
                        helpText: 'teamMacrocycle.fechasEvento'.tr,
                      );
                      if (range != null) {
                        setD(() {
                          start = range.start;
                          end = range.end;
                        });
                      }
                    }),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: _dateButton('tmx.fin'.tr, end, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: first,
                        lastDate: last,
                        helpText: 'teamMacrocycle.fechasEvento'.tr,
                      );
                      if (range != null) {
                        setD(() {
                          start = range.start;
                          end = range.end;
                        });
                      }
                    }),
                  ),
                ]),
                if (error != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text(error!, style: TextStyle(color: AppColors.error, fontSize: AppType.label)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () {
                if (nameCtrl.text.trim().isEmpty || start == null || end == null) {
                  setD(() => error = 'macrocycleDetail.completaNombreFechasEvento'.tr);
                  return;
                }
                final updated = MacrocycleEvent(
                  id: event?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                  macrocycleEventId: event?.macrocycleEventId,
                  teamEventId: event?.teamEventId,
                  macrocycleId: event?.macrocycleId,
                  name: nameCtrl.text.trim(),
                  type: type,
                  level: level,
                  startDate: start!,
                  endDate: end!,
                  location: locationCtrl.text.trim().isEmpty ? null : locationCtrl.text.trim(),
                  notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                );
                final events = List<MacrocycleEvent>.from(_macrocycle.events);
                final i = events.indexWhere((e) => e.id == event?.id);
                if (i >= 0) {
                  events[i] = updated;
                } else {
                  events.add(updated);
                }
                _update(_macrocycle.copyWith(events: events));
                Navigator.of(ctx).pop();
              }, child: Text(isNew ? 'eq.agregar'.tr : 'sl.aplicar'.tr)),
          ],
        ),
      ),
    );
  }

  Widget _dateButton(String label, DateTime? date, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: date != null ? AppColors.primary : AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s2),
          Text(
            date != null ? MacroStyle.dateYear(date) : 'macrocycleDetail.seleccionar'.tr,
            style: TextStyle(
              fontSize: AppType.bodySm,
              fontWeight: date != null ? FontWeight.w600 : FontWeight.w400,
              color: date != null ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ]),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // DATOS GENERALES
  // ══════════════════════════════════════════════════════════════════

  void _generalDialog() {
    final nameCtrl = TextEditingController(text: _macrocycle.name);
    final notesCtrl = TextEditingController(text: _macrocycle.notes ?? '');
    var start = _macrocycle.startDate;
    var end = _macrocycle.endDate;
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text('macrocycleDetail.datosMacrociclo'.tr),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'comp.nombre'.tr)),
                const SizedBox(height: AppSpace.s12),
                Row(children: [
                  Expanded(
                    child: _dateButton('tmx.inicio'.tr, start, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: DateTime(start.year - 2),
                        lastDate: DateTime(end.year + 3, 12, 31),
                        helpText: 'teamMacrocycle.inicioFinMacrociclo'.tr,
                      );
                      if (range != null) {
                        setD(() {
                          start = range.start;
                          end = range.end;
                        });
                      }
                    }),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: _dateButton('tmx.fin'.tr, end, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: DateTime(start.year - 2),
                        lastDate: DateTime(end.year + 3, 12, 31),
                        helpText: 'teamMacrocycle.inicioFinMacrociclo'.tr,
                      );
                      if (range != null) {
                        setD(() {
                          start = range.start;
                          end = range.end;
                        });
                      }
                    }),
                  ),
                ]),
                const SizedBox(height: AppSpace.s8),
                Text(
                  'macrocycleDetail.fechaInicioAjustaLunes'.tr,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpace.s12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: 'comp.notas'.tr),
                ),
                if (error != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text(error!, style: TextStyle(color: AppColors.error, fontSize: AppType.label)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  setD(() => error = 'macrocycleDetail.nombreEsRequerido'.tr);
                  return;
                }
                if (!end.isAfter(start)) {
                  setD(() => error = 'macrocycleDetail.fechaFinDebeSer'.tr);
                  return;
                }
                _update(_macrocycle.copyWith(
                  name: nameCtrl.text.trim(),
                  startDate: start,
                  endDate: end,
                  notes: notesCtrl.text.trim(),
                ));
                Navigator.of(ctx).pop();
              }, child: Text('sl.aplicar'.tr)),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // MESOCICLOS
  // ══════════════════════════════════════════════════════════════════

  Widget _mesoCard(Mesocycle meso, int index) {
    final color = MacroStyle.meso(meso.type);
    final today = DateTime.now();
    final current = !DateTime(today.year, today.month, today.day).isBefore(meso.startDate) &&
        !DateTime(today.year, today.month, today.day).isAfter(meso.endDate);
    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      padding: const EdgeInsets.all(AppSpace.s12),
      accent: color,
      onTap: _isEditing ? () => _mesoDialog(meso, index) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            alignment: Alignment.center,
            child: Text('M${meso.number}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.bodySm, color: color)),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meso.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.body)),
                const SizedBox(height: AppSpace.s2),
                Text('macrocycleDetail.semanas'.trParams({'a': '${MacroStyle.range(meso.startDate, meso.endDate)}', 'b': '${meso.weeks}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s6),
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
                  MacroTag(label: meso.type.label, color: color),
                  if (current)
                    MacroTag(label: 'ic.enCurso'.tr, color: AppColors.inProgress, icon: Symbols.play_arrow_rounded),
                  if (_mesoDistributions.containsKey(meso.type))
                    MacroTag(
                        label: 'macrocycleDetail.tuDistribucion'.tr, color: AppColors.primary, icon: Symbols.tune_rounded),
                ]),
                const SizedBox(height: AppSpace.s8),
                MesoWeekStrip(macrocycle: _macrocycle, meso: meso),
                const SizedBox(height: AppSpace.s8),
                _mesoDistributionBar(meso),
                if ((meso.objective ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Symbols.flag_rounded, size: 14, color: AppColors.iconMuted),
                      const SizedBox(width: AppSpace.s4),
                      Expanded(
                        child: Text(meso.objective!,
                            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (_isEditing) _editHint(),
        ],
      ),
    );
  }

  /// Promedio de los porcentajes de las semanas del mesociclo.
  static List<double> mesoAverage(Macrocycle m, Mesocycle meso) {
    final weeks = m.microcycles.where((mi) =>
        mi.mesocycleName == meso.name ||
        (!mi.startDate.isBefore(meso.startDate) && !mi.startDate.isAfter(meso.endDate)));
    final list = weeks.toList();
    final avg = List<double>.filled(6, 0);
    if (list.isEmpty) return avg;
    for (final mi in list) {
      final v = MacroStyle.distributionValues(mi.trainingDistribution);
      for (var i = 0; i < 6; i++) {
        avg[i] += v[i] / list.length;
      }
    }
    return avg;
  }

  Widget _mesoDistributionBar(Mesocycle meso) {
    final avg = mesoAverage(_macrocycle, meso);
    if (avg.every((v) => v == 0)) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              for (var i = 0; i < 6; i++)
                if (avg[i] > 0)
                  Expanded(
                    flex: (avg[i] * 100).round().clamp(1, 100),
                    child: Container(
                      margin: EdgeInsets.only(left: i == 0 ? 0 : 1),
                      color: MacroStyle.distribution[i].$2,
                    ),
                  ),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.s4),
        Text(
          [
            for (var i = 0; i < 6; i++)
              if (avg[i] > 0) '${_short[i]} ${(avg[i] * 100).round()}%',
          ].join(' · '),
          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  static List<String> get _short => ['det.fg'.tr, 'det.fe'.tr, 'det.tec'.tr, 'det.tac'.tr, 'det.teo'.tr, 'det.psi'.tr];

  void _mesoDialog(Mesocycle meso, int index) {
    var selected = meso.type;
    final nameCtrl = TextEditingController(text: meso.name);
    final objectiveCtrl = TextEditingController(text: meso.objective ?? '');
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text('macrocycleDetail.editar'.trParams({'a': '${meso.name}'})),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('macrocycleDetail.semanas'.trParams({'a': '${MacroStyle.range(meso.startDate, meso.endDate)}', 'b': '${meso.weeks}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s12),
                TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'comp.nombre'.tr)),
                const SizedBox(height: AppSpace.s12),
                Text('tmx.tipo'.tr, style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: AppSpace.s8),
                Wrap(
                  spacing: AppSpace.s6,
                  runSpacing: AppSpace.s6,
                  children: MesocycleType.values.map((t) {
                    final c = MacroStyle.meso(t);
                    final sel = t == selected;
                    return ChoiceChip(
                      label: Text(t.label),
                      selected: sel,
                      showCheckmark: false,
                      selectedColor: c,
                      backgroundColor: c.withValues(alpha: 0.08),
                      labelStyle: TextStyle(
                          color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: AppType.label),
                      side: BorderSide(color: c.withValues(alpha: 0.4)),
                      onSelected: (_) => setD(() => selected = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpace.s12),
                TextField(
                  controller: objectiveCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: 'macrocycleDetail.objetivo'.tr),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () {
                final name = nameCtrl.text.trim().isEmpty ? meso.name : nameCtrl.text.trim();
                final mesocycles = List<Mesocycle>.from(_macrocycle.mesocycles);
                mesocycles[index] = meso.copyWith(
                  name: name,
                  type: selected,
                  objective: objectiveCtrl.text.trim(),
                );
                final micros = _macrocycle.microcycles
                    .map((mi) => mi.mesocycleName == meso.name ? mi.copyWith(mesocycleName: name) : mi)
                    .toList();
                _update(_macrocycle.copyWith(mesocycles: mesocycles, microcycles: micros));
                Navigator.of(ctx).pop();
              }, child: Text('sl.aplicar'.tr)),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // SEMANAS (MICROCICLOS)
  // ══════════════════════════════════════════════════════════════════

  Widget _microLegend() {
    final used = <MicrocycleType>{for (final mi in _macrocycle.microcycles) mi.type};
    final types = _isEditing ? MicrocycleType.values : MicrocycleType.values.where(used.contains);
    return Wrap(
      spacing: AppSpace.s6,
      runSpacing: AppSpace.s6,
      children: [
        for (final t in types) MacroTag(label: t.label, color: MacroStyle.micro(t)),
      ],
    );
  }

  /// Semanas agrupadas por mesociclo: cada semana en una fila con su tipo,
  /// la distribución en una barra y las acciones. La semana actual resalta y
  /// las pasadas quedan atenuadas. En pantallas angostas la fila se apila.
  Widget _microTable() {
    final micros = _macrocycle.microcycles;
    if (micros.isEmpty) return _empty('macrocycleDetail.sinSemanasCalculadas'.tr);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
    bool isCurrent(Microcycle mi) => !today.isBefore(day(mi.startDate)) && !today.isAfter(day(mi.endDate));
    bool isPast(Microcycle mi) => today.isAfter(day(mi.endDate));

    // Grupos consecutivos por mesociclo (en el orden de las semanas).
    final groups = <(String?, List<(int, Microcycle)>)>[];
    for (final e in micros.asMap().entries) {
      final name = e.value.mesocycleName;
      if (groups.isEmpty || groups.last.$1 != name) groups.add((name, []));
      groups.last.$2.add((e.key, e.value));
    }

    return LayoutBuilder(builder: (context, c) {
      final narrow = c.maxWidth < 640;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final g in groups) ...[
          _weekGroupHeader(g.$1, g.$2.first.$2, g.$2.last.$2, g.$2.length),
          MacroCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (k, (i, mi)) in g.$2.indexed) ...[
                if (k > 0) Divider(height: 1, color: AppColors.border),
                _weekRow(mi, i, current: isCurrent(mi), past: isPast(mi), narrow: narrow),
              ],
            ]),
          ),
          const SizedBox(height: AppSpace.s16),
        ],
      ]);
    });
  }

  Widget _weekGroupHeader(String? name, Microcycle first, Microcycle last, int count) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: name ?? 'macrocycleDetail.mesociclo'.tr,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textStrong),
              ),
              TextSpan(
                text: '  ·  ${first.periodName != null ? '${first.periodName} · ' : ''}'
                    '${MacroStyle.range(first.startDate, last.endDate)}',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
        ),
        Text(count == 1 ? 'ml.n1Semana'.tr : 'ml.nSemanas'.trParams({'a': '$count'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      ]),
    );
  }

  Widget _weekRow(Microcycle mi, int index, {required bool current, required bool past, required bool narrow}) {
    final color = MacroStyle.micro(mi.type);
    final fg = AppColors.onTint(color, 0.12);

    // Número de semana; la actual en color.
    final number = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: current ? AppColors.primaryFill : AppColors.primary10,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text('${mi.number}',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: AppType.bodySm,
            color: current ? AppColors.white : AppColors.primaryStrong,
          )),
    );

    final type = Semantics(
      button: _isEditing,
      label: _isEditing ? 'macrocycleDetail.tocaTipoSemanaPara'.tr : null,
      child: InkWell(
        onTap: _isEditing ? () => _microDialog(mi, index) : null,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: _isEditing ? Border.all(color: color.withValues(alpha: 0.6)) : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(mi.type.label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: fg)),
            if (_isEditing) ...[
              const SizedBox(width: AppSpace.s4),
              Icon(Symbols.edit_rounded, size: 11, color: fg),
            ],
          ]),
        ),
      ),
    );

    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(MacroStyle.range(mi.startDate, mi.endDate),
            style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
        if (current) MacroTag(label: 'tablero.hoy'.tr, color: AppColors.primaryStrong),
        type,
        if (mi.hasPeakPerformance)
          MacroTag(icon: Symbols.trending_up_rounded, label: 'macrocycleDetail.pico'.tr, color: AppColors.chart4),
      ]),
      const SizedBox(height: AppSpace.s8),
      _weekDistributionBar(mi),
    ]);

    final Widget actions = mi.microcycleId == null
        ? Tooltip(
            message: 'macrocycleDetail.disponibleGuardarMacrociclo'.tr,
            child: Icon(Symbols.hourglass_empty_rounded, size: 18, color: AppColors.iconMuted),
          )
        : Wrap(spacing: AppSpace.s4, children: [
            TextButton.icon(
              icon: const Icon(Symbols.fitness_center_rounded, size: 16),
              label: Text('ml.sesiones'.tr),
              onPressed: _isEditing
                  ? null
                  : () => Navigator.of(context).pushNamed(AppRoutes.trainingSessions, arguments: mi),
            ),
            TextButton.icon(
              icon: const Icon(Symbols.edit_calendar_rounded, size: 16),
              label: Text('ml.planificar'.tr),
              onPressed: _isEditing
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => MicroPlannerScreen(
                          microcycleId: mi.microcycleId!,
                          title: 'macrocycleDetail.semana2'.trParams({'a': '${mi.number}'}),
                        ),
                      )),
            ),
          ]);

    final row = Container(
      color: current ? AppColors.secondary20 : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      child: narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                number,
                const SizedBox(width: AppSpace.s12),
                Expanded(child: info),
              ]),
              Padding(padding: const EdgeInsets.only(left: 40), child: actions),
            ])
          : Row(children: [
              number,
              const SizedBox(width: AppSpace.s12),
              Expanded(child: info),
              const SizedBox(width: AppSpace.s12),
              actions,
            ]),
    );
    // Semanas pasadas, atenuadas (siguen accesibles).
    return past && !current ? Opacity(opacity: 0.6, child: row) : row;
  }

  /// Distribución de la semana en una barra, con el detalle al pasar el cursor.
  Widget _weekDistributionBar(Microcycle mi) {
    final values = MacroStyle.distributionValues(mi.trainingDistribution);
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return const SizedBox.shrink();
    final parts = MacroStyle.distribution;
    return Tooltip(
      message: [
        for (var i = 0; i < parts.length; i++)
          if (values[i] > 0) '${parts[i].$1}: ${(values[i] * 100).round()} %',
      ].join('\n'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: SizedBox(
            height: 8,
            child: Row(children: [
              for (var i = 0; i < parts.length; i++)
                if (values[i] > 0) Expanded(
                    flex: (values[i] * 1000).round().clamp(1, 100000),
                    child: ColoredBox(color: parts[i].$2, child: const SizedBox.expand())),
            ]),
          ),
        ),
      ),
    );
  }

  /// Editor de cargas de una semana (compartido con la creación del macrociclo).
  Future<void> _microDialog(Microcycle micro, int index) async {
    final edited = await showWeekLoadsDialog(context, micro);
    if (edited == null || !mounted) return;
    final micros = List<Microcycle>.from(_macrocycle.microcycles);
    micros[index] = edited;
    _update(_macrocycle.copyWith(microcycles: micros));
  }

  // ══════════════════════════════════════════════════════════════════
  // DISTRIBUCIÓN
  // ══════════════════════════════════════════════════════════════════

  Widget _distribution() {
    final micros = _macrocycle.microcycles;
    if (micros.isEmpty) return _empty('macrocycleDetail.sinSemanasParaMostrar'.tr);

    // Promedio de la temporada por componente.
    final averages = List<double>.filled(6, 0);
    for (final mi in micros) {
      final values = MacroStyle.distributionValues(mi.trainingDistribution);
      for (var i = 0; i < 6; i++) {
        averages[i] += values[i] / micros.length;
      }
    }

    final tt = _throwTime;
    return MacroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cómo se leen los volúmenes: minutos o lanzamientos.
          Container(
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Symbols.info_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  tt == null
                      ? 'macrocycleDetail.fisicaGeneralTeoricaPsicologica'.tr
                      : tt.secondsPerBall == null
                          ? 'macrocycleDetail.sesionMinFisicaGeneral'.trParams({'a': '${tt.sessionMinutes}'})
                          : 'macrocycleDetail.porSesionMinS'.trParams({'a': '${tt.sessionMinutes}', 'b': '${tt.secondsPerBall!.toStringAsFixed(1)}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.primary, height: 1.35),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ThrowTimeScreen(
                        athleteId: _macrocycle.athleteId, athleteName: _macrocycle.athleteName),
                  ));
                  _loadThrowTime();
                },
                child: const Text('VPM'),
              ),
            ]),
          ),
          const SizedBox(height: AppSpace.s12),
          Text('macrocycleDetail.promedioTemporada'.tr,
              style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
                  decoration: BoxDecoration(
                    color: MacroStyle.distribution[i].$2.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: MacroStyle.distribution[i].$2,
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s6),
                    Text('${MacroStyle.distribution[i].$1} ',
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
                    Text('${(averages[i] * 100).round()}%',
                        style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold)),
                    if (_volume(i, averages[i]) != null)
                      Text(' · ${_volume(i, averages[i])}',
                          style: TextStyle(
                              fontSize: AppType.label,
                              fontWeight: FontWeight.w600,
                              color: MacroStyle.distribution[i].$2)),
                  ]),
                ),
            ],
          ),
          const Divider(height: 26),
          Text('macrocycleDetail.porSemana'.tr, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.s8),
          for (final mi in micros)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s6),
              child: Row(children: [
                SizedBox(
                  width: 36,
                  child: Text('S${mi.number}',
                      style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600)),
                ),
                Expanded(
                  child: Tooltip(
                    message: [
                      for (var i = 0; i < 6; i++)
                        '${MacroStyle.distribution[i].$1}: ${(MacroStyle.distributionValues(mi.trainingDistribution)[i] * 100).round()}%'
                        '${_volume(i, MacroStyle.distributionValues(mi.trainingDistribution)[i]) == null ? '' : ' · ${_volume(i, MacroStyle.distributionValues(mi.trainingDistribution)[i])}'}',
                    ].join('\n'),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      child: SizedBox(
                        height: 16,
                        child: Row(children: [
                          for (var i = 0; i < 6; i++)
                            if (MacroStyle.distributionValues(mi.trainingDistribution)[i] > 0)
                              Expanded(
                                flex: (MacroStyle.distributionValues(mi.trainingDistribution)[i] * 100).round().clamp(1, 100),
                                child: Container(
                                  margin: EdgeInsets.only(left: i == 0 ? 0 : 1),
                                  color: MacroStyle.distribution[i].$2,
                                ),
                              ),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                SizedBox(
                  width: 92,
                  child: Text(mi.type.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.onTint(MacroStyle.micro(mi.type), 0.2), fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}


/// Fila deslizable que se desvanece en el borde donde queda contenido
/// oculto, para que se note que hay más pestañas.
class _EdgeFadeScroll extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _EdgeFadeScroll({required this.child, required this.padding});

  @override
  State<_EdgeFadeScroll> createState() => _EdgeFadeScrollState();
}

class _EdgeFadeScrollState extends State<_EdgeFadeScroll> {
  final _ctrl = ScrollController();
  bool _left = false, _right = false;

  void _update() {
    if (!_ctrl.hasClients) return;
    final p = _ctrl.position;
    final l = p.pixels > 1, r = p.pixels < p.maxScrollExtent - 1;
    if (l != _left || r != _right) setState(() { _left = l; _right = r; });
  }

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _update());
        return false;
      },
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => LinearGradient(
          colors: [
            _left ? Colors.transparent : Colors.black,
            Colors.black,
            Colors.black,
            _right ? Colors.transparent : Colors.black,
          ],
          stops: [0, r.width == 0 ? 0 : 40 / r.width, r.width == 0 ? 1 : 1 - 40 / r.width, 1],
        ).createShader(r),
        child: SingleChildScrollView(
          controller: _ctrl,
          scrollDirection: Axis.horizontal,
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );
  }
}


/// Barra fija bajo el encabezado (las pestañas quedan arriba al bajar).
class _PinnedBar extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  _PinnedBar({required this.height, required this.child});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox(height: height, child: child);

  @override
  bool shouldRebuild(_PinnedBar old) => true;
}
