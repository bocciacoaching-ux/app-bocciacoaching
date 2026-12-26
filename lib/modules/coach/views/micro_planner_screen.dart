import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/services/availability_service.dart';
import '../../../core/services/effectiveness_service.dart';
import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/bank_exercise.dart';
import '../../../data/models/double_load.dart';
import '../../../data/models/effectiveness.dart';
import '../../../data/models/micro_plan.dart';
import '../../../data/models/macrocycle_event.dart' show EventType;
import '../../../data/models/microcycle.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../data/models/section_setup.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/planning_alerts_card.dart';
import '../widgets/intensity_widgets.dart';
import '../../../core/services/live_training_service.dart';
import '../../../data/models/live_training.dart' show IntensityCalibration;
import '../widgets/section_setup_widgets.dart';
import 'exercise_bank_screen.dart';
import 'throw_time_screen.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

/// "Planificar semana": genera las sesiones de un microciclo con el formato
/// de la Selección (VPM → % del día → componentes → ejercicios), teniendo en
/// cuenta en qué parte del macrociclo está la semana. Todo es editable antes
/// de crear las sesiones.
class MicroPlannerScreen extends StatefulWidget {
  final String microcycleId;

  /// Texto opcional mientras carga (p. ej. "Semana 12").
  final String? title;

  /// Día de la API ("martes", "miercoles"…): planifica una sola sesión de ese
  /// día ("Nueva sesión") con el mismo formato que la semana.
  final String? initialDay;

  /// Sesión ya creada que se edita (con [initialDay] = su día): el día viene
  /// con lo que tiene hoy y al guardar se reescribe la misma sesión.
  final String? sessionId;

  const MicroPlannerScreen({super.key, required this.microcycleId, this.title, this.initialDay, this.sessionId});

  /// Clave del planificador para un día como lo guarda la API ("Miercoles",
  /// "Sábado"…): "miercoles", "sabado". Null si no lo reconoce.
  static String? dayKey(String? day) {
    final s = (day ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
    const keys = ['lunes', 'martes', 'miercoles', 'jueves', 'viernes', 'sabado', 'domingo'];
    return keys.contains(s) ? s : null;
  }

  /// Día de hoy si cae en la semana [start]..[start]+6; si no, el lunes.
  static String defaultDay(DateTime? weekStart) {
    const keys = ['lunes', 'martes', 'miercoles', 'jueves', 'viernes', 'sabado', 'domingo'];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (weekStart != null) {
      final s = DateTime(weekStart.year, weekStart.month, weekStart.day);
      final diff = today.difference(s).inDays;
      if (diff >= 0 && diff < 7) return keys[diff];
    }
    return 'lunes';
  }

  @override
  State<MicroPlannerScreen> createState() => _MicroPlannerScreenState();
}

class _MicroPlannerScreenState extends State<MicroPlannerScreen> {
  final _service = MicroPlanService.instance;

  MicroPlan? _plan;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  /// % del VPM que el macrociclo le asigna a cada día (referencia para avisar
  /// cuando el volumen del día deja de coincidir con el macro).
  final Map<String, double> _macroPct = {};
  bool _replaceExisting = true;

  /// Días de la semana por número (Día 1, Día 2…) o por calendario (lun, mar…).
  bool _bySequence = true;
  int _dayIndex = 0;

  /// Nueva sesión de un solo día (o edición de una ya creada).
  bool get _single => widget.initialDay != null;

  /// Editando una sesión ya creada.
  bool get _editing => widget.sessionId != null;

  /// Sugerencias de las alertas ya aplicadas.
  bool _loadApplied = false;
  bool _focusApplied = false;

  /// Efectividad actual del atleta por ejercicio (para el popup).
  AthleteEffectiveness? _eff;

  /// Rendimiento por distancia: el sorteo del montaje ubica la blanca donde rinde menos.
  DistanceProfile? _distance;
  bool _effLoading = false;

  /// Calibración de la intensidad del atleta (lo que esperaba el entrenador vs. su RPE).
  IntensityCalibration? _calib;
  String? _calibAthleteId;

  static Color componentColor(String key) => switch (key) {
        'propulsion' => AppColors.primary,
        'saremas' => AppColors.chart3,
        '2x1' => AppColors.chart2,
        'escenarios' => AppColors.chart5,
        _ => AppColors.iconMuted,
      };

  static IconData componentIcon(String key) => switch (key) {
        'propulsion' => Symbols.sports_handball_rounded,
        'saremas' => Symbols.track_changes_rounded,
        '2x1' => Symbols.compare_arrows_rounded,
        'escenarios' => Symbols.sports_esports_rounded,
        _ => Symbols.circle_rounded,
      };

  /// Días de entrenamiento del atleta y sesiones que ya tiene esta semana.
  MicrocycleAvailability? _availability;

  @override
  void initState() {
    super.initState();
    _load();
    AvailabilityService.instance.forMicrocycle(widget.microcycleId).then((r) {
      if (mounted && r.ok) setState(() => _availability = r.data);
    });
  }

  static int _dayNumber(String key) =>
      const ['lunes', 'martes', 'miercoles', 'jueves', 'viernes', 'sabado', 'domingo'].indexOf(MicroPlannerScreen.dayKey(key) ?? '') + 1;

  /// Advertencias de disponibilidad del atleta para un día del plan.
  /// [append] = la sesión se suma a las que ya tiene ese día (si no, las reemplaza).
  List<String> _availabilityWarnings(MicroPlanDay day, {required bool append}) {
    final a = _availability;
    if (a == null) return const [];
    final n = _dayNumber(day.day);
    return availabilityWarnings(a.athleteName, a.availability, n, append ? a.sessionsOn(n) : 0);
  }

