import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/mesocycle_distribution_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// El entrenador define qué porcentaje de cada componente (física general,
/// física específica, técnica, táctica, teórica y psicológica) lleva cada tipo
/// de mesociclo. Las semanas de sus macrociclos toman la distribución del
/// tipo de mesociclo al que pertenecen; se refleja en el detalle y en el Excel.
class MesocycleDistributionScreen extends StatefulWidget {
  const MesocycleDistributionScreen({super.key});

  @override
  State<MesocycleDistributionScreen> createState() => _MesocycleDistributionScreenState();
}

class _MesocycleDistributionScreenState extends State<MesocycleDistributionScreen> {
  final _service = MesocycleDistributionService.instance;

  List<MesocycleDistributionConfig> _configs = [];

  /// Porcentajes enteros (0-100) que se están editando, por tipo.
  final Map<MesocycleType, List<int>> _values = {};
  final Set<MesocycleType> _dirty = {};
  bool _loading = true;

  /// Cambia cuando los valores cambian por fuera del campo de texto (slider,
  /// cargar, descartar) para que los campos se redibujen con el nuevo valor.
  int _revision = 0;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _service.getAll();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.ok) {
        _apply(result.data!);
      } else {
        _error = result.error;
      }
    });
  }

  void _apply(List<MesocycleDistributionConfig> configs) {
    _configs = configs;
    _revision++;
    _values.clear();
    _dirty.clear();
    for (final c in configs) {
      _values[c.type] = MacroStyle.distributionValues(c.distribution)
          .map((v) => (v * 100).round())
          .toList();
    }
  }

  int _total(MesocycleType t) => (_values[t] ?? const []).fold(0, (a, b) => a + b);

  void _set(MesocycleType t, int index, int value) {
    setState(() {
      _values[t]![index] = value.clamp(0, 100);
      _dirty.add(t);
      _revision++;
    });
  }

  Future<void> _reset(MesocycleDistributionConfig c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('mesocycleDistribution.restablecer'.trParams({'a': '${c.label}'})),
        content: Text(
            'mesocycleDistribution.borraranTusPorcentajesPara'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('comun.cancelar'.tr)),
          AppButton.danger(onPressed: () => Navigator.of(ctx).pop(true), child: Text('mesocycleDistribution.restablecer2'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final result = await _service.reset(c.type);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result.ok) _apply(result.data!);
    });
    showMacroSnack(context, result.ok ? 'mesocycleDistribution.restablecio'.trParams({'a': '${c.label}'}) : result.error!,
        error: !result.ok, success: result.ok);
  }

  Future<void> _save() async {
    final invalid = _dirty.where((t) => _total(t) != 100).toList();
    if (invalid.isNotEmpty) {
      showMacroSnack(context, 'mds.debenSumar'.trParams({'a': invalid.map((t) => t.label).join(', ')}),
          error: true);
      return;
    }

    // Macrociclos propios del equipo actual a los que se puede aplicar.
    final me = context.read<SessionProvider>().session?.userId;
    final mine = context
        .read<MacrocycleProvider>()
        .macrocycles
        .where((m) => (m.macrocycleId ?? '').isNotEmpty && (me == null || m.coachId == me))
        .toList();

    var applyIds = <String>[];
    if (mine.isNotEmpty) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          icon: Icon(Symbols.sync_alt_rounded, color: AppColors.primary, size: 30),
          title: Text('mesocycleDistribution.dondeAplicarla'.tr),
          content: Text(
            'mesocycleDistribution.nuevaDistribucionUsaraMacrociclo'.trParams({'a': '${mine.length}'}),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('comun.cancelar'.tr)),
            TextButton(onPressed: () => Navigator.of(ctx).pop('new'), child: Text('mesocycleDistribution.soloNuevos'.tr)),
            AppButton.primary(onPressed: () => Navigator.of(ctx).pop('all'), child: Text('mesocycleDistribution.aplicarTodos'.tr)),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'all') applyIds = mine.map((m) => m.macrocycleId!).toList();
    }

    setState(() => _saving = true);
    final items = {
      for (final t in _dirty.isEmpty ? _values.keys : _dirty)
        t: TrainingDistribution(
          fisicaGeneral: _values[t]![0] / 100,
          fisicaEspecial: _values[t]![1] / 100,
          tecnica: _values[t]![2] / 100,
          tactica: _values[t]![3] / 100,
          teorica: _values[t]![4] / 100,
          psicologica: _values[t]![5] / 100,
        ),
    };
    final result = await _service.save(items, applyToMacrocycleIds: applyIds);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result.ok) _apply(result.data!);
    });
    if (result.ok && applyIds.isNotEmpty) {
      final teamId = context.read<TeamProvider>().selectedTeam?.teamId;
      context.read<MacrocycleProvider>().loadMacrocycles(teamId: teamId);
    }
    showMacroSnack(context, result.ok ? (result.message ?? 'mesocycleDistribution.distribucionGuardada'.tr) : result.error!,
        error: !result.ok, success: result.ok);
  }

  Future<bool> _confirmLeave() async {
    if (_dirty.isEmpty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('communityProfileEdit.cambiosSinGuardar'.tr),
        content: Text('mesocycleDistribution.salirSinGuardarPorcentajes'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('communityProfileEdit.seguirEditando'.tr)),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text('changePassword.salir'.tr),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final defined = _configs.where((c) => c.isCustom).length;
    return PopScope(
      canPop: _dirty.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: AppScaffold(
        maxContentWidth: AppContentWidth.medium,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          scrolledUnderElevation: 1,
          leading: IconButton(tooltip: 'bn.volver'.tr,
            icon: Icon(Symbols.arrow_back_ios_new_rounded, size: 18, color: AppColors.textSecondary),
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
            },
          ),
          title: Text('macrocycleDetail.distribucionPorMesociclo'.tr, style: AppTextStyles.titleLarge),
          centerTitle: true,
        ),
        body: Column(
          children: [
            if (_saving) LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
            Expanded(child: _body(defined)),
            if (_dirty.isNotEmpty) _saveBar(),
          ],
        ),
      ),
    );
  }

  Widget _body(int defined) {
    if (_loading) return Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Symbols.cloud_off_rounded, size: 48, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s12),
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            AppButton.secondary(onPressed: _load, child: Text('ic.reintentar'.tr)),
          ]),
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32 + MediaQuery.of(context).padding.bottom),
        children: [
          MacroHeader(
            title: 'macrocycleDetail.distribucionPorMesociclo'.tr,
            subtitle: 'mesocycleDistribution.definePorcentajeCadaComponente'.tr,
            icon: Symbols.tune_rounded,
            chips: [
              MacroHeaderChip(
                icon: Symbols.check_circle_rounded,
                label: 'mesocycleDistribution.definidos'.trParams({'a': '$defined', 'b': '${_configs.length}'}),
                highlight: defined > 0,
              ),
              MacroHeaderChip(icon: Symbols.table_view_rounded, label: 'mesocycleDistribution.reflejaExcel'.tr),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.info_rounded, color: AppColors.primary, size: 20),
                SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'mesocycleDistribution.cadaSemanaTusMacrociclos'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.primaryStrong, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          for (final c in _configs) _typeCard(c),
        ],
      ),
    );
  }

  Widget _typeCard(MesocycleDistributionConfig c) {
    final color = MacroStyle.meso(c.type);
    final values = _values[c.type]!;
    final total = _total(c.type);
    final valid = total == 100;
    final dirty = _dirty.contains(c.type);

    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      accent: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(Symbols.view_week_rounded, color: color, size: 20),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('mesocycleDistribution.mesociclo'.trParams({'a': '${c.label.toLowerCase()}'}),
                        style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
                    const SizedBox(height: AppSpace.s4),
                    Wrap(spacing: AppSpace.s6, children: [
                      if (dirty)
                        MacroTag(label: 'mesocycleDistribution.sinGuardar'.tr, color: AppColors.warning, icon: Symbols.edit_rounded)
                      else if (c.isCustom)
                        MacroTag(label: 'mt.definido'.tr, color: AppColors.success, icon: Symbols.check_rounded)
                      else
                        MacroTag(label: 'mt.sugerido'.tr, color: AppColors.iconMuted),
                    ]),
                  ],
                ),
              ),
              if (c.isCustom && !dirty)
                TextButton(
                  onPressed: _saving ? null : () => _reset(c),
                  child: Text('mesocycleDistribution.restablecer2'.tr),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          // Vista previa
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox(
              height: 14,
              child: Row(children: [
                for (var i = 0; i < 6; i++)
                  if (values[i] > 0)
                    Expanded(
                      flex: values[i],
                      child: Container(
                        margin: EdgeInsets.only(left: i == 0 ? 0 : 1),
                        color: MacroStyle.distribution[i].$2,
                      ),
                    ),
              ]),
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          for (var i = 0; i < 6; i++) _row(c.type, i, values[i]),
          const SizedBox(height: AppSpace.s6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: valid ? AppColors.successBg : AppColors.errorBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(children: [
              Icon(valid ? Symbols.check_circle_rounded : Symbols.error_rounded,
                  size: 18, color: valid ? AppColors.success : AppColors.error),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  valid ? 'st.total'.tr : (total > 100 ? 'mds.sobran'.trParams({'a': '${total - 100}'}) : 'mds.faltan'.trParams({'a': '${100 - total}'})),
                  style: TextStyle(
                      fontWeight: FontWeight.w600, fontSize: AppType.label, color: valid ? AppColors.success : AppColors.error),
                ),
              ),
              Text('$total%',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: AppType.body, color: valid ? AppColors.success : AppColors.error)),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _row(MesocycleType type, int index, int value) {
    final (label, color) = MacroStyle.distribution[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs)),
          ),
          const SizedBox(width: AppSpace.s8),
          SizedBox(width: 104, child: Text(label, style: const TextStyle(fontSize: AppType.bodySm))),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: color,
                thumbColor: color,
                inactiveTrackColor: color.withValues(alpha: 0.15),
                overlayColor: color.withValues(alpha: 0.12),
                trackHeight: 4,
              ),
              child: Slider(
                value: value.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                label: '$value%',
                onChanged: _saving ? null : (v) => _set(type, index, v.round()),
              ),
            ),
          ),
          SizedBox(
            width: 64,
            child: TextFormField(
              key: ValueKey('$type-$index-$_revision'),
              initialValue: '$value',
              enabled: !_saving,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
              style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                isDense: true,
                suffixText: '%',
                contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s8),
                border: OutlineInputBorder(),
              ),
              onFieldSubmitted: (v) => _set(type, index, int.tryParse(v) ?? value),
              onChanged: (v) {
                final n = int.tryParse(v);
                if (n != null && n <= 100 && n != value) {
                  // Sin cambiar _revision: el campo conserva el foco y el total se actualiza.
                  setState(() {
                    _values[type]![index] = n;
                    _dirty.add(type);
                  });
                }
              },
              onEditingComplete: () {
                FocusScope.of(context).unfocus();
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveBar() {
    final invalid = _dirty.where((t) => _total(t) != 100).length;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadow.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              invalid > 0
                  ? 'mesocycleDistribution.tipoSNoSuman'.trParams({'a': '$invalid'})
                  : 'mesocycleDistribution.tipoSConCambios'.trParams({'a': '${_dirty.length}'}),
              style: TextStyle(
                  fontSize: AppType.bodySm,
                  fontWeight: FontWeight.w600,
                  color: invalid > 0 ? AppColors.error : AppColors.textPrimary),
            ),
          ),
          TextButton(
            onPressed: _saving ? null : () => setState(() => _apply(_configs)),
            child: Text('ps.descartar'.tr),
          ),
          const SizedBox(width: AppSpace.s6),
          AppButton.primary(onPressed: _saving || invalid > 0 ? null : _save, icon: const Icon(Symbols.save_rounded, size: 18), child: Text('comun.guardar'.tr)),
        ],
      ),
    );
  }
}
