import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/mesocycle_distribution_service.dart';
import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/throw_time.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_export_actions.dart';
import '../widgets/macrocycle_overview.dart';
import '../widgets/macrocycle_style.dart';
import 'mesocycle_distribution_screen.dart';
import 'micro_planner_screen.dart';
import 'throw_time_screen.dart';
import '../../../shared/widgets/date_range_pick.dart';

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
  static const _sectionsNav = [
    ('Resumen', Icons.dashboard_outlined),
    ('Mapa', Icons.view_timeline_outlined),
    ('Mesociclos', Icons.view_week_outlined),
    ('Semanas', Icons.grid_view_rounded),
    ('Distribución', Icons.stacked_bar_chart_rounded),
    ('Eventos', Icons.event_outlined),
    ('Etapas', Icons.layers_outlined),
  ];
  final _sectionKeys = List.generate(7, (_) => GlobalKey());
  final Map<int, GlobalKey> _mesoKeys = {};
  int _activeSection = 0;

  void _goTo(int i) {
    setState(() => _activeSection = i);
    final ctx = _sectionKeys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  void _goToMeso(Mesocycle meso) {
    final i = _macrocycle.mesocycles.indexOf(meso);
    if (_isEditing && i >= 0) {
      _mesoDialog(meso, i);
      return;
    }
    final ctx = _mesoKeys[i]?.currentContext;
    if (ctx != null) {
      setState(() => _activeSection = 2);
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic, alignment: 0.1);
    }
  }

  /// Barra fija con las secciones del detalle.
  Widget _sectionBar() {
    if (_macrocycle.isSummary) return const SizedBox.shrink();
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.neutral8)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          for (var i = 0; i < _sectionsNav.length; i++)
            // En el modelo por bloques (ATR) no hay etapas.
            if (!(i == 6 && _macrocycle.isBlockModel)) ...[
            if (i > 0) const SizedBox(width: 6),
            ChoiceChip(
              avatar: Icon(_sectionsNav[i].$2,
                  size: 16, color: _activeSection == i ? AppColors.white : AppColors.primary),
              label: Text(_sectionsNav[i].$1),
              selected: _activeSection == i,
              showCheckmark: false,
              selectedColor: AppColors.primary,
              backgroundColor: AppColors.primary10,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _activeSection == i ? AppColors.white : AppColors.headerGradientTop,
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Sin distribución definida'),
          content: const Text(
              'Aún no has definido los porcentajes por tipo de mesociclo. ¿Quieres definirlos ahora?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Ahora no')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Definir'),
            ),
          ],
        ),
      );
      if (go == true && mounted) await _openMesoDistributions();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: const Icon(Icons.tune_rounded, color: AppColors.primary, size: 30),
        title: const Text('Aplicar distribución por mesociclo'),
        content: Text(
          'Las semanas de "${_original.name}" tomarán los porcentajes que definiste para su tipo de mesociclo '
          '(${_mesoDistributions.keys.map((t) => t.label).join(', ')}). '
          'Se reemplazan los porcentajes actuales de esas semanas.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Aplicar'),
          ),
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
    showMacroSnack(context, result.ok ? (result.message ?? 'Distribución aplicada') : result.error!,
        error: !result.ok, success: result.ok);
  }

  bool get _synced => (_original.macrocycleId ?? '').isNotEmpty;

  /// Replanifica todo el macrociclo con el otro modelo (bloques ⇄ clásico).
  Future<void> _changePlanningModel() async {
    final toBlocks = !_macrocycle.isBlockModel;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: Icon(toBlocks ? Icons.view_week_rounded : Icons.timeline_rounded,
            color: AppColors.primary, size: 30),
        title: Text(toBlocks ? 'Replanificar por bloques' : 'Cambiar a modelo clásico'),
        content: Text(
          toBlocks
              ? 'Las etapas, mesociclos y tipos de semana se recalculan con bloques de '
                  'Acumulación, Transformación y Realización orientados a cada competencia. '
                  'Las sesiones ya programadas se conservan.'
              : 'Las etapas y mesociclos se recalculan con el modelo clásico '
                  '(preparatorio, competitivo y transición). Las sesiones ya programadas se conservan.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Replanificar'),
          ),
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
      error ?? (toBlocks ? 'Macrociclo replanificado por bloques' : 'Macrociclo replanificado con el modelo clásico'),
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
      error ?? 'Cambios guardados. La estructura se recalculó con los eventos.',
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Cambios sin guardar'),
        content: const Text('¿Quieres guardar los cambios antes de salir?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('discard'),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Descartar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Guardar'),
          ),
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
            _sectionBar(),
            if (_saving || _refreshing)
              const LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
            Expanded(
              child: ResponsiveUtils.constrainedContainer(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                        16, 16, 16, 32 + MediaQuery.of(context).padding.bottom),
                    children: _sections(),
                  ),
                ),
              ),
            ),
            if (_isEditing && _hasChanges) _saveBar(),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: AppColors.white,
      elevation: 0,
      scrolledUnderElevation: 1,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.neutral3),
        onPressed: () async {
          if (await _confirmLeave() && mounted) Navigator.of(context).pop();
        },
      ),
      title: Text(
        _isEditing ? 'Editando macrociclo' : 'Macrociclo',
        style: AppTextStyles.titleLarge.copyWith(fontSize: 18),
      ),
      centerTitle: true,
      actions: [
        if (_isEditing)
          TextButton(
            onPressed: _saving ? null : _cancelEdit,
            child: const Text('Cancelar'),
          )
        else ...[
          if (_synced && !_macrocycle.isSummary)
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
              tooltip: 'Editar',
              onPressed: () => setState(() => _isEditing = true),
            ),
          PopupMenuButton<String>(
            tooltip: 'Exportar y distribución',
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.primary),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (v) {
              switch (v) {
                case 'meso':
                  _openMesoDistributions();
                case 'apply':
                  _applyMesoDistributions();
                case 'model':
                  _changePlanningModel();
                default:
                  exportMacrocycleToExcel(context, _macrocycle, share: v == 'share');
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'export',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.table_view_outlined, color: AppColors.success),
                  title: Text('Exportar a Excel'),
                ),
              ),
              const PopupMenuItem(
                value: 'share',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.share_outlined),
                  title: Text('Compartir Excel'),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'meso',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.tune_rounded, color: AppColors.primary),
                  title: Text('Distribución por mesociclo'),
                ),
              ),
              if (_synced)
                const PopupMenuItem(
                  value: 'apply',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.sync_alt_rounded, color: AppColors.primary),
                    title: Text('Aplicar mi distribución a este macrociclo'),
                  ),
                ),
              if (_synced && !_macrocycle.isSummary) ...[
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: 'model',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _macrocycle.isBlockModel ? Icons.timeline_rounded : Icons.view_week_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(_macrocycle.isBlockModel
                        ? 'Cambiar a modelo clásico'
                        : 'Replanificar por bloques (ATR)'),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _saveBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.08), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: Row(
        children: [
          const Icon(Icons.edit_note_rounded, color: AppColors.warning),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Tienes cambios sin guardar',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(_saving ? 'Guardando…' : 'Guardar'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _sections() {
    final m = _macrocycle;
    if (m.isSummary) {
      // Llegó solo el resumen desde la lista: se espera el detalle completo.
      return [
        _header(),
        const SizedBox(height: 24),
        if (_refreshing)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(children: [
                CircularProgressIndicator(color: AppColors.primary),
                SizedBox(height: 12),
                Text('Cargando semanas y mesociclos...'),
              ]),
            ),
          )
        else
          _notice(
            Icons.cloud_off_rounded,
            AppColors.warning,
            'No se pudo cargar el detalle del macrociclo. Desliza hacia abajo para reintentar.',
          ),
      ];
    }
    final events = [...m.events]..sort((a, b) => a.startDate.compareTo(b.startDate));
    return [
      if (!_synced) ...[
        _notice(
          Icons.cloud_off_rounded,
          AppColors.warning,
          'Este macrociclo solo está en este dispositivo y no se puede editar. Créalo de nuevo para guardarlo en el servidor.',
        ),
        const SizedBox(height: 12),
      ],
      if (_isEditing) ...[
        _notice(
          Icons.touch_app_outlined,
          AppColors.primary,
          'Toca una etapa, evento, mesociclo o semana para editarlo. Los eventos recalculan la estructura al guardar.',
        ),
        const SizedBox(height: 12),
      ],
      _header(),
      const SizedBox(height: 20),

      // ── Resumen: indicadores y dónde estamos hoy ──
      MacroSectionTitle(
        key: _sectionKeys[0],
        title: 'Resumen',
        icon: Icons.dashboard_outlined,
        subtitle: 'Lo más importante de la temporada de un vistazo',
      ),
      MacroOverview(macrocycle: m),
      const SizedBox(height: 22),

      // ── Mapa de la temporada ──
      MacroSectionTitle(
        key: _sectionKeys[1],
        title: 'Mapa de la temporada',
        icon: Icons.view_timeline_outlined,
        subtitle: m.isBlockModel
            ? 'Bloques (mesociclos) y semanas en una sola línea de tiempo'
            : 'Etapas, mesociclos de 4 semanas y semanas en una sola línea de tiempo',
      ),
      MacroSeasonMap(macrocycle: m, onMesoTap: _goToMeso),
      const SizedBox(height: 22),

      // ── Mesociclos ──
      MacroSectionTitle(
        key: _sectionKeys[2],
        title: 'Mesociclos',
        icon: Icons.view_week_outlined,
        subtitle: '${m.mesocycles.length} bloques de 4 semanas, su objetivo y distribución',
        trailing: _isEditing
            ? null
            : TextButton.icon(
                onPressed: _openMesoDistributions,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Porcentajes'),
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
      const SizedBox(height: 12),

      // ── Semanas ──
      MacroSectionTitle(
        key: _sectionKeys[3],
        title: 'Semanas (microciclos)',
        icon: Icons.grid_view_rounded,
        subtitle: _isEditing ? 'Toca el tipo de una semana para cambiarlo' : 'Tipo de cada semana y sus sesiones',
      ),
      _microLegend(),
      const SizedBox(height: 10),
      _microTable(),
      const SizedBox(height: 22),

      // ── Distribución ──
      MacroSectionTitle(
        key: _sectionKeys[4],
        title: 'Distribución del entrenamiento',
        icon: Icons.stacked_bar_chart_rounded,
        subtitle: 'Porcentaje de cada componente por semana',
      ),
      _distribution(),
      const SizedBox(height: 22),

      // ── Eventos ──
      MacroSectionTitle(
        key: _sectionKeys[5],
        title: 'Eventos',
        icon: Icons.event_outlined,
        subtitle: events.isEmpty
            ? 'Competencias, concentraciones, evaluaciones…'
            : '${events.length} eventos en la temporada',
        trailing: _isEditing
            ? TextButton.icon(
                onPressed: () => _eventDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Agregar'),
              )
            : null,
      ),
      if (events.isEmpty)
        _empty('Sin eventos registrados')
      else
        ...events.map(_eventCard),
      const SizedBox(height: 22),

      // ── Etapas (solo modelo clásico: el modelo por bloques ATR no tiene etapas) ──
      if (!m.isBlockModel) ...[
        MacroSectionTitle(
          key: _sectionKeys[6],
          title: 'Etapas',
          icon: Icons.layers_outlined,
          subtitle: '${m.periods.length} etapas de la temporada',
        ),
        ...m.periods.asMap().entries.map((e) => _periodCard(e.value, e.key)),
      ],
      if ((m.notes ?? '').trim().isNotEmpty) ...[
        const SizedBox(height: 18),
        const MacroSectionTitle(title: 'Notas', icon: Icons.notes_outlined),
        MacroCard(child: Text(m.notes!.trim(), style: AppTextStyles.bodyMedium)),
      ],
      const SizedBox(height: 24),
      if (!_isEditing)
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => exportMacrocycleToExcel(context, _macrocycle),
                icon: const Icon(Icons.table_view_outlined),
                label: const Text('Exportar a Excel'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => exportMacrocycleToExcel(context, _macrocycle, share: true),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Compartir'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
    ];
  }

  // ══════════════════════════════════════════════════════════════════
  // ENCABEZADO
  // ══════════════════════════════════════════════════════════════════

  Widget _header() {
    final m = _macrocycle;
    final status = MacroStyle.status(m);
    final week = MacroStyle.currentWeek(m);
    final weeks = m.weekCount;
    return MacroHeader(
      title: m.name,
      subtitle: '${m.athleteName.isEmpty ? 'Sin atleta' : m.athleteName} · ${MacroStyle.range(m.startDate, m.endDate)}',
      icon: Icons.calendar_month_rounded,
      chips: [
        MacroHeaderChip(icon: status.icon, label: status.label, highlight: status == MacroStatus.active),
        if (week != null) MacroHeaderChip(icon: Icons.today_outlined, label: 'Semana $week de $weeks'),
        MacroHeaderChip(icon: Icons.date_range_outlined, label: '$weeks semanas · ${m.totalDays} días'),
        MacroHeaderChip(icon: Icons.event_outlined, label: '${m.events.length} eventos'),
        MacroHeaderChip(
          icon: m.isBlockModel ? Icons.view_week_rounded : Icons.timeline_rounded,
          label: m.isBlockModel ? 'Bloques ATR' : 'Modelo clásico',
        ),
      ],
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avance de la temporada.
          Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: MacroStyle.progress(m),
                  minHeight: 8,
                  color: AppColors.secondary,
                  backgroundColor: AppColors.white.withValues(alpha: 0.18),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('${(MacroStyle.progress(m) * 100).round()}%',
                style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
          if (_isEditing) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _generalDialog,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar nombre, fechas y notas'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.white,
                side: BorderSide(color: AppColors.white.withValues(alpha: 0.6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _notice(IconData icon, Color color, String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w600, height: 1.35)),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.neutral9,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Text(message,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
    );
  }

  Widget _editHint() => const Padding(
        padding: EdgeInsets.only(left: 6),
        child: Icon(Icons.edit_outlined, size: 16, color: AppColors.neutral5),
      );

  // ══════════════════════════════════════════════════════════════════
  // ETAPAS
  // ══════════════════════════════════════════════════════════════════

  Widget _periodCard(MacrocyclePeriod period, int index) {
    final color = MacroStyle.period(period.type);
    return MacroCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: _isEditing ? () => _periodDialog(period, index) : null,
      child: Row(
        children: [
          Container(
            width: 6,
            height: 44,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(period.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text(MacroStyle.range(period.startDate, period.endDate),
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          MacroTag(label: '${period.weeks} sem.', color: color),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Editar etapa'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${MacroStyle.range(period.startDate, period.endDate)} · ${period.weeks} semanas',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nombre de la etapa'),
                ),
                const SizedBox(height: 16),
                const Text('Tipo', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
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
                          color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: 12.5),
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
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim().isEmpty ? selected.label : nameCtrl.text.trim();
                final periods = List<MacrocyclePeriod>.from(_macrocycle.periods);
                periods[index] = period.copyWith(type: selected, name: name);
                // Las semanas muestran el nombre de su etapa.
                final micros = _macrocycle.microcycles
                    .map((mi) => mi.periodName == period.name ? mi.copyWith(periodName: name) : mi)
                    .toList();
                _update(_macrocycle.copyWith(periods: periods, microcycles: micros));
                Navigator.of(ctx).pop();
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Aplicar'),
            ),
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
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      onTap: _isEditing ? () => _eventDialog(event: event) : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(MacroStyle.eventIcon(event.type), color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  MacroTag(label: event.type.label, color: color),
                  if (event.level != null) ...[
                    const SizedBox(width: 6),
                    EventLevelTag(event.level),
                  ],
                  if (event.teamEventId != null) ...[
                    const SizedBox(width: 6),
                    const Tooltip(
                      message: 'Viene del macrociclo general del equipo: se actualiza al generar desde allá.',
                      child: Icon(Icons.account_tree_outlined, size: 16, color: AppColors.primary),
                    ),
                  ],
                  if ((event.location ?? '').isNotEmpty) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.location_on_outlined, size: 13, color: AppColors.neutral5),
                    Flexible(
                      child: Text(' ${event.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    ),
                  ],
                ]),
                const SizedBox(height: 4),
                Text(event.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                Text(
                  '${MacroStyle.range(event.startDate, event.endDate)} · ${event.durationDays} ${event.durationDays == 1 ? 'día' : 'días'}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (_isEditing)
            IconButton(
              onPressed: () => _deleteEvent(event),
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
              tooltip: 'Eliminar evento',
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(isNew ? 'Agregar evento' : 'Editar evento'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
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
                          color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: 12),
                      side: BorderSide(color: c.withValues(alpha: 0.4)),
                      onSelected: (_) => setD(() => type = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                EventLevelPicker(value: level, onChanged: (v) => setD(() => level = v)),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: 'Nombre del evento', hintText: 'Ej.: Campeonato Nacional'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(labelText: 'Lugar (opcional)', hintText: 'Ej.: Bogotá'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notas (opcional)'),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: _dateButton('Inicio', start, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: first,
                        lastDate: last,
                        helpText: 'Fechas del evento',
                      );
                      if (range != null) {
                        setD(() {
                          start = range.start;
                          end = range.end;
                        });
                      }
                    }),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _dateButton('Fin', end, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: first,
                        lastDate: last,
                        helpText: 'Fechas del evento',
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
                  const SizedBox(height: 10),
                  Text(error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty || start == null || end == null) {
                  setD(() => error = 'Completa el nombre y las fechas del evento.');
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
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: Text(isNew ? 'Agregar' : 'Aplicar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateButton(String label, DateTime? date, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.neutral9,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: date != null ? AppColors.primary : AppColors.neutral7),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            date != null ? MacroStyle.dateYear(date) : 'Seleccionar',
            style: TextStyle(
              fontSize: 13,
              fontWeight: date != null ? FontWeight.w600 : FontWeight.w400,
              color: date != null ? AppColors.textPrimary : AppColors.neutral5,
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Datos del macrociclo'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: _dateButton('Inicio', start, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: DateTime(start.year - 2),
                        lastDate: DateTime(end.year + 3, 12, 31),
                        helpText: 'Inicio y fin del macrociclo',
                      );
                      if (range != null) {
                        setD(() {
                          start = range.start;
                          end = range.end;
                        });
                      }
                    }),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _dateButton('Fin', end, () async {
                      final range = await pickDateRange(
                        ctx,
                        start: start,
                        end: end,
                        firstDate: DateTime(start.year - 2),
                        lastDate: DateTime(end.year + 3, 12, 31),
                        helpText: 'Inicio y fin del macrociclo',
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
                const SizedBox(height: 8),
                const Text(
                  'La fecha de inicio se ajusta al lunes de esa semana. Si acortas el macrociclo, no puede quedar por fuera una semana con sesiones.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Notas (opcional)'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  setD(() => error = 'El nombre es requerido.');
                  return;
                }
                if (!end.isAfter(start)) {
                  setD(() => error = 'La fecha de fin debe ser posterior a la de inicio.');
                  return;
                }
                _update(_macrocycle.copyWith(
                  name: nameCtrl.text.trim(),
                  startDate: start,
                  endDate: end,
                  notes: notesCtrl.text.trim(),
                ));
                Navigator.of(ctx).pop();
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Aplicar'),
            ),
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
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
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text('M${meso.number}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meso.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 2),
                Text('${MacroStyle.range(meso.startDate, meso.endDate)} · ${meso.weeks} semanas',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  MacroTag(label: meso.type.label, color: color),
                  if (current)
                    const MacroTag(label: 'En curso', color: AppColors.success, icon: Icons.play_arrow_rounded),
                  if (_mesoDistributions.containsKey(meso.type))
                    const MacroTag(
                        label: 'Tu distribución', color: AppColors.success, icon: Icons.tune_rounded),
                ]),
                const SizedBox(height: 10),
                MesoWeekStrip(macrocycle: _macrocycle, meso: meso),
                const SizedBox(height: 10),
                _mesoDistributionBar(meso),
                if ((meso.objective ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.flag_outlined, size: 14, color: AppColors.neutral5),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(meso.objective!,
                            style: const TextStyle(fontSize: 12.5, color: AppColors.neutral3, height: 1.35)),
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
          borderRadius: BorderRadius.circular(4),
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
        const SizedBox(height: 4),
        Text(
          [
            for (var i = 0; i < 6; i++)
              if (avg[i] > 0) '${_short[i]} ${(avg[i] * 100).round()}%',
          ].join(' · '),
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  static const _short = ['FG', 'FE', 'Téc', 'Tác', 'Teo', 'Psi'];

  void _mesoDialog(Mesocycle meso, int index) {
    var selected = meso.type;
    final nameCtrl = TextEditingController(text: meso.name);
    final objectiveCtrl = TextEditingController(text: meso.objective ?? '');
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Editar ${meso.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${MacroStyle.range(meso.startDate, meso.endDate)} · ${meso.weeks} semanas',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                const SizedBox(height: 14),
                const Text('Tipo', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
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
                          color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: 12),
                      side: BorderSide(color: c.withValues(alpha: 0.4)),
                      onSelected: (_) => setD(() => selected = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: objectiveCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Objetivo'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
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
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Aplicar'),
            ),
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
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in types) MacroTag(label: t.label, color: MacroStyle.micro(t)),
      ],
    );
  }

  Widget _microTable() {
    final micros = _macrocycle.microcycles;
    if (micros.isEmpty) return _empty('Sin semanas calculadas');
    final today = DateTime.now();
    bool isCurrent(Microcycle mi) {
      final d = DateTime(today.year, today.month, today.day);
      return !d.isBefore(DateTime(mi.startDate.year, mi.startDate.month, mi.startDate.day)) &&
          !d.isAfter(DateTime(mi.endDate.year, mi.endDate.month, mi.endDate.day));
    }

    const head = TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.headerGradientTop);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
        boxShadow: MacroStyle.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AppColors.primary10),
          columnSpacing: 18,
          horizontalMargin: 14,
          dataRowMinHeight: 44,
          dataRowMaxHeight: 56,
          columns: const [
            DataColumn(label: Text('#', style: head)),
            DataColumn(label: Text('Fechas', style: head)),
            DataColumn(label: Text('Tipo', style: head)),
            DataColumn(label: Text('Etapa', style: head)),
            DataColumn(label: Text('Mesociclo', style: head)),
            DataColumn(label: Text('Pico', style: head)),
            DataColumn(label: Text('Sesiones', style: head)),
          ],
          rows: micros.asMap().entries.map((entry) {
            final mi = entry.value;
            final color = MacroStyle.micro(mi.type);
            final current = isCurrent(mi);
            return DataRow(
              color: current ? WidgetStateProperty.all(AppColors.secondary20) : null,
              cells: [
                DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${mi.number}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (current) ...[
                    const SizedBox(width: 6),
                    const MacroTag(label: 'HOY', color: AppColors.headerGradientTop),
                  ],
                ])),
                DataCell(Text(MacroStyle.range(mi.startDate, mi.endDate),
                    style: const TextStyle(fontSize: 12))),
                DataCell(
                  InkWell(
                    onTap: _isEditing ? () => _microDialog(mi, entry.key) : null,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: _isEditing ? Border.all(color: color.withValues(alpha: 0.6)) : null,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(mi.type.label,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color)),
                        if (_isEditing) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.edit, size: 11, color: color),
                        ],
                      ]),
                    ),
                  ),
                ),
                DataCell(Text(mi.periodName ?? '—', style: const TextStyle(fontSize: 12))),
                DataCell(Text(mi.mesocycleName ?? '—', style: const TextStyle(fontSize: 12))),
                DataCell(mi.hasPeakPerformance
                    ? const Icon(Icons.trending_up_rounded, size: 18, color: AppColors.error)
                    : const Text('—', style: TextStyle(color: AppColors.neutral6))),
                DataCell(
                  mi.microcycleId != null
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          TextButton.icon(
                            icon: const Icon(Icons.fitness_center_rounded, size: 16),
                            label: const Text('Ver'),
                            onPressed: _isEditing
                                ? null
                                : () => Navigator.of(context)
                                    .pushNamed(AppRoutes.trainingSessions, arguments: mi),
                          ),
                          IconButton(
                            tooltip: 'Planificar semana',
                            icon: const Icon(Icons.auto_awesome_outlined, size: 18, color: AppColors.primary),
                            onPressed: _isEditing
                                ? null
                                : () => Navigator.of(context).push(MaterialPageRoute(
                                      builder: (_) => MicroPlannerScreen(
                                        microcycleId: mi.microcycleId!,
                                        title: 'Semana ${mi.number}',
                                      ),
                                    )),
                          ),
                        ])
                      : const Tooltip(
                          message: 'Disponible al guardar el macrociclo',
                          child: Icon(Icons.hourglass_empty_rounded, size: 16, color: AppColors.neutral6),
                        ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  void _microDialog(Microcycle micro, int index) {
    var selected = micro.type;
    var peak = micro.hasPeakPerformance;
    var custom = false;
    final ctrls = MacroStyle.distributionValues(micro.trainingDistribution)
        .map((v) => TextEditingController(text: (v * 100).round().toString()))
        .toList();

    void fillFrom(MicrocycleType t) {
      final values = MacroStyle.distributionValues(TrainingDistribution.forMicrocycleType(t));
      for (var i = 0; i < ctrls.length; i++) {
        ctrls[i].text = (values[i] * 100).round().toString();
      }
    }

    int total() => ctrls.fold(0, (sum, c) => sum + (int.tryParse(c.text) ?? 0));

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final sum = total();
          final valid = sum == 100;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Text('Semana ${micro.number}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(MacroStyle.range(micro.startDate, micro.endDate),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  const SizedBox(height: 14),
                  const Text('Tipo de microciclo', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: MicrocycleType.values.map((t) {
                      final c = MacroStyle.micro(t);
                      final sel = t == selected;
                      return ChoiceChip(
                        label: Text(t.label),
                        selected: sel,
                        showCheckmark: false,
                        selectedColor: c,
                        backgroundColor: c.withValues(alpha: 0.08),
                        labelStyle: TextStyle(
                            color: sel ? AppColors.white : c, fontWeight: FontWeight.w600, fontSize: 12),
                        side: BorderSide(color: c.withValues(alpha: 0.4)),
                        onSelected: (_) => setD(() {
                          selected = t;
                          if (!custom) fillFrom(t);
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: peak,
                    title: const Text('Pico de rendimiento'),
                    onChanged: (v) => setD(() => peak = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: custom,
                    title: const Text('Distribución personalizada'),
                    subtitle: const Text('Si no, se usa la del tipo de microciclo'),
                    onChanged: (v) => setD(() {
                      custom = v;
                      if (!v) fillFrom(selected);
                    }),
                  ),
                  for (var i = 0; i < ctrls.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: MacroStyle.distribution[i].$2,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(MacroStyle.distribution[i].$1,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: custom ? AppColors.textPrimary : AppColors.textSecondary)),
                        ),
                        SizedBox(
                          width: 70,
                          child: TextField(
                            controller: ctrls[i],
                            enabled: custom,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            decoration: const InputDecoration(
                              isDense: true,
                              suffixText: '%',
                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => setD(() {}),
                          ),
                        ),
                      ]),
                    ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: valid ? AppColors.successBg : AppColors.errorBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Text(valid ? 'Total' : 'Los porcentajes deben sumar 100%',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                                color: valid ? AppColors.success : AppColors.error)),
                      ),
                      Text('$sum%',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: valid ? AppColors.success : AppColors.error)),
                    ]),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
              FilledButton(
                onPressed: valid
                    ? () {
                        double v(int i) => (int.tryParse(ctrls[i].text) ?? 0) / 100;
                        final micros = List<Microcycle>.from(_macrocycle.microcycles);
                        micros[index] = micro.copyWith(
                          type: selected,
                          hasPeakPerformance: peak,
                          trainingDistribution: TrainingDistribution(
                            fisicaGeneral: v(0),
                            fisicaEspecial: v(1),
                            tecnica: v(2),
                            tactica: v(3),
                            teorica: v(4),
                            psicologica: v(5),
                          ),
                        );
                        _update(_macrocycle.copyWith(microcycles: micros));
                        Navigator.of(ctx).pop();
                      }
                    : null,
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                child: const Text('Aplicar'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // DISTRIBUCIÓN
  // ══════════════════════════════════════════════════════════════════

  Widget _distribution() {
    final micros = _macrocycle.microcycles;
    if (micros.isEmpty) return _empty('Sin semanas para mostrar la distribución');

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
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(10)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tt == null
                      ? 'Física general, teórica y psicológica se miden en minutos; física especial, técnica y '
                          'táctica en lanzamientos.'
                      : tt.secondsPerBall == null
                          ? 'Sesión de ${tt.sessionMinutes} min. Física general, teórica y psicológica en minutos. '
                              'Haz la prueba de tiempo de 10 bolas para ver física especial, técnica y táctica en lanzamientos.'
                          : 'Por sesión de ${tt.sessionMinutes} min · ${tt.secondsPerBall!.toStringAsFixed(1)} s por bola: '
                              'física general, teórica y psicológica en minutos; física especial, técnica y táctica en lanzamientos.',
                  style: const TextStyle(fontSize: 12, color: AppColors.primary, height: 1.35),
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
          const SizedBox(height: 14),
          const Text('Promedio de la temporada',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: MacroStyle.distribution[i].$2.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: MacroStyle.distribution[i].$2,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('${MacroStyle.distribution[i].$1} ',
                        style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
                    Text('${(averages[i] * 100).round()}%',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    if (_volume(i, averages[i]) != null)
                      Text(' · ${_volume(i, averages[i])}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: MacroStyle.distribution[i].$2)),
                  ]),
                ),
            ],
          ),
          const Divider(height: 26),
          const Text('Por semana', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          for (final mi in micros)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                SizedBox(
                  width: 36,
                  child: Text('S${mi.number}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                ),
                Expanded(
                  child: Tooltip(
                    message: [
                      for (var i = 0; i < 6; i++)
                        '${MacroStyle.distribution[i].$1}: ${(MacroStyle.distributionValues(mi.trainingDistribution)[i] * 100).round()}%'
                        '${_volume(i, MacroStyle.distributionValues(mi.trainingDistribution)[i]) == null ? '' : ' · ${_volume(i, MacroStyle.distributionValues(mi.trainingDistribution)[i])}'}',
                    ].join('\n'),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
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
                const SizedBox(width: 8),
                SizedBox(
                  width: 74,
                  child: Text(mi.type.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: MacroStyle.micro(mi.type), fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
