import 'package:flutter/material.dart';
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Restablecer ${c.label}'),
        content: const Text(
            'Se borrarán tus porcentajes para este tipo de mesociclo. Sus semanas volverán a usar la distribución de su tipo de microciclo en los macrociclos nuevos.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            child: const Text('Restablecer'),
          ),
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
    showMacroSnack(context, result.ok ? 'Se restableció ${c.label}' : result.error!,
        error: !result.ok, success: result.ok);
  }

  Future<void> _save() async {
    final invalid = _dirty.where((t) => _total(t) != 100).toList();
    if (invalid.isNotEmpty) {
      showMacroSnack(context, 'Los porcentajes de ${invalid.map((t) => t.label).join(', ')} deben sumar 100%.',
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: Icon(Icons.sync_alt_rounded, color: AppColors.primary, size: 30),
          title: const Text('¿Dónde aplicarla?'),
          content: Text(
            'La nueva distribución se usará en los macrociclos que crees de ahora en adelante.\n\n'
            '¿Quieres aplicarla también a tus ${mine.length} macrociclo(s) de este equipo? '
            'Se reemplazarán los porcentajes de sus semanas según el tipo de mesociclo.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.of(ctx).pop('new'), child: const Text('Solo nuevos')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('all'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              child: const Text('Aplicar a todos'),
            ),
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
    showMacroSnack(context, result.ok ? (result.message ?? 'Distribución guardada') : result.error!,
        error: !result.ok, success: result.ok);
  }

  Future<bool> _confirmLeave() async {
    if (_dirty.isEmpty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cambios sin guardar'),
        content: const Text('¿Salir sin guardar los porcentajes?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Seguir editando')),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Salir'),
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
          elevation: 0,
          scrolledUnderElevation: 1,
          leading: IconButton(tooltip: 'Volver',
            icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.textSecondary),
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
            },
          ),
          title: const Text('Distribución por mesociclo', style: AppTextStyles.titleLarge),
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
            Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s12),
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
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
            title: 'Distribución por mesociclo',
            subtitle: 'Define el porcentaje de cada componente del entrenamiento según el tipo de mesociclo.',
            icon: Icons.tune_rounded,
            chips: [
              MacroHeaderChip(
                icon: Icons.check_circle_outline_rounded,
                label: '$defined de ${_configs.length} definidos',
                highlight: defined > 0,
              ),
              const MacroHeaderChip(icon: Icons.table_view_outlined, label: 'Se refleja en el Excel'),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'Cada semana de tus macrociclos toma los porcentajes del tipo de mesociclo al que pertenece. '
                    'Los tipos que no definas siguen usando la distribución de su tipo de microciclo. '
                    'Los macrociclos nuevos la usan automáticamente; a los existentes puedes aplicarla al guardar o desde su detalle.',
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
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.view_week_rounded, color: color, size: 20),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mesociclo ${c.label.toLowerCase()}',
                        style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
                    const SizedBox(height: AppSpace.s4),
                    Wrap(spacing: AppSpace.s6, children: [
                      if (dirty)
                        MacroTag(label: 'SIN GUARDAR', color: AppColors.warning, icon: Icons.edit_outlined)
                      else if (c.isCustom)
                        MacroTag(label: 'DEFINIDO', color: AppColors.success, icon: Icons.check_rounded)
                      else
                        MacroTag(label: 'SUGERIDO', color: AppColors.iconMuted),
                    ]),
                  ],
                ),
              ),
              if (c.isCustom && !dirty)
                TextButton(
                  onPressed: _saving ? null : () => _reset(c),
                  child: const Text('Restablecer'),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          // Vista previa
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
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
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(children: [
              Icon(valid ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                  size: 18, color: valid ? AppColors.success : AppColors.error),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  valid ? 'Total' : (total > 100 ? 'Sobran ${total - 100}%' : 'Faltan ${100 - total}%'),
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
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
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
        boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.08), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              invalid > 0
                  ? '$invalid tipo(s) no suman 100%'
                  : '${_dirty.length} tipo(s) con cambios',
              style: TextStyle(
                  fontSize: AppType.bodySm,
                  fontWeight: FontWeight.w600,
                  color: invalid > 0 ? AppColors.error : AppColors.textPrimary),
            ),
          ),
          TextButton(
            onPressed: _saving ? null : () => setState(() => _apply(_configs)),
            child: const Text('Descartar'),
          ),
          const SizedBox(width: AppSpace.s6),
          FilledButton.icon(
            onPressed: _saving || invalid > 0 ? null : _save,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('Guardar'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