  /// Confirma programar en días fuera de la disponibilidad. true = seguir.
  Future<bool> _confirmAvailability(List<String> warnings) async {
    if (warnings.isEmpty) return true;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.warning_amber_rounded, color: AppColors.warning, size: 32),
        title: Text('microPlanner.fueraDisponibilidadAtleta'.tr),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final w in warnings) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s6), child: Text('• $w')),
          const SizedBox(height: AppSpace.s4),
          Text('microPlanner.quieresProgramarTodasFormas'.tr, style: TextStyle(fontWeight: FontWeight.w600)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('quizTake.revisar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), color: AppColors.warningFill, child: Text('microPlanner.programarIgual'.tr)),
        ],
      ),
    );
    return go == true;
  }

  Future<void> _load({int? vpm, String? type}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _service.preview(widget.microcycleId,
        vpm: vpm, type: type, day: widget.initialDay, sessionId: widget.sessionId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.data != null) {
        _plan = result.data;
        _macroPct
          ..clear()
          ..addAll({for (final d in _plan!.days) d.day: d.percent});
        _dirty = false;
        _loadApplied = false;
        _focusApplied = false;
        _replaceExisting = !_single;
        if (_single) {
          final i = _plan!.days.indexWhere((d) => d.day == widget.initialDay);
          _dayIndex = i < 0 ? 0 : i;
        } else {
          // Primer día con entrenamiento.
          final i = _plan!.days.indexWhere((d) => !d.blocked && d.throws > 0);
          _dayIndex = i < 0 ? 0 : i;
        }
      }
      _error = result.data == null ? result.error : null;
    });
    final athleteId = result.data?.athleteId ?? '';
    if (athleteId.isNotEmpty && _eff?.athleteId != athleteId) _loadEffectiveness(athleteId);
    if (athleteId.isNotEmpty && _calibAthleteId != athleteId) _loadCalibration(athleteId);
  }

  Future<void> _loadCalibration(String athleteId) async {
    _calibAthleteId = athleteId;
    final r = await LiveTrainingService.instance.calibration(athleteId: athleteId);
    if (!mounted || !r.ok) return;
    setState(() => _calib = r.data);
  }

  /// Pide confirmar si hay sesiones sin intensidad esperada. Devuelve false si el entrenador quiere completarlas.
  Future<bool> _confirmIntensity(List<MicroPlanDay> days) async {
    final missing = days.where((d) => !d.blocked && d.throws > 0 && d.plannedRpe == null).toList();
    if (missing.isEmpty) return true;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.speed_rounded, color: AppColors.primary, size: 32),
        title: Text('microPlanner.intensidadEsperas'.tr),
        content: Text(
          missing.length == 1
              ? 'microPlanner.noIndicasteIntensidadEsperada'.trParams({'a': diaDelServidorEnFrase(missing.first.label)})
              : 'microPlanner.noIndicasteIntensidadEsperada'.trParams({'a': joinNatural([for (final d in missing) diaDelServidorEnFrase(d.label)])}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('microPlanner.guardarSinElla'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, false), child: Text('microPlanner.indicarla'.tr)),
        ],
      ),
    );
    if (go == false && mounted) {
      final i = _plan!.days.indexOf(missing.first);
      if (i >= 0) setState(() => _dayIndex = i);
    }
    return go ?? false;
  }

  Future<void> _loadEffectiveness(String athleteId) async {
    setState(() => _effLoading = true);
    final data = await EffectivenessService.instance.forAthlete(athleteId);
    final distance = await EffectivenessService.instance.distanceProfile(athleteId);
    if (mounted) _distance = distance;
    if (!mounted) return;
    setState(() {
      _eff = data;
      _effLoading = false;
    });
  }

  void _showEffectiveness(MicroPlanComponent c, MicroPlanSection s) {
    showEffectivenessPopup(
      context,
      title: s.name,
      data: _eff,
      item: _eff?.find(componentKey: c.key, code: s.code, name: s.name),
      componentKey: c.key,
      distance: s.setup.distance,
    );
  }

  Future<void> _editSetup(MicroPlanSection s) async {
    final result = await showSectionSetupSheet(
      context,
      title: '${s.code} · ${s.name}',
      initial: s.setup,
      throws: s.throws,
      profile: _distance,
      play: PlayScript.tryParse(s.playJson),
    );
    if (result == null) return;
    setState(() {
      s.setup = result;
      _dirty = true;
    });
  }

  /// Aplica el mismo montaje a todos los ejercicios del día.
  Future<void> _editDaySetup(MicroPlanDay day) async {
    final all = [for (final c in day.components) ...c.sections];
    if (all.isEmpty) return;
    final first = all.first.setup;
    final same = all.every((s) => s.setup == first);
    final result = await showSectionSetupSheet(
      context,
      title: 'microPlanner.montajeTodo'.trParams({'a': diaDelServidorEnFrase(day.label)}),
      initial: same ? first : SectionSetup.individualRed,
      applyLabel: 'microPlanner.aplicarEjercicios'.trParams({'a': '${all.length}'}),
      profile: _distance,
    );
    if (result == null) return;
    setState(() {
      for (final s in all) {
        s.setup = result;
      }
      _dirty = true;
    });
  }

  void _changed() => setState(() => _dirty = true);

  // ── Porcentajes globales (ligados al macro) ───────────────────────

  /// Lanzamientos que el macro le da al día (null si no hay referencia).
  int? _macroThrows(MicroPlan plan, MicroPlanDay day) {
    final ref = _macroPct[day.day];
    return ref == null ? null : (plan.weekVpm * ref).round();
  }

  /// El volumen del día se salió de lo que define el macro (margen del 2 %).
  bool _offMacro(MicroPlan plan, MicroPlanDay day) {
    final expected = _macroThrows(plan, day);
    if (expected == null || day.blocked) return false;
    return (day.throws - expected).abs() > math.max(1, (expected * 0.02).round());
  }

  int _pctOfVpm(MicroPlan plan, int throws) => plan.weekVpm == 0 ? 0 : (throws * 100 / plan.weekVpm).round();

  void _backToMacro(MicroPlan plan, MicroPlanDay day) {
    final ref = _macroPct[day.day];
    if (ref == null) return;
    setState(() {
      day.setVolume(plan.weekVpm, ref);
      _dirty = true;
    });
    showMacroSnack(context, 'microPlanner.volumenIgualMacroLanzamientos'.trParams({'a': diaDelServidor(day.label), 'b': '${day.throws}'}), success: true);
  }

  /// Al soltar el control de volumen del día: si se sale del macro, lo confirma.
  Future<void> _confirmDayVolume(MicroPlan plan, MicroPlanDay day) async {
    if (!_offMacro(plan, day)) return;
    final expected = _macroThrows(plan, day)!;
    final keep = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.warning_amber_rounded, color: AppColors.warning),
        title: Text('microPlanner.volumenDiaVieneMacrociclo'.tr),
        content: Text(
          'microPlanner.macroLeAsignaLanzamientos'.trParams({'a': diaDelServidorEnFrase(day.label), 'b': '$expected', 'c': '${_pctOfVpm(plan, expected)}', 'd': '${day.throws}', 'e': '${_pctOfVpm(plan, day.throws)}'}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('microPlanner.volverMacro'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), color: AppColors.warningFill, child: Text('microPlanner.mantenerCambio'.tr)),
        ],
      ),
    );
    if (keep != true && mounted) _backToMacro(plan, day);
  }

  /// Aviso fijo mientras el día no coincide con el macro.
  Widget _offMacroBanner(MicroPlan plan, MicroPlanDay day) {
    final expected = _macroThrows(plan, day)!;
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s6),
      padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s6, AppSpace.s4, AppSpace.s6),
      decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(children: [
        Icon(Symbols.warning_amber_rounded, size: 18, color: AppColors.warning),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(
            'microPlanner.fueraMacroMacroDa'.trParams({'a': '$expected', 'b': '${_pctOfVpm(plan, expected)}', 'c': '${day.throws}', 'd': '${_pctOfVpm(plan, day.throws)}'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(onPressed: () => _backToMacro(plan, day), child: Text('microPlanner.ajustarMacro'.tr)),
      ]),
    );
  }

  /// Cambia los lanzamientos de un ejercicio sin tocar el total de su bloque
  /// (y así tampoco el del día): la diferencia sale de los otros ejercicios.
  Future<void> _setSectionThrows(
      MicroPlan plan, MicroPlanDay day, MicroPlanComponent c, MicroPlanSection s, int value) async {
    var v = value < 0 ? 0 : value;
    if (c.isTwoByOne && v.isOdd) v++;
    if (v == s.throws) return;
    final r = c.rebalanceSection(s, v);
    if (r == RebalanceResult.ok) {
      _changed();
      return;
    }
    if (r == RebalanceResult.clamped) {
      _changed();
      showMacroSnack(context,
          'microPlanner.tieneLanzamientosParaDarle'.trParams({'a': '${c.name}', 'b': '${c.throws}', 'c': '${s.name}'}));
      return;
    }
    // Único ejercicio del bloque: cambiarlo cambia el bloque.
    final canCompensate = day.components.any((o) => !identical(o, c) && o.throws > 0);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.balance_rounded, color: AppColors.warning),
        title: Text('microPlanner.cambiar'.trParams({'a': '${s.name}'})),
        content: Text(
          '${'mp.unicoEjercicio'.trParams({'a': s.name, 'b': c.name, 'c': '${s.throws}', 'd': '$v'})}\n\n'
          '${canCompensate ? 'mp.recomendadoCompensar'.trParams({'a': '${day.throws}'}) : 'mp.unicoBloque'.tr}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'day'),
            style: TextButton.styleFrom(foregroundColor: AppColors.warning),
            child: Text('microPlanner.cambiarDia'.tr),
          ),
          if (canCompensate)
            AppButton.primary(onPressed: () => Navigator.pop(ctx, 'blocks'), child: Text('microPlanner.compensarConOtrosBloques'.tr)),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'blocks') {
      final res = day.rebalanceComponent(c, v);
      _changed();
      if (res == RebalanceResult.clamped) {
        showMacroSnack(context, 'microPlanner.diaTieneLanzamientosQuedo'.trParams({'a': '${day.throws}', 'b': '${c.name}'}));
      }
    } else {
      s.throws = v;
      _changed();
      showMacroSnack(context, 'microPlanner.lanzamientosYaNoCoincide'.trParams({'a': diaDelServidor(day.label), 'b': '${day.throws}'}), error: true);
    }
  }

  /// Días a los que se aplican las sugerencias (el día de la sesión o la semana).
  List<MicroPlanDay> _targetDays(MicroPlan plan) => _single
      ? [plan.days[_dayIndex]]
      : plan.days.where((d) => !d.blocked && d.throws > 0).toList();

  /// Baja el volumen con el factor que sugiere el estado de salud.
  void _applyLoad(MicroPlan plan) {
    final f = plan.alerts?.suggestedLoadFactor ?? 1;
    if (f >= 1) return;
    setState(() {
      for (final d in _targetDays(plan)) {
        d.setVolume(plan.weekVpm, d.percent * f);
        d.duration = (d.duration * (0.5 + f / 2)).round();
      }
      _loadApplied = true;
      _dirty = true;
    });
    showMacroSnack(context, 'microPlanner.volumenAjustadoPorEstado'.trParams({'a': '${(f * 100).round()}'}), success: true);
  }

  /// Da un 25 % más de peso a los componentes que salieron bajos en las
  /// evaluaciones, sin cambiar el volumen total del día.
  void _applyFocus(MicroPlan plan) {
    final focus = plan.alerts?.focusComponents ?? const <String>[];
    if (focus.isEmpty) return;
    setState(() {
      for (final d in _targetDays(plan)) {
        final total = d.throws;
        if (total <= 0) continue;
        final weights = [
          for (final c in d.components) c.throws * (focus.contains(c.key) ? 1.25 : 1.0),
        ];
        final parts = distributeThrows(total, weights);
        for (var i = 0; i < d.components.length; i++) {
          d.components[i].setThrows(parts[i]);
        }
      }
      _focusApplied = true;
      _dirty = true;
    });
    showMacroSnack(context, 'mp.masPeso'.trParams({'a': joinNatural(focus.map(componentLabel).toList())}), success: true);
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('microPlanner.descartarCambios'.tr),
        content: Text('microPlanner.perderanAjustesHicisteEsta'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('ps.descartar'.tr)),
        ],
      ),
    );
    return ok == true;
  }

  // ══════════════════════════════════════════════════════════════════
  // ACCIONES
  // ══════════════════════════════════════════════════════════════════

  Future<int?> _askNumber({required String title, required String label, required int initial, String? help}) {
    final ctrl = TextEditingController(text: '$initial');
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (help != null) ...[
              Text(help, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
            ],
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              decoration: InputDecoration(
                labelText: label,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text)), child: Text('sl.aplicar'.tr)),
        ],
      ),
    );
  }

  Future<void> _editWeekVpm() async {
    final plan = _plan!;
    final value = await _askNumber(
      title: 'microPlanner.vpmEstaSemana'.tr,
      label: 'microPlanner.lanzamientos100'.tr,
      initial: plan.weekVpm,
      help: 'microPlanner.escalaTodosDiasManteniendo'.tr,
    );
    if (value == null || value <= 0 || !mounted) return;
    setState(() {
      plan.setVpm(value);
      _dirty = true;
    });
  }

  Future<void> _editBaseVpm() async {
    final plan = _plan!;
    final value = await _askNumber(
      title: 'mp.vpmBaseDe'.trParams({'a': plan.athleteName.split(' ').first}),
      label: 'microPlanner.vpmBaseLanzamientos100'.tr,
      initial: plan.vpm.base,
      help: 'microPlanner.guardaPerfilAtletaUsa'.tr,
    );
    if (value == null || value <= 0 || !mounted) return;
    if (!await _confirmDiscard()) return;
    setState(() => _saving = true);
    final result = await _service.setVpm(plan.athleteId, value);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!result.ok) {
      showMacroSnack(context, result.error!, error: true);
      return;
    }
    showMacroSnack(context, 'mp.vpmActualizado'.tr, success: true);
    await _load(type: plan.templateKey);
  }

  Future<void> _changeTemplate() async {
    final plan = _plan!;
    final type = await showAppModal<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s8),
              child: Text('microPlanner.usarPlantilla'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
            ),
            for (final e in microTemplateTypes.entries)
              ListTile(
                leading: Icon(
                  e.key == plan.templateKey ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
                  color: AppColors.primary,
                ),
                title: Text(e.value),
                subtitle: e.key == normalizeKey(plan.context.microcycleType)
                    ? Text('microPlanner.tipoEstaSemanaMacrociclo'.tr)
                    : null,
                onTap: () => Navigator.pop(ctx, e.key),
              ),
          ],
        ),
      ),
    );
    if (type == null || type == plan.templateKey || !mounted) return;
    if (!await _confirmDiscard()) return;
    await _load(type: type);
  }

  Future<void> _saveTemplate() async {
    final plan = _plan!;
    setState(() => _saving = true);
    final result = await _service.saveAsTemplate(plan);
    if (!mounted) return;
    setState(() => _saving = false);
    showMacroSnack(
      context,
      result.ok
          ? 'microPlanner.plantillaGuardadaTusProximas'.trParams({'a': '${plan.templateName}'})
          : result.error!,
      error: !result.ok,
      success: result.ok,
    );
  }

  Future<void> _resetTemplate() async {
    final plan = _plan!;
    if (!await _confirmDiscard()) return;
    setState(() => _saving = true);
    final result = await _service.resetTemplate(plan.templateKey);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!result.ok) {
      showMacroSnack(context, result.error!, error: true);
      return;
    }
    showMacroSnack(context, 'microPlanner.restauroPlantillaPorDefecto'.tr, success: true);
    await _load(type: plan.templateKey);
  }

  Future<void> _create() async {
    final plan = _plan!;
    if (_single) return _createOne(plan);
    final trainingDays = plan.days.where((d) => !d.blocked && d.throws > 0).length;
    if (trainingDays == 0) {
      showMacroSnack(context, 'microPlanner.noHayLanzamientosProgramados'.tr, error: true);
      return;
    }
    if (!_withinBalance(plan)) return;
    if (!await _confirmDoubleLoad(plan)) return;
    if (!mounted) return;
    if (!await _confirmIntensity(plan.days)) return;
    if (!mounted) return;
    final warnings = [
      for (final d in plan.days.where((d) => !d.blocked && d.throws > 0))
        ..._availabilityWarnings(d, append: !_replaceExisting),
    ];
    if (!await _confirmAvailability(warnings)) return;
    if (!mounted) return;
    setState(() => _saving = true);
    final result = await _service.save(plan, replaceExisting: _replaceExisting);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!result.ok) {
      showMacroSnack(context, result.error!, error: true);
      return;
    }
    final r = result.data!;
    _dirty = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(r.created > 0 ? Symbols.check_circle_rounded : Symbols.info_rounded,
            color: r.created > 0 ? AppColors.success : AppColors.warning, size: 34),
        title: Text(r.created > 0 ? 'microPlanner.semanaPlanificada'.tr : 'microPlanner.sinSesionesNuevas'.tr),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.created == 1 ? 'microPlanner.creo1Sesion'.tr : 'microPlanner.crearonSesiones'.trParams({'a': '${r.created}'})),
            if (r.replaced > 0) Text('microPlanner.reemplazaronSesionesProgramadas'.trParams({'a': '${r.replaced}'})),
            if (r.skipped.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s8),
              Text('microPlanner.diasSinCambios'.tr, style: TextStyle(fontWeight: FontWeight.w600)),
              for (final s in r.skipped) Text('• $s', style: const TextStyle(fontSize: AppType.bodySm)),
            ],
          ],
        ),
        actions: [
          AppButton.primary(onPressed: () => Navigator.pop(ctx), child: Text('athleteAddDialogs.listo'.tr)),
        ],
      ),
    );
    if (mounted && r.created > 0) Navigator.of(context).pop(true);
  }

  /// Crea la sesión del día elegido (se agrega a las que ya tenga ese día, o
  /// reemplaza la programada si el entrenador lo marcó).
  Future<void> _createOne(MicroPlan plan) async {
    final day = plan.days[_dayIndex];
    if (day.blocked || day.throws == 0) {
      showMacroSnack(context, 'microPlanner.esteDiaNoTiene'.tr, error: true);
      return;
    }
    if (plan.doubleLoadBlocked(day.day)) {
      final dl = plan.doubleLoadFor(day.day)!;
      showMacroSnack(
          context,
          dl.pending
              ? 'microPlanner.seleccionAunNoAutoriza'.trParams({'a': diaDelServidorEnFrase(day.label)})
              : 'microPlanner.estaConPideAutorizacion'.trParams({'a': diaDelServidorEnFrase(day.label), 'b': '${plan.athleteName}', 'c': '${dl.nationalTeamName}'}),
          error: true);
      return;
    }
    if (!_withinBalance(plan)) return;
    if (!await _confirmIntensity([day])) return;
    if (!mounted) return;
    if (!_editing && !await _confirmAvailability(_availabilityWarnings(day, append: !_replaceExisting))) return;
    if (!mounted) return;
    setState(() => _saving = true);
    final result = await _service.save(
      plan,
      replaceExisting: _editing ? false : _replaceExisting,
      onlyDay: day.day,
      append: _editing ? false : !_replaceExisting,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!result.ok) {
      showMacroSnack(context, result.error!, error: true);
      return;
    }
    final r = result.data!;
    if (_editing) {
      _dirty = false;
      showMacroSnack(context, 'microPlanner.sesionActualizadaLanzamientos'.trParams({'a': diaDelServidorEnFrase(day.label), 'b': '${day.throws}'}), success: true);
      Navigator.of(context).pop(true);
      return;
    }
    if (r.created == 0) {
      showMacroSnack(context, r.skipped.isEmpty ? 'microPlanner.noCreoSesion'.tr : r.skipped.first, error: true);
      return;
    }
    _dirty = false;
    showMacroSnack(context, 'microPlanner.sesionCreadaLanzamientos'.trParams({'a': diaDelServidorEnFrase(day.label), 'b': '${day.throws}'}), success: true);
    Navigator.of(context).pop(true);
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: AppScaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          scrolledUnderElevation: 1,
          title: Text(
            plan == null
                ? (widget.title ?? (_editing ? 'microPlanner.editarSesion'.tr : _single ? 'microPlanner.nuevaSesion'.tr : 'mp.planificarSemana'.tr))
                : _single
                    ? '${_editing ? 'Editar sesión' : 'Nueva sesión'} · ${plan.days[_dayIndex].label}'
                    : 'microPlanner.semana'.trParams({'a': '${plan.context.weekNumber}'}),
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm),
          ),
          actions: [
            if (plan != null)
              PopupMenuButton<String>(
                icon: Icon(Symbols.more_vert_rounded, color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                onSelected: (v) {
                  switch (v) {
                    case 'type':
                      _changeTemplate();
                    case 'save':
                      _saveTemplate();
                    case 'reset':
                      _resetTemplate();
                    case 'base':
                      _editBaseVpm();
                    case 'reload':
                      _confirmDiscard().then((ok) {
                        if (ok) _load(type: plan.templateKey);
                      });
                  }
                },
                itemBuilder: (_) => [
                  // Al editar una sesión, el día trae lo que ya tiene: las plantillas no aplican.
                  if (!_editing) ...[
                    _menuItem('type', Symbols.swap_horiz_rounded, 'mp.otraPlantilla'.tr),
                    _menuItem('save', Symbols.bookmark_add_rounded, 'microPlanner.guardarComoMiPlantilla'.trParams({'a': '${plan.templateName}'})),
                    if (plan.templateIsCustom)
                      _menuItem('reset', Symbols.restart_alt_rounded, 'microPlanner.restaurarPlantillaPorDefecto'.tr),
                    const PopupMenuDivider(),
                  ],
                  _menuItem('base', Symbols.tune_rounded, 'microPlanner.cambiarVpmBaseAtleta'.tr),
                  if (!_editing) _menuItem('reload', Symbols.refresh_rounded, 'microPlanner.recalcularDesdePlantilla'.tr),
                ],
              ),
          ],
        ),
        body: Column(
          children: [
            if (_saving || (_loading && plan != null)) LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
            Expanded(child: _body()),
            if (plan != null) _saveBar(plan),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String text) => PopupMenuItem(
        value: value,
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: AppColors.primary),
          title: Text(text),
        ),
      );

  Widget _body() {
    final plan = _plan;
    if (plan == null) {
      if (_loading) {
        return Center(child: CircularProgressIndicator(color: AppColors.primary));
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: MacroCard(
            padding: const EdgeInsets.all(AppSpace.s24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Symbols.cloud_off_rounded, color: AppColors.primary, size: 36),
              const SizedBox(height: AppSpace.s8),
              Text(_error ?? 'microPlanner.noPudoGenerarPlan'.tr, textAlign: TextAlign.center),
              const SizedBox(height: AppSpace.s12),
              AppButton.primary(onPressed: _load, icon: const Icon(Symbols.refresh_rounded, size: 18), child: Text('ic.reintentar'.tr)),
            ]),
          ),
        ),
      );
    }

    return ResponsiveUtils.constrainedContainer(
      maxWidth: 1040,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24),
        children: _single ? _singleDayBody(plan) : _weekBody(plan),
      ),
    );
  }

  Widget? _alertsCard(MicroPlan plan) {
    final a = plan.alerts;
    if (a == null) return null;
    return PlanningAlertsCard(
      alerts: a,
      athleteName: plan.athleteName,
      onApplyLoad: _loadApplied ? null : () => _applyLoad(plan),
      onApplyFocus: _focusApplied ? null : () => _applyFocus(plan),
    );
  }

  /// "Nueva sesión": lo mismo que la semana, solo para el día elegido.
  List<Widget> _singleDayBody(MicroPlan plan) {
    final day = plan.days[_dayIndex];
    final alerts = _alertsCard(plan);
    final sameDay = plan.existing.where((e) => e.day.toLowerCase() == day.day).length;
    return [
      _header(plan),
      const SizedBox(height: AppSpace.s12),
      if (alerts != null) ...[alerts, const SizedBox(height: AppSpace.s12)],
      if (plan.macroLoad != null) ...[MacroLoadCard(load: plan.macroLoad!, day: day), const SizedBox(height: AppSpace.s12)],
      _contextCard(plan),
      const SizedBox(height: AppSpace.s12),
      _vpmCard(plan),
      const SizedBox(height: AppSpace.s12),
      _balanceCard(plan),
      const SizedBox(height: AppSpace.s20),
      MacroSectionTitle(
        title: '${diaDelServidor(day.label)}${day.date == null ? '' : ' · ${MacroStyle.date(day.date!)}'}',
        icon: Symbols.today_rounded,
        subtitle: _editing
            ? 'microPlanner.cambiaVolumenEjerciciosSus'.tr
            : sameDay > 0
                ? (sameDay == 1 ? 'mp.yaHay1' : 'mp.yaHayN').trParams({'a': '$sameDay'})
                : 'microPlanner.ajustaVolumenEjerciciosSesion'.tr,
      ),
      // Días de entrenamiento del atleta: aviso si este día no puede o ya está lleno.
      if (!_editing)
      for (final w in _availabilityWarnings(day, append: !_replaceExisting))
        Container(
          margin: const EdgeInsets.only(bottom: AppSpace.s8),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
          ),
          child: Row(children: [
            Icon(Symbols.warning_amber_rounded, color: AppColors.warning, size: 20),
            const SizedBox(width: AppSpace.s8),
            Expanded(child: Text(w, style: const TextStyle(fontSize: AppType.label))),
          ]),
        ),
      if (plan.doubleLoadFor(day.day) case final dl?) ...[_doubleLoadCard(plan, day, dl), const SizedBox(height: AppSpace.s8)],
      _dayEditor(plan, day),
    ];
  }

  List<Widget> _weekBody(MicroPlan plan) {
    final alerts = _alertsCard(plan);
    return [
          _header(plan),
          const SizedBox(height: AppSpace.s12),
          if (alerts != null) ...[alerts, const SizedBox(height: AppSpace.s12)],
          if (plan.macroLoad != null) ...[
            MacroLoadCard(load: plan.macroLoad!, day: plan.days[_dayIndex]),
            const SizedBox(height: AppSpace.s12),
          ],
          _contextCard(plan),
          const SizedBox(height: AppSpace.s12),
          _vpmCard(plan),
          const SizedBox(height: AppSpace.s12),
          _balanceCard(plan),
          for (final n in plan.sequenceNotes) _warningLine(n),
          if (plan.doubleLoad.isNotEmpty) ...[const SizedBox(height: AppSpace.s12), _doubleLoadSummary(plan)],
          const SizedBox(height: AppSpace.s20),
          Row(children: [
            Expanded(
              child: MacroSectionTitle(
                title: 'ic.sesionesSemana'.tr,
                icon: Symbols.view_week_rounded,
                subtitle: 'microPlanner.tocaDiaParaAjustar'.tr,
              ),
            ),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text('microPlanner.porNumero'.tr)),
                ButtonSegment(value: false, label: Text('teamMacrocycle.calendario'.tr)),
              ],
              selected: {_bySequence},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _bySequence = v.first),
            ),
          ]),
          _daySelector(plan),
          const SizedBox(height: AppSpace.s8),
          _dayMarkBar(plan, plan.days[_dayIndex]),
          if (plan.doubleLoadFor(plan.days[_dayIndex].day) case final dl?) _doubleLoadCard(plan, plan.days[_dayIndex], dl),
          const SizedBox(height: AppSpace.s8),
          _dayEditor(plan, plan.days[_dayIndex]),
          const SizedBox(height: AppSpace.s20),
          MacroSectionTitle(
            title: 'microPlanner.resumenSemana'.tr,
            icon: Symbols.table_chart_rounded,
            subtitle: 'microPlanner.lanzamientosPorComponenteDia'.tr,
          ),
          _weekSummary(plan),
    ];
  }

  // ── Encabezado y contexto ─────────────────────────────────────────

  /// Qué significa el tipo de semana para planificar.
  static String? _typeHint(MicrocycleType t) => switch (t) {
        MicrocycleType.choque => 'microPlanner.volumenAltoAlternaDias'.tr,
        MicrocycleType.competitivo =>
          'microPlanner.semanaCompetitivaFocoEs'.tr,
        MicrocycleType.transitorio => 'microPlanner.transicionDespuesCompetirDescarg'.tr,
        MicrocycleType.descarga => 'microPlanner.descargaBajaVolumenPara'.tr,
        MicrocycleType.recuperacion => 'microPlanner.recuperacionRegeneracionDespuesC'.tr,
        MicrocycleType.activacion => 'microPlanner.previaCompetenciaVolumenModerado'.tr,
        MicrocycleType.estabilizacion => 'microPlanner.estabilizacionConsolidaLoTrabaja'.tr,
        MicrocycleType.intensidad =>
          'microPlanner.intensidadMenosLanzamientosMas'.tr,
        MicrocycleType.evaluacion => 'microPlanner.semanaEvaluacionMarcaDia'.tr,
        _ => null,
      };

  Widget _header(MicroPlan plan) {
    final c = plan.context;
    final type = MicrocycleType.parse(c.microcycleType);
    final hint = _typeHint(type);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _headerCard(plan, c, type),
      if (hint != null)
        Container(
          margin: const EdgeInsets.only(top: AppSpace.s8),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: (type == MicrocycleType.competitivo ? AppColors.warning : AppColors.primary).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border(
                left: BorderSide(
                    color: type == MicrocycleType.competitivo ? AppColors.warning : AppColors.primary, width: 4)),
          ),
          child: Text('${type.label}: $hint', style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600)),
        ),
    ]);
  }

  Widget _headerCard(MicroPlan plan, MicroPlanContext c, MicrocycleType type) {
    return MacroHeader(
      title: 'microPlanner.semana2'.trParams({'a': '${c.weekNumber}', 'b': '${type.label}'}),
      subtitle: [
        if (plan.athleteName.isNotEmpty) plan.athleteName,
        if (c.startDate != null && c.endDate != null) MacroStyle.range(c.startDate!, c.endDate!),
      ].join(' · '),
      icon: Symbols.event_note_rounded,
      chips: [
        MacroHeaderChip(icon: Symbols.timeline_rounded, label: 'microPlanner.semana3'.trParams({'a': '${c.weekNumber}', 'b': '${c.totalWeeks}'})),
        if ((c.periodName ?? '').isNotEmpty) MacroHeaderChip(icon: Symbols.flag_rounded, label: c.periodName!),
        if ((c.mesocycleName ?? '').isNotEmpty)
          MacroHeaderChip(
            icon: Symbols.layers_rounded,
            label: c.mesocycleWeeks > 0
                ? '${c.mesocycleName} · ${c.weekInMesocycle}/${c.mesocycleWeeks}'
                : c.mesocycleName!,
          ),
        if (c.hasPeakPerformance)
          MacroHeaderChip(icon: Symbols.trending_up_rounded, label: 'microPlanner.picoRendimiento'.tr, highlight: true),
        MacroHeaderChip(
          icon: Symbols.description_rounded,
          label: (plan.templateIsCustom ? 'mp.plantillaTuya' : 'mp.plantilla').trParams({'a': plan.templateName}),
        ),
      ],
    );
  }

  Widget _contextCard(MicroPlan plan) {
    final c = plan.context;
    if (c.focus == null && c.notes.isEmpty && c.events.isEmpty) return const SizedBox.shrink();
    return MacroCard(
      accent: AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Symbols.explore_rounded, color: AppColors.primary, size: 18),
            SizedBox(width: AppSpace.s8),
            Text('microPlanner.dondeEstasMacrociclo'.tr, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
          ]),
          if (c.focus != null) ...[
            const SizedBox(height: AppSpace.s8),
            MacroTag(label: 'microPlanner.enfoque'.trParams({'a': '${c.focus}'}), color: AppColors.chart2, icon: Symbols.center_focus_strong_rounded),
          ],
          for (final e in c.events) ...[
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              Icon(_eventIcon(e.type), size: 16, color: MacroStyle.event(EventType.parse(e.type))),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  '${e.name}${e.startDate == null ? '' : ' · ${MacroStyle.date(e.startDate!)}'}'
                  '${e.endDate != null && e.startDate != null && e.endDate!.difference(e.startDate!).inDays > 0 ? ' – ${MacroStyle.date(e.endDate!)}' : ''}',
                  style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ],
          for (final n in c.notes) ...[
            const SizedBox(height: AppSpace.s8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s2),
                child: Icon(Symbols.info_rounded, size: 15, color: AppColors.textSecondary),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(child: Text(n, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))),
            ]),
          ],
        ],
      ),
    );
  }

  static IconData _eventIcon(String type) => switch (type.toLowerCase()) {
        'competencia' => Symbols.emoji_events_rounded,
        'evaluacion' => Symbols.assignment_rounded,
        'descanso' => Symbols.hotel_rounded,
        'concentracion' => Symbols.groups_rounded,
        'campus' => Symbols.school_rounded,
        _ => Symbols.event_rounded,
      };

  // ── VPM ───────────────────────────────────────────────────────────

  Widget _vpmCard(MicroPlan plan) {
    final v = plan.vpm;
    final edited = plan.weekVpm != v.calculated;
    Widget factor(String label, String value, {String? caption}) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s2),
            Text(value, style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
            if (caption != null)
              Text(caption, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
        );
    final op = Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.s6),
      child: Text('×', style: TextStyle(fontSize: AppType.titleSm, color: AppColors.textSecondary)),
    );

    return MacroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Symbols.speed_rounded, color: AppColors.primary, size: 18),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text('microPlanner.vpmVolumenMaximoPractica'.tr,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
            ),
            TextButton(onPressed: _editBaseVpm, child: Text('microPlanner.vpmBase'.tr)),
            IconButton(
              tooltip: 'microPlanner.pruebaTiempo10Bolas'.tr,
              icon: Icon(Symbols.timer_rounded, color: AppColors.primary),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ThrowTimeScreen(athleteId: plan.athleteId, athleteName: plan.athleteName),
                ));
                // Recalcula con el nuevo VPM si no hay cambios sin guardar.
                if (mounted && !_dirty) _load();
              },
            ),
          ]),
          const SizedBox(height: AppSpace.s4),
          Text('microPlanner.lanzamientosSesion100Cada'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s12),
          if (plan.macroLoad?.matches == true && !v.isOverride)
            // El VPM sale de la distribución del macrociclo para esta semana.
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              factor('microPlanner.sesionReferencia'.tr, '${plan.macroLoad!.sessionMinutes} min', caption: 'microPlanner.perfilAtleta'.tr),
              op,
              factor(
                'microPlanner.lanzamientosMacro'.tr,
                '${(plan.macroLoad!.items.where((i) => i.isThrows).fold<double>(0, (a, i) => a + i.percent) * 100).round()} %',
                caption: 'microPlanner.fEspecificaTecnicaTactica'.tr,
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.s6),
                child: Text('÷', style: TextStyle(fontSize: AppType.titleSm, color: AppColors.textSecondary)),
              ),
              factor('microPlanner.tiempoPorBola'.tr, '${plan.macroLoad!.secondsPerBall!.toStringAsFixed(1)} s',
                  caption: 'microPlanner.prueba10Bolas'.tr),
            ])
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              factor('microPlanner.baseAtleta'.tr, '${v.base}', caption: v.baseSource),
              op,
              factor('mp.etapa'.tr, '${(v.stageFactor * 100).round()} %', caption: v.stageLabel),
              op,
              factor('microPlanner.progresion'.tr, '${(v.progressionFactor * 100).round()} %',
                  caption: v.progressionFactor < 1 ? 'microPlanner.semanaCargaProgresiva'.tr : 'microPlanner.sinAjuste'.tr),
            ]),
          const Divider(height: 24),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('microPlanner.vpmEstaSemana'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                Text('microPlanner.lanzamientos'.trParams({'a': '${plan.weekVpm}'}),
                    style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.bold, color: AppColors.primary)),
                if (edited || v.isOverride)
                  Text('microPlanner.calculadoAjustadoMano'.trParams({'a': '${v.calculated}'}),
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.warning)),
              ]),
            ),
            AppButton.secondary(onPressed: _editWeekVpm, icon: const Icon(Symbols.edit_rounded, size: 16), child: Text('microPlanner.ajustar'.tr)),
          ]),
        ],
      ),
    );
  }

  // ── Selector de días ──────────────────────────────────────────────

  Widget _daySelector(MicroPlan plan) {
    return SizedBox(
      // Alto holgado para las tres líneas (día, lanzamientos, fecha o %).
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: plan.days.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.s8),
        itemBuilder: (context, i) {
          final d = plan.days[i];
          final selected = i == _dayIndex;
          final rest = d.blocked || d.throws == 0;
          final a = _availability;
          // El atleta indicó que no puede entrenar este día.
          final unavailable = a != null && a.availability.isSet && !a.availability.day(_dayNumber(d.day)).available;
          return InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => setState(() => _dayIndex = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 86,
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s6, horizontal: AppSpace.s6),
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryFill : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: selected ? AppColors.primary : AppColors.border),
              ),
              // FittedBox: si el texto del sistema es más grande, el contenido se
              // reduce en lugar de desbordarse.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (unavailable) ...[
                      Icon(Symbols.block_rounded, size: 12, color: selected ? AppColors.white : AppColors.warning),
                      const SizedBox(width: AppSpace.s2),
                    ],
                    if (d.mark != null) ...[
                      Icon(d.isHoliday ? Symbols.beach_access_rounded : Symbols.emoji_events_rounded,
                          size: 12, color: selected ? AppColors.white : AppColors.chart5),
                      const SizedBox(width: AppSpace.s2),
                    ],
                    if (plan.doubleLoadFor(d.day) case final dl?) ...[
                      Icon(_doubleLoadIcon(dl), size: 12, color: selected ? AppColors.white : _doubleLoadColor(dl)),
                      const SizedBox(width: AppSpace.s2),
                    ],
                    Text(_bySequence && d.sequence != null ? 'microPlanner.dia'.trParams({'a': '${d.sequence}'}) : diaDelServidorCorto(d.label),
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: selected ? AppColors.white : AppColors.textPrimary)),
                  ]),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    d.mark != null && d.throws == 0
                        ? (d.isHoliday ? 'mp.festivo'.tr : d.mark == 'evaluacion' ? 'tablero.evaluacion'.tr : 'mp.partido'.tr)
                        : d.blocked
                            ? 'ic.tipoEvento'.tr
                            : (rest ? 'mp.libre'.tr : '${d.throws}'),
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? AppColors.white
                          : d.blocked
                              ? AppColors.warning
                              : (rest ? AppColors.iconMuted : AppColors.primary),
                    ),
                  ),
                  Text(
                    _bySequence && d.sequence != null
                        ? '${diaDelServidorCorto(d.label)}${d.date == null ? '' : ' ${d.date!.day}/${d.date!.month}'}'
                        : rest
                            ? (d.date == null ? '' : '${d.date!.day}/${d.date!.month}')
                            : '${(d.throws * 100 / (plan.weekVpm == 0 ? 1 : plan.weekVpm)).round()} %',
                    style: TextStyle(fontSize: AppType.caption, color: selected ? AppColors.onColorMuted : AppColors.textSecondary),
                  ),
                ],
              ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Editor del día ────────────────────────────────────────────────

  Widget _dayEditor(MicroPlan plan, MicroPlanDay day) {
    final pct = plan.weekVpm == 0 ? 0.0 : day.throws / plan.weekVpm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MacroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      '${diaDelServidor(day.label)}${day.date == null ? '' : ' ${day.date!.day}/${day.date!.month}'}',
                      style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold),
                    ),
                    Text('microPlanner.lanzamientosVpm'.trParams({'a': '${day.throws}', 'b': '${(pct * 100).round()}'}),
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ]),
                ),
                if (!day.blocked) ...[
                  // Hora (opcional): ordena varias sesiones del mismo día.
                  ActionChip(
                    avatar: Icon(Symbols.schedule_rounded, size: 16, color: AppColors.primary),
                    label: Text(day.scheduledTime ?? 'microPlanner.hora'.tr),
                    backgroundColor: AppColors.primary10,
                    side: BorderSide.none,
                    onPressed: () async {
                      final parts = (day.scheduledTime ?? '').split(':');
                      final initial = parts.length == 2
                          ? TimeOfDay(hour: int.tryParse(parts[0]) ?? 8, minute: int.tryParse(parts[1]) ?? 0)
                          : const TimeOfDay(hour: 8, minute: 0);
                      final t = await showTimePicker(
                        context: context,
                        initialTime: initial,
                        helpText: 'microPlanner.horaSesion'.tr,
                        builder: (ctx, child) => MediaQuery(
                          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
                          child: child!,
                        ),
                      );
                      if (t == null) return;
                      day.scheduledTime =
                          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                      _changed();
                    },
                  ),
                  const SizedBox(width: AppSpace.s6),
                ],
                if (!day.blocked)
                  ActionChip(
                    avatar: Icon(Symbols.timer_rounded, size: 16, color: AppColors.primary),
                    label: Text('microPlanner.min'.trParams({'a': '${day.duration}'})),
                    backgroundColor: AppColors.primary10,
                    side: BorderSide.none,
                    onPressed: () async {
                      final v = await _askNumber(title: 'microPlanner.duracionSesion'.tr, label: 'microPlanner.minutos'.tr, initial: day.duration);
                      if (v != null && v > 0) {
                        day.duration = v;
                        _changed();
                      }
                    },
                  ),
              ]),
              if (day.note != null) ...[
                const SizedBox(height: AppSpace.s8),
                Container(
                  padding: const EdgeInsets.all(AppSpace.s8),
                  decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Row(children: [
                    Icon(day.blocked ? Symbols.event_busy_rounded : Symbols.info_rounded,
                        size: 18, color: AppColors.warning),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(day.note!,
                          style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              ],
              if (!day.blocked) ...[
                const SizedBox(height: AppSpace.s12),
                Row(children: [
                  Text('microPlanner.volumen'.tr, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600)),
                  Expanded(
                    child: Slider(
                      value: (pct * 100).clamp(0.0, 100.0).toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: AppColors.primary,
                      label: '${(pct * 100).round()} %',
                      onChanged: (v) => setState(() {
                        day.setVolume(plan.weekVpm, v / 100);
                        _dirty = true;
                      }),
                      onChangeEnd: (_) => _confirmDayVolume(plan, day),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text('${(pct * 100).round()} %',
                        textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ]),
                if (_offMacro(plan, day)) _offMacroBanner(plan, day),
                const SizedBox(height: AppSpace.s12),
                // Intensidad que espera el entrenador (se cruza con el RPE del atleta).
                IntensityPicker(
                  value: day.plannedRpe,
                  calibration: _calib,
                  athleteName: plan.athleteName,
                  onChanged: (v) => setState(() {
                    day.plannedRpe = v;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: AppSpace.s12),
                AppButton.secondary(onPressed: () => _editDaySetup(day), icon: const Icon(Symbols.tune_rounded, size: 18), child: Text('microPlanner.montajeDiaModalidadCajon'.tr)),
              ],
            ],
          ),
        ),
        if (!day.blocked) ...[
          for (final c in day.components) ...[
            const SizedBox(height: AppSpace.s8),
            _componentCard(plan, day, c),
          ],
          const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
            AppButton.secondary(
              onPressed: () => _openBank(plan, day),
              icon: const Icon(Symbols.local_library_rounded, size: 18),
              child: Text('microPlanner.agregarBancoEjercicios'.tr),
            ),
            AppButton.secondary(onPressed: () => _addCustomBlock(day), icon: const Icon(Symbols.add_box_rounded, size: 18), child: Text('microPlanner.agregarBloqueEntrenamiento'.tr)),
          ]),
        ],
      ],
    );
  }

  static bool _isCustom(MicroPlanComponent c) => c.key.startsWith('bloque-');

  /// "Precisión al jack" → "PAJ".
  static String _abbr(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final code = words.take(3).map((w) => w[0].toUpperCase()).join();
    return code.isEmpty ? 'B' : code;
  }

  /// Pide nombre y lanzamientos de un ejercicio (y el nombre del bloque si [askBlock]).
  Future<(String?, String, int)?> _askExercise({required bool askBlock}) async {
    final block = TextEditingController();
    final exercise = TextEditingController();
    final throws = TextEditingController(text: '6');
    final result = await showDialog<(String?, String, int)>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text(askBlock ? 'microPlanner.nuevoBloque'.tr : 'microPlanner.nuevoEjercicio'.tr),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (askBlock) ...[
              TextField(
                controller: block,
                autofocus: true,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: 'microPlanner.nombreBloque'.tr,
                  hintText: 'microPlanner.ejCalentamientoTecnico'.tr,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpace.s6),
            ],
            TextField(
              controller: exercise,
              autofocus: !askBlock,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: 'microPlanner.ejercicio'.tr,
                hintText: 'microPlanner.ejPrecisionJack'.tr,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpace.s6),
            TextField(
              controller: throws,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'sx.lanzamientos'.tr, border: OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () {
              final b = block.text.trim();
              final e = exercise.text.trim();
              final t = int.tryParse(throws.text.trim()) ?? 0;
              if ((askBlock && b.isEmpty) || e.isEmpty || t <= 0) return;
              Navigator.pop(ctx, (askBlock ? b : null, e, t));
            }, child: Text('eq.agregar'.tr)),
        ],
      ),
    );
    block.dispose();
    exercise.dispose();
    throws.dispose();
    return result;
  }

  /// Abre el banco de ejercicios para agregar ejercicios a los días de la semana.
  Future<void> _openBank(MicroPlan plan, MicroPlanDay day) async {
    final i = plan.days.indexOf(day);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExerciseBankScreen(
        plan: plan,
        initialDayIndex: i < 0 ? _dayIndex : i,
        onAdd: (e, d, throws) => _addFromBank(d, e, throws),
      ),
    ));
    if (mounted) setState(() {});
  }

  /// Agrega un ejercicio del banco al día con sus valores por defecto. Si el
  /// componente ya tiene ese ejercicio, le suma los lanzamientos. El día
  /// conserva su total (se descuenta de los otros bloques).
  void _addFromBank(MicroPlanDay day, BankExercise e, int throws) {
    final before = day.throws;
    var c = day.components.where((x) => x.key == e.componentKey).firstOrNull;
    if (c == null) {
      c = MicroPlanComponent(key: e.componentKey, name: e.componentName, percent: 0, sections: []);
      day.components.add(c);
    }
    final existing = c.sections.where((s) => s.code.toUpperCase() == e.code.toUpperCase()).firstOrNull;
    if (existing != null) {
      existing.throws += throws;
    } else {
      final base = e.setup;
      c.sections.add(MicroPlanSection(
        code: e.code,
        name: e.name,
        throws: throws,
        weight: 0,
        ownDiagonal: day.ownDiagonal,
        setup: base.isEmpty ? SectionSetup.empty : base,
        throwsPerSet: e.isOpenGoal ? null : e.throwsPerSet,
        goalMode: e.goalMode,
        minHitsPerSet: e.isOpenGoal ? null : e.minHitsPerSet,
        targetHits: e.isOpenGoal ? e.targetHits : null,
        playJson: e.playJson,
      ));
    }
    _dirty = true;
    if (before > 0 && day.components.any((x) => !identical(x, c) && x.throws > 0)) {
      day.rebalanceComponent(c, c.throws, keepTotal: before);
    }
    if (mounted) setState(() {});
  }

  Future<void> _addCustomBlock(MicroPlanDay day) async {
    final r = await _askExercise(askBlock: true);
    if (r == null || !mounted) return;
    final (block, exercise, throws) = r;
    if (day.components.any((c) => c.name.toLowerCase() == block!.toLowerCase())) {
      showMacroSnack(context, 'microPlanner.yaHayBloqueCon'.tr, error: true);
      return;
    }
    final before = day.throws;
    final c = MicroPlanComponent(
      key: 'bloque-${DateTime.now().millisecondsSinceEpoch}',
      name: block!,
      percent: 0,
      sections: [
        MicroPlanSection(code: _abbr(exercise), name: exercise, throws: throws, weight: 0, ownDiagonal: day.ownDiagonal),
      ],
    );
    setState(() {
      day.components.add(c);
      _dirty = true;
    });
    _keepDayTotal(day, c, before);
  }

  /// Tras agregar lanzamientos a [c], los descuenta de los otros bloques para
  /// que el día conserve [before] (el total que da el macro).
  void _keepDayTotal(MicroPlanDay day, MicroPlanComponent c, int before) {
    if (before <= 0 || day.throws == before) return;
    final added = day.throws - before;
    final r = day.rebalanceComponent(c, c.throws, keepTotal: before);
    setState(() => _dirty = true);
    if (r == RebalanceResult.noPeers) {
      showMacroSnack(context, 'microPlanner.lanzamientosYaNoCoincide'.trParams({'a': diaDelServidor(day.label), 'b': '${day.throws}'}), error: true);
    } else {
      showMacroSnack(context,
          'microPlanner.descontaronLanzamientosOtrosBloq'.trParams({'a': '$added', 'b': '$before'}));
    }
  }

  Future<void> _addCustomExercise(MicroPlanDay day, MicroPlanComponent c) async {
    final r = await _askExercise(askBlock: false);
    if (r == null || !mounted) return;
    final (_, exercise, throws) = r;
    final before = day.throws;
    setState(() {
      c.sections.add(
          MicroPlanSection(code: _abbr(exercise), name: exercise, throws: throws, weight: 0, ownDiagonal: day.ownDiagonal));
      _dirty = true;
    });
    _keepDayTotal(day, c, before);
  }

  Widget _componentCard(MicroPlan plan, MicroPlanDay day, MicroPlanComponent c) {
    final color = componentColor(c.key);
    final share = day.throws == 0 ? 0.0 : c.throws / day.throws;
    return MacroCard(
      accent: color,
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s8),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          initiallyExpanded: c.throws > 0,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(componentIcon(c.key), color: color, size: 19),
          ),
          title: Row(children: [
            Flexible(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body))),
            if (plan.alerts?.focusComponents.contains(c.key) == true) ...[
              const SizedBox(width: AppSpace.s6),
              MacroTag(label: 'microPlanner.reforzar'.tr, color: AppColors.chart3, icon: Symbols.center_focus_strong_rounded),
            ],
          ]),
          subtitle: Text(
              'microPlanner.lanzamientosDia'.trParams({'a': '${c.throws}', 'b': '${(share * 100).round()}', 'c': '${_macroExpected(plan, day, c)}'}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          children: [
            Row(children: [
              Text('microPlanner.volumen'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              Expanded(
                child: Slider(
                  // El máximo es el total del día: lo que se le sube al bloque se
                  // descuenta de los otros y el día conserva lo que da el macro.
                  value: c.throws.clamp(0, day.throws < 1 ? 1 : day.throws).toDouble(),
                  min: 0,
                  max: (day.throws < 1 ? 1 : day.throws).toDouble(),
                  activeColor: color,
                  label: '${c.throws}',
                  onChanged: day.components.where((o) => !identical(o, c) && o.sections.isNotEmpty).isEmpty
                      ? null
                      : (v) => setState(() {
                            day.rebalanceComponent(c, v.round());
                            _dirty = true;
                          }),
                ),
              ),
            ]),
            if (day.components.where((o) => !identical(o, c) && o.sections.isNotEmpty).isEmpty)
              Padding(
                padding: EdgeInsets.only(bottom: AppSpace.s4),
                child: Text('microPlanner.unicoBloqueDiaSu'.tr,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              )
            else
              Padding(
                padding: EdgeInsets.only(bottom: AppSpace.s4),
                child: Text('microPlanner.loLeSubasBajes'.tr,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ),
            for (final s in c.sections) _sectionRow(plan, day, c, s, color),
            if (_isCustom(c))
              Row(children: [
                TextButton.icon(
                  onPressed: () => _addCustomExercise(day, c),
                  icon: const Icon(Symbols.add_rounded, size: 18),
                  label: Text('microPlanner.ejercicio'.tr),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    final before = day.throws;
                    final freed = c.throws;
                    setState(() {
                      day.components.remove(c);
                      // Sus lanzamientos pasan a los otros bloques: el día conserva su total.
                      if (freed > 0 && day.throws > 0) day.scaleTo(before);
                      _dirty = true;
                    });
                    if (freed > 0 && day.throws == before) {
                      showMacroSnack(context, 'microPlanner.susLanzamientosRepartieronEntre'.trParams({'a': '$freed'}));
                    }
                  },
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  icon: const Icon(Symbols.delete_outline_rounded, size: 18),
                  label: Text('microPlanner.quitarBloque'.tr),
                ),
              ]),
            const SizedBox(height: AppSpace.s4),
          ],
        ),
      ),
    );
  }

  Widget _sectionRow(MicroPlan plan, MicroPlanDay day, MicroPlanComponent c, MicroPlanSection s, Color color) {
    final step = c.isTwoByOne ? 2 : 1;
    final eff = _eff?.find(componentKey: c.key, code: s.code, name: s.name);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 46,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Text(s.code, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: color)),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(s.name, style: const TextStyle(fontSize: AppType.bodySm))),
              const SizedBox(width: AppSpace.s6),
              EffectivenessBadge(
                item: eff,
                distance: s.setup.distance,
                loading: _effLoading,
                onTap: () => _showEffectiveness(c, s),
              ),
            ]),
            const SizedBox(height: AppSpace.s2),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => _editSetup(s),
              child: s.setup.isEmpty
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpace.s2),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Symbols.tune_rounded, size: 14, color: AppColors.primary),
                        SizedBox(width: AppSpace.s4),
                        Text('microPlanner.definirMontaje'.tr,
                            style: TextStyle(fontSize: AppType.caption, color: AppColors.primary, fontWeight: FontWeight.w600)),
                      ]),
                    )
                  : SectionSetupChips(setup: s.setup, throws: s.throws),
            ),
            if (s.throws > 0) ...[
              const SizedBox(height: AppSpace.s4),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
                if (!s.isOpenGoal) _setsChip(plan, day, c, s),
                _goalChip(plan, c, s),
              ]),
            ],
          ]),
        ),
        _stepper(
          value: s.throws,
          step: step,
          onChanged: (v) => _setSectionThrows(plan, day, c, s, v),
          onTapValue: () async {
            final v = await _askNumber(
              title: s.name,
              label: 'sx.lanzamientos'.tr,
              initial: s.throws,
              help: (c.isTwoByOne ? '${'mp.dosPorUno'.tr} ' : '') + 'mp.diferenciaCompensa'.tr,
            );
            if (v != null && v >= 0) await _setSectionThrows(plan, day, c, s, v);
          },
        ),
      ]),
    );
  }

  // ── Tandas ────────────────────────────────────────────────────────

  /// "▦ 5 tandas de 10 ▾": cómo se divide el ejercicio para el atleta.
  Widget _setsChip(MicroPlan plan, MicroPlanDay day, MicroPlanComponent c, MicroPlanSection s) {
    final sets = s.sets(plan.defaultThrowsPerSet, unit: c.isTwoByOne ? 2 : 1);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => _editSetSize(plan, day, c, s),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Symbols.view_week_rounded, size: 13, color: AppColors.primary),
          const SizedBox(width: AppSpace.s4),
          Text(setsLabel(sets),
              style: TextStyle(fontSize: AppType.caption, color: AppColors.primary, fontWeight: FontWeight.w700)),
          Icon(Symbols.arrow_drop_down_rounded, size: 16, color: AppColors.primary),
        ]),
      ),
    );
  }

  // ── Meta del ejercicio ────────────────────────────────────────────

  /// Efectividad del atleta en este ejercicio (0..1) o null si no hay datos.
  double? _average(MicroPlan plan, MicroPlanSection s) =>
      s.code.isEmpty ? null : plan.exerciseAverages[s.code.toUpperCase()];

  /// "🎯 Meta 6/10", "🎯 Solo aciertos: 5" o "🎯 Sin meta".
  Widget _goalChip(MicroPlan plan, MicroPlanComponent c, MicroPlanSection s) {
    final size = s.sets(plan.defaultThrowsPerSet, unit: c.isTwoByOne ? 2 : 1).first;
    final avg = _average(plan, s);
    final low = !s.isOpenGoal &&
        (s.minHitsPerSet ?? 0) > 0 &&
        avg != null &&
        (s.minHitsPerSet! / size) < avg - 0.005;
    final text = s.isOpenGoal
        ? 'mp.soloAciertosN'.trParams({'a': '${s.targetHits}'})
        : (s.minHitsPerSet ?? 0) > 0
            ? 'mp.metaFrac'.trParams({'a': '${s.minHitsPerSet}', 'b': '$size'})
            : 'microPlanner.sinMeta'.tr;
    final color = low ? AppColors.warning : (text == 'microPlanner.sinMeta'.tr ? AppColors.textSecondary : AppColors.success);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => _editGoal(plan, c, s),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(low ? Symbols.warning_amber_rounded : Symbols.flag_rounded, size: 13, color: color),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.caption, color: color, fontWeight: FontWeight.w700)),
          Icon(Symbols.arrow_drop_down_rounded, size: 16, color: color),
        ]),
      ),
    );
  }

  /// Hoja de la meta: volumen + aciertos mínimos por tanda, o "solo aciertos" con tope.
  Future<void> _editGoal(MicroPlan plan, MicroPlanComponent c, MicroPlanSection s) async {
    final unit = c.isTwoByOne ? 2 : 1;
    final avg = _average(plan, s);
    var open = s.isOpenGoal;
    var minHits = s.minHitsPerSet ?? 0;
    var target = s.targetHits ?? (s.throws >= 5 ? 5 : s.throws);
    var cap = s.throws;
    final ok = await showAppModal<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        // Tamaño de tanda que tendría en modo volumen (la meta es por tanda).
        final size = splitSets(s.throws, s.throwsPerSet ?? plan.defaultThrowsPerSet ?? 0, unit: unit).first;
        if (minHits > size) minHits = size;
        final goalPct = size == 0 ? 0.0 : minHits / size;
        final low = !open && minHits > 0 && avg != null && goalPct < avg - 0.005;
        Widget stepper(String label, int value, int min, int max, ValueChanged<int> onChanged) => Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: Row(children: [
                Expanded(child: Text(label, style: const TextStyle(fontSize: AppType.bodySm))),
                IconButton.filledTonal(tooltip: 'teamTrainingSettings.restar'.tr,
                  onPressed: value > min ? () => setSheet(() => onChanged(value - 1)) : null,
                  icon: const Icon(Symbols.remove_rounded),
                ),
                SizedBox(
                  width: 44,
                  child: Text('$value',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
                ),
                IconButton.filledTonal(tooltip: 'teamTrainingSettings.sumar'.tr,
                  onPressed: value < max ? () => setSheet(() => onChanged(value + 1)) : null,
                  icon: const Icon(Symbols.add_rounded),
                ),
              ]),
            );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('microPlanner.metaEjercicio'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.s2),
              Text('${s.code.isEmpty ? '' : '${s.code} · '}${s.name}',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text('microPlanner.volumenAciertos'.tr)),
                  ButtonSegment(value: true, label: Text('microPlanner.soloAciertos'.tr)),
                ],
                selected: {open},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setSheet(() => open = v.first),
              ),
              if (!open) ...[
                stepper('microPlanner.aciertosMinimosPorTanda'.trParams({'a': '$size'}), minHits, 0, size, (v) => minHits = v),
                const SizedBox(height: AppSpace.s6),
                Text(
                  minHits == 0
                      ? 'microPlanner.sinMetaAtletaSolo'.tr
                      : 'mp.metaPct'.trParams({'a': '${(goalPct * 100).round()}'}) +
                          (avg == null ? '' : ' · ${'mp.promedioEn'.trParams({'a': s.code, 'b': '${(avg * 100).round()}'})}'),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
                if (low) ...[
                  const SizedBox(height: AppSpace.s8),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s8),
                    decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Text(
                      'microPlanner.metaEstaPorDebajo'.trParams({'a': '${(avg * 100).round()}', 'b': '${(avg * size).ceil()}', 'c': '$size', 'd': '${((avg + 0.02) * size).ceil().clamp(0, size)}', 'e': '$size'}),
                      style: const TextStyle(fontSize: AppType.label),
                    ),
                  ),
                ],
              ] else ...[
                stepper('mp.aciertosPedidos'.tr, target, 1, cap, (v) => target = v),
                stepper('microPlanner.topeLanzamientos'.tr, cap, target, 500, (v) => cap = v),
                const SizedBox(height: AppSpace.s6),
                Text(
                  'mp.lanzaHasta'.trParams({'a': '$target', 'b': '$cap'}) +
                      (avg == null
                          ? ''
                          : ' ${'mp.suPromedio'.trParams({'a': s.code, 'b': '${(avg * 100).round()}', 'c': '${(target / (avg <= 0 ? 1 : avg)).ceil()}'})}'),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: AppSpace.s16),
              SizedBox(
                width: double.infinity,
                child: AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('athleteAddDialogs.listo'.tr)),
              ),
            ]),
          ),
        );
      }),
    );
    if (ok != true || !mounted) return;
    setState(() {
      if (open) {
        s.goalMode = 'aciertos';
        s.targetHits = target;
        s.minHitsPerSet = null;
        s.throws = cap;
      } else {
        s.goalMode = minHits > 0 ? 'volumen' : null;
        s.minHitsPerSet = minHits > 0 ? minHits : null;
        s.targetHits = null;
      }
    });
    _changed();
  }

  /// Hoja para elegir los lanzamientos por tanda del ejercicio (o de todo el día).
  Future<void> _editSetSize(MicroPlan plan, MicroPlanDay day, MicroPlanComponent c, MicroPlanSection s) async {
    final unit = c.isTwoByOne ? 2 : 1;
    final team = plan.defaultThrowsPerSet;
    final current = s.setSize(team);
    final options = <int>{5, 10, 15, 20, if (team != null && team > 0) team, if (current > 0) current}.toList()..sort();
    var selected = current;
    var allDay = false;
    final picked = await showAppModal<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget option(int size, String title) {
            final on = selected == size;
            final sets = splitSets(s.throws, size, unit: unit);
            return Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => setSheet(() => selected = size),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
                  decoration: BoxDecoration(
                    color: on ? AppColors.primary.withValues(alpha: 0.06) : null,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: on ? AppColors.primary : AppColors.border, width: on ? 2 : 1.5),
                  ),
                  child: Row(children: [
                    SizedBox(width: 92, child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
                    Expanded(
                      child: Text(
                        (size == 0 ? 'mp.unaTanda'.trParams({'a': '${s.throws}'}) : setsLabel(sets)) + (size == team ? ' · ${'mp.valorEquipo'.tr}' : ''),
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                      ),
                    ),
                    Icon(on ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded, fill: on ? 1 : 0,
                        color: on ? AppColors.primary : AppColors.iconMuted, size: 20),
                  ]),
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('teamTrainingSettings.lanzamientosPorTanda'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.s2),
                Text('${s.code.isEmpty ? '' : '${s.code} · '}${s.name} · ${'microPlanner.lanzamientos'.trParams({'a': '${s.throws}'})}',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                for (final o in options) option(o, '$o'),
                if (!options.contains(selected) && selected > 0) option(selected, '$selected'),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () async {
                      final v = await _askNumber(
                        title: 'teamTrainingSettings.lanzamientosPorTanda'.tr,
                        label: 'sx.lanzamientos'.tr,
                        initial: selected > 0 ? selected : 10,
                        help: 'microPlanner.entre1100Si'.tr,
                      );
                      if (v != null && v > 0 && v <= 100) setSheet(() => selected = v);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border, width: 1.5),
                      ),
                      child: Row(children: [
                        SizedBox(width: 92, child: Text('editProfile.docOtro'.tr, style: TextStyle(fontWeight: FontWeight.bold))),
                        Expanded(
                          child: Text('microPlanner.escribeTamano'.tr,
                              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                        ),
                        Icon(Symbols.edit_rounded, color: AppColors.iconMuted, size: 18),
                      ]),
                    ),
                  ),
                ),
                option(0, 'teamTrainingSettings.sinDividir'.tr),
                const SizedBox(height: AppSpace.s6),
                CheckboxListTile(
                  value: allDay,
                  onChanged: (v) => setSheet(() => allDay = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary,
                  dense: true,
                  title: Text('microPlanner.aplicarTodosEjercicios'.trParams({'a': diaDelServidorEnFrase(day.label)})),
                ),
                const SizedBox(height: AppSpace.s4),
                SizedBox(
                  width: double.infinity,
                  child: AppButton.primary(onPressed: () => Navigator.pop(ctx, selected), child: Text('athleteAddDialogs.listo'.tr)),
                ),
              ]),
            ),
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    // Igual al del equipo: se guarda como "el del equipo" (sigue sus cambios).
    final value = picked == (team ?? 0) ? null : picked;
    setState(() {
      if (allDay) {
        for (final comp in day.components) {
          for (final sec in comp.sections) {
            sec.throwsPerSet = value;
          }
        }
      } else {
        s.throwsPerSet = value;
      }
      _dirty = true;
    });
  }

  Widget _stepper({
    required int value,
    required ValueChanged<int> onChanged,
    required VoidCallback onTapValue,
    int step = 1,
  }) {
    Widget btn(IconData icon, VoidCallback? onTap) => SizedBox(
          width: 32,
          height: 32,
          child: IconButton(
            padding: EdgeInsets.zero,
            iconSize: 18,
            onPressed: onTap,
            tooltip: icon == Symbols.add_rounded ? 'teamTrainingSettings.sumar'.tr : 'teamTrainingSettings.restar'.tr,
            icon: Icon(icon, color: onTap == null ? AppColors.border : AppColors.primary),
          ),
        );
    return Container(
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Symbols.remove_rounded, value > 0 ? () => onChanged(value - step < 0 ? 0 : value - step) : null),
        InkWell(
          onTap: onTapValue,
          child: SizedBox(
            width: 38,
            child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        btn(Symbols.add_rounded, () => onChanged(value + step)),
      ]),
    );
  }

  // ── Resumen semanal ───────────────────────────────────────────────

  // ── Saldo de la semana y marcas de día ────────────────────────────

  /// Lanzamientos que quedarían en la semana con lo de esta pantalla.
  int _weekUsed(MicroPlan plan) {
    if (!_single) return plan.weekThrows;
    final day = plan.days[_dayIndex];
    final others = plan.existing
        .where((e) => e.id != widget.sessionId && e.status.trim().toLowerCase() != 'cancelada')
        .fold<int>(0, (a, e) => a + e.throws);
    return others + day.throws;
  }

  /// No se puede pasar del 100 % de la semana (el saldo que da el macro).
  bool _withinBalance(MicroPlan plan) {
    if (plan.weekTarget <= 0) return true;
    final used = _weekUsed(plan);
    if (used <= plan.weekTarget) return true;
    showMacroSnack(
      context,
      'microPlanner.tePasasSaldoSemana'.trParams({'a': '$used', 'b': '${plan.weekTarget}', 'c': '${used - plan.weekTarget}'}),
      error: true,
    );
    return false;
  }

  Widget _balanceCard(MicroPlan plan) {
    final target = plan.weekTarget;
    if (target <= 0) return const SizedBox.shrink();
    final used = _weekUsed(plan);
    final over = used > target;
    final pct = (used * 100 / target).round();
    // Reparto por componente de lo planificado en pantalla (semana o día).
    final days = _single ? [plan.days[_dayIndex]] : plan.days;
    final byKey = <String, int>{};
    final names = <String, String>{};
    for (final d in days) {
      for (final c in d.components) {
        byKey[c.key] = (byKey[c.key] ?? 0) + c.throws;
        names[c.key] = c.name;
      }
    }
    final shown = byKey.values.fold<int>(0, (a, b) => a + b);
    return MacroCard(
      accent: over ? AppColors.error : null,
      padding: const EdgeInsets.all(AppSpace.s12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('microPlanner.saldoSemana'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
              Text('microPlanner.loDaMacroSemana'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('$pct %',
                style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: over ? AppColors.error : null)),
            Text('$used / $target', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ]),
        const SizedBox(height: AppSpace.s8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              for (final e in byKey.entries)
                if (e.value > 0)
                  Expanded(
                    flex: math.max(1, (e.value * 1000 / math.max(target, used)).round()),
                    child: Container(color: componentColor(e.key)),
                  ),
              if (used < target)
                Expanded(
                  flex: math.max(1, ((target - used) * 1000 / target).round()),
                  child: Container(color: AppColors.surfaceVariant),
                ),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s4, children: [
          for (final e in byKey.entries)
            if (e.value > 0)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: 8, height: 8, decoration: BoxDecoration(color: componentColor(e.key), shape: BoxShape.circle)),
                const SizedBox(width: AppSpace.s4),
                Text('${names[e.key] ?? e.key} ${shown == 0 ? 0 : (e.value * 100 / shown).round()} %',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
        ]),
        const SizedBox(height: AppSpace.s6),
        Text(
          over
              ? 'microPlanner.tePasasLanzamientosBaja'.trParams({'a': '${used - target}'})
              : 'microPlanner.quedanLanzamientosParaRepartir'.trParams({'a': '${target - used}'}),
          style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: over ? AppColors.error : AppColors.textPrimary),
        ),
      ]),
    );
  }

  Widget _warningLine(String text) => Container(
        margin: const EdgeInsets.only(top: AppSpace.s8),
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
        ),
        child: Row(children: [
          Icon(Symbols.warning_amber_rounded, color: AppColors.warning, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: AppType.label))),
        ]),
      );

  // ── Doble carga (Selección) ───────────────────────────────────────

  static IconData _doubleLoadIcon(DoubleLoadDay d) => d.approved
      ? Symbols.check_circle_rounded
      : d.pending
          ? Symbols.hourglass_top_rounded
          : Symbols.lock_rounded;

  static Color _doubleLoadColor(DoubleLoadDay d) =>
      d.approved ? AppColors.success : d.pending ? AppColors.warning : AppColors.error;

  String _dlDate(MicroPlan plan, DoubleLoadDay d) {
    var label = d.day;
    for (final x in plan.days) {
      if (x.day == d.day) label = x.label;
    }
    label = diaDelServidor(label);
    return d.date == null ? label : '$label ${d.date!.day}';
  }

  /// Resumen de la semana: qué días el atleta está con la Selección y cómo va cada autorización.
  Widget _doubleLoadSummary(MicroPlan plan) {
    final team = plan.doubleLoad.first.nationalTeamName;
    final blocked = plan.doubleLoad.where((d) => d.blocked).length;
    return MacroCard(
      accent: AppColors.error,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Symbols.shield_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text('microPlanner.dobleCarga'.trParams({'a': '$team'}),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
          ),
        ]),
        const SizedBox(height: AppSpace.s4),
        Text(
          '${'mp.tambienEntrena'.trParams({'a': plan.athleteName, 'b': team})} ${(blocked == 0 ? 'mp.todosAutorizados' : 'mp.seleccionPrioridad').tr}',
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        for (final d in plan.doubleLoad)
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () {
              final i = plan.days.indexWhere((x) => x.day == d.day);
              if (i >= 0) setState(() => _dayIndex = i);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
              child: Row(children: [
                Icon(_doubleLoadIcon(d), size: 18, color: _doubleLoadColor(d)),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: _dlDate(plan, d), style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · ${d.detail}'),
                  ]), style: const TextStyle(fontSize: AppType.bodySm)),
                ),
                Text(
                  switch (d.status) {
                    DoubleLoadStatus.approved => 'mp.autorizado'.tr,
                    DoubleLoadStatus.pending => 'mi.pendiente'.tr,
                    DoubleLoadStatus.rejected => 'mp.rechazado'.tr,
                    _ => 'featureLock.bloqueado'.tr,
                  },
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: _doubleLoadColor(d)),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  /// Tarjeta del día elegido cuando el atleta tiene compromiso con la Selección.
  Widget _doubleLoadCard(MicroPlan plan, MicroPlanDay day, DoubleLoadDay d) {
    final color = _doubleLoadColor(d);
    final when = _dlDate(plan, d);
    final String title;
    final String text;
    if (d.approved) {
      title = 'microPlanner.autorizadoPor'.trParams({'a': '$when', 'b': '${d.nationalTeamName}'});
      text = (d.decisionNote ?? '').isEmpty ? d.detail : '“${d.decisionNote}”';
    } else if (d.pending) {
      title = 'microPlanner.autorizacionPendiente'.trParams({'a': '$when'});
      text = 'microPlanner.enviadaMientrasRespondeDia'.trParams({'a': '${d.detail}', 'b': '${d.nationalTeamName}'});
    } else if (d.rejected) {
      title = 'microPlanner.seleccionNoAutorizo'.trParams({'a': '$when'});
      text = (d.decisionNote ?? '').isEmpty ? d.detail : 'mp.motivo'.trParams({'a': d.decisionNote!});
    } else {
      title = 'microPlanner.entrenaCon'.trParams({'a': '$when', 'b': '${plan.athleteName}', 'c': '${d.nationalTeamName}'});
      text = 'microPlanner.seleccionTienePrioridadPara'.trParams({'a': '${d.detail}'});
    }
    final canRequest = !d.approved && !d.pending;
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.40)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(_doubleLoadIcon(d), color: color, size: 22),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body, color: color)),
              const SizedBox(height: AppSpace.s2),
              Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          if (d.pending && d.requestId != null)
            TextButton(onPressed: () => _cancelDoubleLoad(plan, d), child: Text('comun.cancelar'.tr)),
        ]),
        if (canRequest) ...[
          const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
            AppButton.danger(onPressed: () => _requestDoubleLoad(plan, day, d), icon: const Icon(Symbols.send_rounded, size: 18), child: Text(d.rejected ? 'microPlanner.pedirNuevo'.tr : 'microPlanner.pedirAutorizacion'.tr)),
            if (day.throws > 0)
              AppButton.secondary(onPressed: () => setState(() {
                  day.setVolume(plan.weekVpm, 0);
                  _dirty = true;
                }), child: Text('microPlanner.dejarDiaLibre'.tr)),
          ]),
        ],
      ]),
    );
  }

  void _replaceDoubleLoad(MicroPlan plan, DoubleLoadDay old, {required String status, String? requestId}) {
    setState(() {
      plan.doubleLoad = [
        for (final x in plan.doubleLoad)
          if (identical(x, old))
            DoubleLoadDay(
              day: x.day,
              date: x.date,
              nationalTeamId: x.nationalTeamId,
              nationalTeamName: x.nationalTeamName,
              detail: x.detail,
              status: status,
              requestId: requestId,
            )
          else
            x,
      ];
    });
  }

  Future<void> _requestDoubleLoad(MicroPlan plan, MicroPlanDay day, DoubleLoadDay d) async {
    final reason = TextEditingController();
    final send = await showAppModal<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('microPlanner.pedirAutorizacionSeleccion'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
          const SizedBox(height: AppSpace.s4),
          Text('${plan.athleteName} · ${_dlDate(plan, d).toLowerCase()} · ${d.detail} (${d.nationalTeamName})',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: reason,
            maxLength: 500,
            maxLines: 3,
            minLines: 2,
            decoration: InputDecoration(
              labelText: 'microPlanner.quieresHacerEseDia'.tr,
              hintText: day.throws > 0 ? 'microPlanner.lanzamientos2'.trParams({'a': '${day.throws}'}) : 'microPlanner.ejFogueoRegionalPor'.tr,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSpace.s8),
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(children: [
              Icon(Symbols.info_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'microPlanner.lesLlegaNotificacionEntrenadores'.tr,
                  style: TextStyle(fontSize: AppType.label),
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpace.s12),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('microPlanner.enviarSolicitud'.tr)),
        ]),
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (send != true || !mounted) return;
    final r = await _service.requestDoubleLoad(plan.microcycleId, d.day, reason: text.isEmpty ? null : text);
    if (!mounted) return;
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    _replaceDoubleLoad(plan, d, status: DoubleLoadStatus.pending, requestId: r.data!.requestId);
    showMacroSnack(context, 'mp.solicitudEnviada'.trParams({'a': d.nationalTeamName}), success: true);
  }

  Future<void> _cancelDoubleLoad(MicroPlan plan, DoubleLoadDay d) async {
    final r = await _service.cancelDoubleLoad(d.requestId!);
    if (!mounted) return;
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    _replaceDoubleLoad(plan, d, status: DoubleLoadStatus.notRequested);
    showMacroSnack(context, 'mp.solicitudCancelada'.tr, success: true);
  }

  /// Antes de guardar: los días con la Selección sin autorización no se guardan.
  Future<bool> _confirmDoubleLoad(MicroPlan plan) async {
    final blocked = plan.days.where((d) => !d.blocked && d.throws > 0 && plan.doubleLoadBlocked(d.day)).toList();
    if (blocked.isEmpty) return true;
    final others = plan.days.where((d) => !d.blocked && d.throws > 0 && !plan.doubleLoadBlocked(d.day)).length;
    if (others == 0) {
      showMacroSnack(context, 'microPlanner.todosDiasConLanzamientos'.tr, error: true);
      return false;
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.lock_rounded, color: AppColors.error, size: 32),
        title: Text('microPlanner.diasConSeleccion'.tr),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('microPlanner.estosDiasNoTienen'.tr),
          const SizedBox(height: AppSpace.s8),
          for (final d in blocked)
            Text('• ${diaDelServidor(d.label)}: ${plan.doubleLoadFor(d.day)!.detail}'
                '${plan.doubleLoadFor(d.day)!.pending ? ' (pendiente)' : ''}'),
          const SizedBox(height: AppSpace.s8),
          Text('microPlanner.restoSemanaGuardaNormal'.tr),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('bn.volver'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('microPlanner.guardarResto'.tr)),
        ],
      ),
    );
    return go == true;
  }

  /// Marca del día elegido: festivo (la secuencia corre), partido simulado o evaluación.
  Widget _dayMarkBar(MicroPlan plan, MicroPlanDay day) {
    return Row(children: [
      if (day.mark != null)
        Expanded(
          child: Text(
            '${day.markLabel}${(day.markNote ?? day.note ?? '').isEmpty ? '' : ' · ${day.markNote ?? day.note}'}',
            style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.chart5Text),
          ),
        )
      else if ((day.note ?? '').isNotEmpty)
        Expanded(child: Text(day.note!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)))
      else
        const Spacer(),
      PopupMenuButton<String>(
        tooltip: 'microPlanner.marcarDia'.tr,
        onSelected: (v) => _setMark(plan, day, v == 'none' ? null : v),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'festivo', child: Text('microPlanner.festivoDiaPerdidoSecuencia'.tr)),
          PopupMenuItem(value: 'partido_simulado', child: Text('microPlanner.partidoSimulado'.tr)),
          PopupMenuItem(value: 'evaluacion', child: Text('tablero.evaluacion'.tr)),
          if (day.mark != null) PopupMenuItem(value: 'none', child: Text('microPlanner.quitarMarca'.tr)),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Symbols.flag_rounded, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s4),
            Text(day.mark == null ? 'microPlanner.marcar'.trParams({'a': diaDelServidorEnFrase(day.label)}) : 'microPlanner.cambiarMarca'.tr,
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
          ]),
        ),
      ),
    ]);
  }

  Future<void> _setMark(MicroPlan plan, MicroPlanDay day, String? kind) async {
    if (_dirty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('microPlanner.marcarDia'.tr),
          content: Text('microPlanner.semanaVuelveCalcularCon'.tr),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('publicProfile.seguir'.tr)),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    final r = await _service.setDayMark(widget.microcycleId, day.day, kind);
    if (!mounted) return;
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    showMacroSnack(context, r.message ?? 'athleteAddDialogs.listo'.tr, success: true);
    for (final n in r.data ?? const <String>[]) {
      showMacroSnack(context, n, error: true);
    }
    _dirty = false;
    await _load();
  }

  Widget _weekSummary(MicroPlan plan) {
    final keys = plan.days.first.components.map((c) => c.key).toList();
    final names = {for (final c in plan.days.first.components) c.key: c.name};
    final total = plan.weekThrows;
    int cell(MicroPlanDay d, String key) => d.components.where((c) => c.key == key).fold(0, (a, c) => a + c.throws);
    final head = TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: AppColors.textSecondary);

    return MacroCard(
      padding: const EdgeInsets.all(AppSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 34,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 38,
              columnSpacing: 16,
              horizontalMargin: 4,
              columns: [
                DataColumn(label: Text('microPlanner.componente'.tr, style: head)),
                for (final d in plan.days) DataColumn(numeric: true, label: Text(diaDelServidorCorto(d.label), style: head)),
                DataColumn(numeric: true, label: Text('st.total'.tr, style: head)),
                DataColumn(numeric: true, label: Text('microPlanner.semana4'.tr, style: head)),
              ],
              rows: [
                for (final k in keys)
                  () {
                    final sum = plan.days.fold<int>(0, (a, d) => a + cell(d, k));
                    return DataRow(cells: [
                      DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 8, height: 8,
                            decoration: BoxDecoration(color: componentColor(k), shape: BoxShape.circle)),
                        const SizedBox(width: AppSpace.s6),
                        Text(names[k] ?? k, style: const TextStyle(fontSize: AppType.label)),
                      ])),
                      for (final d in plan.days)
                        DataCell(Text(d.blocked ? '—' : '${cell(d, k)}', style: const TextStyle(fontSize: AppType.label))),
                      DataCell(Text('$sum', style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold))),
                      DataCell(Text(total == 0 ? '—' : '${(sum * 100 / total).toStringAsFixed(1)} %',
                          style: const TextStyle(fontSize: AppType.label))),
                    ]);
                  }(),
                DataRow(
                  color: WidgetStatePropertyAll(AppColors.background),
                  cells: [
                    DataCell(Text('microPlanner.totalDia'.tr, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold))),
                    for (final d in plan.days)
                      DataCell(Text(d.blocked ? '—' : '${d.throws}',
                          style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.bold))),
                    DataCell(Text('$total', style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800))),
                    const DataCell(Text('100 %', style: TextStyle(fontSize: AppType.label))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _sessionsLabel(int n) => n == 1 ? 'microPlanner.n1Sesion'.tr : 'mp.nSesiones'.trParams({'a': '$n'});

  // ── Barra inferior ────────────────────────────────────────────────

  /// " · macro: 120" con lo que el macrociclo planificó para ese componente en el día.
  String _macroExpected(MicroPlan plan, MicroPlanDay day, MicroPlanComponent c) {
    final load = plan.macroLoad;
    if (load == null || !load.matches || c.key == '2x1' || c.key == 'escenarios') return '';
    final item = load.itemFor(c.key);
    if (item?.throws == null) return '';
    return ' · ${'mp.macroN'.trParams({'a': '${(item!.throws! * day.percent).round()}'})}';
  }

  Widget _singleSaveBar(MicroPlan plan) {
    final day = plan.days[_dayIndex];
    final scheduled = _editing ? 0 : plan.existing.where((e) => e.isScheduled && e.day.toLowerCase() == day.day).length;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadow.md,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (scheduled > 0)
          Row(children: [
            Checkbox(
              value: _replaceExisting,
              activeColor: AppColors.primary,
              onChanged: (v) => setState(() => _replaceExisting = v ?? false),
            ),
            Expanded(
              child: Text(
                (scheduled == 1 ? 'mp.reemplazar1Del' : 'mp.reemplazarNDel').trParams({'a': '$scheduled', 'b': diaDelServidorEnFrase(day.label)}),
                style: const TextStyle(fontSize: AppType.label),
              ),
            ),
          ]),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('microPlanner.lanzamientos'.trParams({'a': '${day.throws}'}), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
              Text('microPlanner.minVpm'.trParams({'a': '${day.duration}', 'b': '${(day.percent * 100).round()}', 'c': '${plan.weekVpm}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          AppButton.primary(onPressed: _saving || day.blocked || day.throws == 0 ? null : _create, icon: Icon(_editing ? Symbols.save_rounded : Symbols.add_task_rounded, size: 20), child: Text(_editing ? 'pf.guardarCambios'.tr : 'microPlanner.crearSesion'.tr)),
        ]),
      ]),
    );
  }

  Widget _saveBar(MicroPlan plan) {
    if (_single) return _singleSaveBar(plan);
    final scheduled = plan.existing.where((e) => e.isScheduled).length;
    final started = plan.existing.length - scheduled;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadow.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (plan.existing.isNotEmpty)
            Row(children: [
              Checkbox(
                value: _replaceExisting,
                activeColor: AppColors.primary,
                onChanged: scheduled == 0 ? null : (v) => setState(() => _replaceExisting = v ?? false),
              ),
              Expanded(
                child: Text(
                  [
                    if (scheduled > 0) (scheduled == 1 ? 'mp.reemplazar1' : 'mp.reemplazarN').trParams({'a': '$scheduled'}),
                    if (started > 0) 'microPlanner.yaIniciadasNoTocan'.trParams({'a': '$started'}),
                  ].join(' · '),
                  style: const TextStyle(fontSize: AppType.label),
                ),
              ),
            ]),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('microPlanner.lanzamientos'.trParams({'a': '${plan.weekThrows}'}), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                Text('microPlanner.vpm'.trParams({'a': '${_sessionsLabel(plan.days.where((d) => !d.blocked && d.throws > 0).length)}', 'b': '${plan.weekVpm}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
            AppButton.primary(onPressed: _saving ? null : _create, icon: const Icon(Symbols.playlist_add_check_rounded, size: 20), child: Text('microPlanner.crearSesiones'.tr)),
          ]),
        ],
      ),
    );
  }
}

/// «A», «A y B», «A, B y C» en el idioma de la app.
String joinNatural(List<String> items) => switch (items.length) {
      0 => '',
      1 => items.first,
      _ => '${items.sublist(0, items.length - 1).join(', ')} ${'tw.y'.tr} ${items.last}',
    };
