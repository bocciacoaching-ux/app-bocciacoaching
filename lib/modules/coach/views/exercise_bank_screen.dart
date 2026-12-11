import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/services/exercise_bank_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/bank_exercise.dart';
import '../../../data/models/micro_plan.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/section_setup_widgets.dart';
import 'bank_exercise_form_screen.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// Agrega [exercise] con [throws] lanzamientos al [day] del plan.
typedef BankAddCallback = void Function(BankExercise exercise, MicroPlanDay day, int throws);

/// Banco de ejercicios: Modelo COA + ejercicios propios y compartidos, en
/// tablero (por componente), galería o lista, con filtros.
///
/// Abierto desde el planificador ([plan] y [onAdd]) sirve para agregar
/// ejercicios a un día: en pantallas anchas se arrastran al panel del día; en
/// el teléfono se toca el ejercicio y se elige el día y los lanzamientos.
class ExerciseBankScreen extends StatefulWidget {
  final MicroPlan? plan;
  final int initialDayIndex;
  final BankAddCallback? onAdd;

  const ExerciseBankScreen({super.key, this.plan, this.initialDayIndex = 0, this.onAdd});

  bool get picking => plan != null && onAdd != null;

  @override
  State<ExerciseBankScreen> createState() => _ExerciseBankScreenState();
}

enum _View { board, gallery, list }

class _ExerciseBankScreenState extends State<ExerciseBankScreen> {
  final _service = ExerciseBankService.instance;
  final _search = TextEditingController();

  List<BankExercise> _all = const [];
  bool _loading = true;
  String? _error;

  _View? _view;
  String _query = '';
  String? _component;
  String? _method;
  String? _level;
  String? _modality;
  bool _onlyMine = false;

  late int _dayIndex;
  bool _hovering = false;

  /// Ejercicios agregados en esta visita (para el resumen al volver).
  int _added = 0;

  /// Bloques: los del Modelo COA y los propios del entrenador.
  List<BankBlock> _blocks = ExerciseBankService.instance.cachedBlocks ?? BankBlock.standard;

  Map<String, String> get components => {for (final b in _blocks) b.key: b.name};

  /// Ejercicio que se está moviendo de bloque.
  String? _moving;

  static Color colorOf(String key) => switch (key) {
        'propulsion' => AppColors.primary,
        'saremas' => AppColors.accent6,
        '2x1' => AppColors.accent5,
        'escenarios' => AppColors.accent2,
        _ => key.startsWith('blk-') ? AppColors.accent3 : AppColors.neutral4,
      };

  /// Animación de cómo se hace el ejercicio (la misma que ve el atleta).
  /// Jugadas ya leídas (la animación se reinicia si recibe otro objeto).
  static final _scripts = <String, PlayScript?>{};

  static PlayScript? scriptOf(BankExercise e) =>
      e.playJson == null ? null : _scripts.putIfAbsent(e.playJson!, () => PlayScript.tryParse(e.playJson));

  static Widget animationOf(BankExercise e, {bool animate = true, bool caption = true}) => BocciaShotAnimation(
        code: e.code,
        name: e.name,
        partName: e.componentName,
        setup: e.setup,
        ownDiagonal: false,
        animate: animate,
        caption: caption,
        script: scriptOf(e),
      );

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _dayIndex = plan == null ? 0 : widget.initialDayIndex.clamp(0, math.max(0, plan.days.length - 1));
    if (_service.cached != null) {
      _all = _service.cached!;
      _loading = false;
    }
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _loadBlocks();
    final r = await _service.list();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _all = r.data!;
        _error = null;
      } else if (_all.isEmpty) {
        _error = r.error;
      }
    });
  }

  Future<void> _loadBlocks() async {
    final r = await _service.blocks();
    if (mounted && r.ok) setState(() => _blocks = r.data!);
  }

  // ── Bloques propios ───────────────────────────────────────────────

  Future<String?> _askBlockName({String? initial, required String title}) async {
    final controller = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Solo tú ves tus bloques. En el planificador se vuelven un bloque de la sesión con este nombre.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nombre del bloque',
              hintText: 'Ej.: Fuerza explosiva',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Guardar')),
        ],
      ),
    );
    controller.dispose();
    final t = name?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  Future<void> _newBlock() async {
    final name = await _askBlockName(title: 'Nuevo bloque de entrenamiento');
    if (name == null || !mounted) return;
    final r = await _service.createBlock(name);
    if (!mounted) return;
    if (!r.ok) return showMacroSnack(context, r.error!, error: true);
    setState(() => _blocks = [..._blocks, r.data!]);
    _service.cachedBlocks = _blocks;
    showMacroSnack(context, 'Bloque "${r.data!.name}" creado. Arrastra ejercicios tuyos a él.', success: true);
  }

  Future<void> _renameBlock(BankBlock b) async {
    final name = await _askBlockName(initial: b.name, title: 'Renombrar bloque');
    if (name == null || name == b.name || !mounted) return;
    final r = await _service.renameBlock(b.id!, name);
    if (!mounted) return;
    if (!r.ok) return showMacroSnack(context, r.error!, error: true);
    setState(() {
      _blocks = [for (final x in _blocks) x.key == b.key ? r.data! : x];
      _all = [for (final e in _all) e.componentKey == b.key ? e.withBlock(b.key, r.data!.name) : e];
    });
    _service.cachedBlocks = _blocks;
  }

  Future<void> _deleteBlock(BankBlock b) async {
    final count = _all.where((e) => e.componentKey == b.key).length;
    if (count > 0) {
      return showMacroSnack(context,
          'El bloque tiene $count ${count == 1 ? 'ejercicio' : 'ejercicios'}: muévelos a otro bloque antes de borrarlo.',
          error: true);
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar bloque'),
        content: Text('¿Borrar el bloque "${b.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _service.deleteBlock(b.id!);
    if (!mounted) return;
    if (!r.ok) return showMacroSnack(context, r.error!, error: true);
    setState(() => _blocks = _blocks.where((x) => x.key != b.key).toList());
    _service.cachedBlocks = _blocks;
  }

  /// Cambia un ejercicio propio de bloque (al soltarlo en otra columna o desde su detalle).
  Future<void> _moveTo(BankExercise e, BankBlock b) async {
    if (!e.isMine || e.componentKey == b.key) return;
    final before = _all;
    setState(() {
      _moving = e.id;
      _all = [for (final x in _all) x.id == e.id ? x.withBlock(b.key, b.name) : x];
    });
    final r = await _service.move(e.id, b.key);
    if (!mounted) return;
    setState(() {
      _moving = null;
      if (r.ok) {
        _all = [for (final x in _all) x.id == e.id ? r.data! : x];
      } else {
        _all = before;
      }
    });
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
    } else {
      showMacroSnack(context, '${e.name} pasó a ${b.name}.', success: true);
      _loadBlocks();
    }
  }

  Future<void> _askMove(BankExercise e) async {
    final target = await showAppModal<BankBlock>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Mover "${e.name}" a…', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          for (final b in _blocks)
            ListTile(
              leading: Container(width: 12, height: 12, decoration: BoxDecoration(color: colorOf(b.key), shape: BoxShape.circle)),
              title: Text(b.name),
              trailing: b.key == e.componentKey ? const Icon(Icons.check_rounded, color: AppColors.primary) : null,
              enabled: b.key != e.componentKey,
              onTap: () => Navigator.pop(ctx, b),
            ),
          ListTile(
            leading: const Icon(Icons.add_rounded, color: AppColors.primary),
            title: const Text('Nuevo bloque…'),
            onTap: () => Navigator.pop(ctx, const BankBlock(key: '', name: '')),
          ),
        ]),
      ),
    );
    if (target == null || !mounted) return;
    if (target.key.isEmpty) {
      final count = _blocks.length;
      await _newBlock();
      if (mounted && _blocks.length > count) await _moveTo(e, _blocks.last);
      return;
    }
    await _moveTo(e, target);
  }

  List<BankExercise> get _filtered {
    final q = BankExercise.fold(_query.trim());
    return _all.where((e) {
      if (_component != null && e.componentKey != _component) return false;
      if (_method != null && e.method != _method) return false;
      if (_level != null && e.level != _level) return false;
      if (_modality != null && e.modalities.isNotEmpty && !e.modalities.contains(_modality)) return false;
      if (_onlyMine && !e.isMine) return false;
      if (q.isNotEmpty && !e.searchText.contains(q)) return false;
      return true;
    }).toList();
  }

  double? _effectiveness(BankExercise e) => widget.plan?.exerciseAverages[e.code.toUpperCase()];

  // ── Acciones ──────────────────────────────────────────────────────

  Future<void> _openForm({BankExercise? exercise, BankExercise? copyOf}) async {
    final saved = await Navigator.of(context).push<BankExercise>(MaterialPageRoute(
      builder: (_) => BankExerciseFormScreen(exercise: exercise, copyOf: copyOf, componentKey: _component),
    ));
    if (saved != null && mounted) {
      setState(() {
        _all = [
          for (final e in _all)
            if (e.id != saved.id) e,
          saved,
        ];
      });
      _load();
    }
  }

  Future<void> _delete(BankExercise e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar ejercicio'),
        content: Text('"${e.name}" sale del banco. Las sesiones que ya lo tienen no cambian.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _service.delete(e.id);
    if (!mounted) return;
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    setState(() => _all = _all.where((x) => x.id != e.id).toList());
    showMacroSnack(context, 'Ejercicio borrado del banco', success: true);
  }

  String _dayName(MicroPlanDay d) => d.sequence != null ? 'Día ${d.sequence}' : d.label;

  bool _canReceive(MicroPlanDay d) => !d.blocked && !(widget.plan?.doubleLoadBlocked(d.day) ?? false);

  void _add(BankExercise e, int dayIndex, int throws) {
    final plan = widget.plan!;
    final day = plan.days[dayIndex];
    widget.onAdd!(e, day, throws);
    setState(() {
      _dayIndex = dayIndex;
      _added++;
    });
    showMacroSnack(context, '${e.code} ${e.name}: $throws lanzamientos al ${_dayName(day).toLowerCase()}', success: true);
  }

  /// Teléfono: elegir día y lanzamientos.
  Future<void> _askAdd(BankExercise e) async {
    final plan = widget.plan!;
    final options = [
      for (var i = 0; i < plan.days.length; i++)
        if (_canReceive(plan.days[i])) i,
    ];
    if (options.isEmpty) {
      showMacroSnack(context, 'Ningún día de la semana puede recibir ejercicios.', error: true);
      return;
    }
    var day = options.contains(_dayIndex) ? _dayIndex : options.first;
    final step = e.componentKey == '2x1' ? 2 : 1;
    var throws = e.suggestedThrows;
    if (step == 2 && throws.isOdd) throws++;
    final result = await showAppModal<(int, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final d = plan.days[day];
        final comp = d.components.where((c) => c.key == e.componentKey).fold<int>(0, (a, c) => a + c.throws);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Agregar "${e.code} · ${e.name}"', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
              Text('¿A qué día y cuántos lanzamientos?',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final i in options)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpace.s6),
                      child: ChoiceChip(
                        label: Text(_dayName(plan.days[i])),
                        selected: day == i,
                        onSelected: (_) => setSheet(() => day = i),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: AppSpace.s12),
              Row(children: [
                const Expanded(child: Text('Lanzamientos', style: TextStyle(fontSize: AppType.body))),
                IconButton.filledTonal(tooltip: 'Restar',
                  onPressed: throws > step ? () => setSheet(() => throws -= step) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 52,
                  child: Text('$throws',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
                ),
                IconButton.filledTonal(tooltip: 'Sumar',
                  onPressed: () => setSheet(() => throws += step),
                  icon: const Icon(Icons.add_rounded),
                ),
              ]),
              const SizedBox(height: AppSpace.s6),
              Text(
                '${e.componentName} del ${_dayName(d).toLowerCase()}: $comp lanzamientos. '
                '${d.throws > 0 ? 'Lo que agregues se descuenta de los otros bloques para mantener los ${d.throws} del día.' : ''}',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpace.s12),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, (day, throws)),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill, minimumSize: const Size.fromHeight(46)),
                child: Text('Agregar al ${_dayName(d).toLowerCase()}'),
              ),
            ]),
          ),
        );
      }),
    );
    if (result == null || !mounted) return;
    _add(e, result.$1, result.$2);
  }

  Future<void> _showDetail(BankExercise e) async {
    final color = colorOf(e.componentKey);
    final eff = _effectiveness(e);
    final action = await showAppModal<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                _CodeBadge(code: e.code, color: color, big: true),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
                    Text('${e.componentName} · ${e.methodLabel} · ${e.author}',
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ]),
                ),
              ]),
              const SizedBox(height: AppSpace.s12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: animationOf(e),
              ),
              if ((e.objective ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpace.s12),
                Text('Objetivo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.label, color: AppColors.textSecondary)),
                Text(e.objective!, style: const TextStyle(fontSize: AppType.body)),
              ],
              if ((e.description ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpace.s12),
                Text('Cómo se hace', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.label, color: AppColors.textSecondary)),
                Text(e.description!, style: const TextStyle(fontSize: AppType.body)),
              ],
              const SizedBox(height: AppSpace.s12),
              _Tags(exercise: e, effectiveness: eff, full: true),
              if (!e.setup.isEmpty) ...[
                const SizedBox(height: AppSpace.s8),
                SectionSetupChips(setup: e.setup, dense: false),
              ],
              const SizedBox(height: AppSpace.s16),
              if (widget.picking)
                FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'add'),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill, minimumSize: const Size.fromHeight(46)),
                  icon: const Icon(Icons.playlist_add_rounded),
                  label: const Text('Agregar a un día'),
                ),
              const SizedBox(height: AppSpace.s8),
              Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, alignment: WrapAlignment.center, children: [
                if (e.isMine) ...[
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, 'move'),
                    icon: const Icon(Icons.drive_file_move_outline, size: 18),
                    label: const Text('Mover de bloque'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, 'edit'),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, 'delete'),
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Borrar'),
                  ),
                ] else
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, 'copy'),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copiar como mío'),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'add':
        await _askAdd(e);
      case 'edit':
        await _openForm(exercise: e);
      case 'move':
        await _askMove(e);
      case 'delete':
        await _delete(e);
      case 'copy':
        await _openForm(copyOf: e);
    }
  }

  // ── UI ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final wide = width >= 1100;
    final view = _view ?? (width >= 900 ? _View.board : width >= 600 ? _View.gallery : _View.list);
    final list = _filtered;
    final panel = widget.picking && wide;

    Widget content;
    if (_loading && _all.isEmpty) {
      content = Center(child: CircularProgressIndicator(color: AppColors.primary));
    } else if (_error != null && _all.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_rounded, color: AppColors.primary, size: 36),
            const SizedBox(height: AppSpace.s8),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s12),
            FilledButton.icon(
              onPressed: () {
                setState(() => _loading = true);
                _load();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ]),
        ),
      );
    } else {
      content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _toolbar(view),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text('Ningún ejercicio con esos filtros.', style: TextStyle(color: AppColors.textSecondary)))
              : switch (view) {
                  _View.board => _board(list, draggable: panel),
                  _View.gallery => _gallery(list, draggable: panel),
                  _View.list => _listView(list, draggable: panel),
                },
        ),
      ]);
    }

    return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          centerTitle: true,
          title: Column(children: [
            const Text('Banco de ejercicios', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
            Text(
              widget.picking
                  ? '${widget.plan!.athleteName} · ${_added == 0 ? 'toca o arrastra para agregar' : '$_added agregados'}'
                  : '${_all.length} ejercicios',
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
          ]),
          actions: [
            if (width >= 600)
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.s12),
                child: FilledButton.icon(
                  onPressed: () => _openForm(),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nuevo ejercicio'),
                ),
              )
            else
              IconButton(tooltip: 'Nuevo ejercicio', onPressed: () => _openForm(), icon: const Icon(Icons.add_rounded)),
          ],
        ),
        body: panel
            ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: content),
                SizedBox(width: 320, child: _dayPanel()),
              ])
            : content,
    );
  }

  Widget _toolbar(_View view) {
    // Filtro de un valor: '' = todos (el menú no avisa cuando el valor es null).
    Widget dropdown(String hint, String? value, Map<String, String> items, ValueChanged<String?> onChanged) =>
        PopupMenuButton<String>(
          tooltip: hint,
          onSelected: (v) => onChanged(v.isEmpty ? null : v),
          itemBuilder: (_) => [
            PopupMenuItem<String>(value: '', child: Text('Todos ($hint)')),
            for (final e in items.entries) PopupMenuItem<String>(value: e.key, child: Text(e.value)),
          ],
          child: Chip(
            label: Text(value == null ? hint : items[value] ?? value),
            avatar: Icon(value == null ? Icons.filter_list_rounded : Icons.check_rounded, size: 16),
            backgroundColor: value == null ? AppColors.surface : AppColors.primary.withValues(alpha: 0.12),
            side: BorderSide(color: AppColors.border),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, código u objetivo',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.border)),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(tooltip: 'Cerrar',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          SegmentedButton<_View>(
            segments: const [
              ButtonSegment(value: _View.board, icon: Icon(Icons.view_column_outlined), tooltip: 'Tablero'),
              ButtonSegment(value: _View.gallery, icon: Icon(Icons.grid_view_rounded), tooltip: 'Galería'),
              ButtonSegment(value: _View.list, icon: Icon(Icons.view_list_rounded), tooltip: 'Lista'),
            ],
            selected: {view},
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelectionChanged: (v) => setState(() => _view = v.first),
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            if (view != _View.board) ...[
              dropdown('Componente', _component, components, (v) => setState(() => _component = v)),
              const SizedBox(width: AppSpace.s6),
            ],
            dropdown('Método', _method, BankExercise.methodLabels, (v) => setState(() => _method = v)),
            const SizedBox(width: AppSpace.s6),
            dropdown('Nivel', _level, BankExercise.levelLabels, (v) => setState(() => _level = v)),
            const SizedBox(width: AppSpace.s6),
            dropdown('Modalidad', _modality,
                {for (final m in SectionSetup.modalities) m: SectionSetup.modalityLabel(m)}, (v) => setState(() => _modality = v)),
            const SizedBox(width: AppSpace.s6),
            FilterChip(
              label: const Text('Solo míos'),
              selected: _onlyMine,
              onSelected: (v) => setState(() => _onlyMine = v),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _wrapCard(BankExercise e, {required bool draggable, bool compact = false, bool preview = false}) {
    final card = _ExerciseCard(
      exercise: e,
      preview: preview,
      color: colorOf(e.componentKey),
      effectiveness: _effectiveness(e),
      compact: compact,
      onTap: () => _showDetail(e),
      onAdd: widget.picking && !draggable ? () => _askAdd(e) : null,
    );
    final shown = _moving == e.id ? Opacity(opacity: 0.5, child: card) : card;
    if (!draggable) return shown;
    final feedback = Material(
      color: Colors.transparent,
      child: Transform.rotate(
        angle: -0.05,
        child: SizedBox(
          width: 260,
          child: _ExerciseCard(exercise: e, color: colorOf(e.componentKey), compact: true, elevated: true),
        ),
      ),
    );
    if (_touch) {
      return LongPressDraggable<BankExercise>(
        data: e,
        onDragStarted: () => setState(() => _hovering = false),
        feedback: feedback,
        childWhenDragging: Opacity(opacity: 0.35, child: card),
        child: shown,
      );
    }
    return Draggable<BankExercise>(
      data: e,
      onDragStarted: () => setState(() => _hovering = false),
      feedback: Material(
        color: Colors.transparent,
        child: Transform.rotate(
          angle: -0.05,
          child: SizedBox(
            width: 260,
            child: _ExerciseCard(exercise: e, color: colorOf(e.componentKey), compact: true, elevated: true),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: shown),
    );
  }

  /// Arrastrar en pantallas táctiles: se mantiene presionado para no chocar con el scroll.
  static bool get _touch =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Widget _board(List<BankExercise> list, {required bool draggable}) {
    final known = {for (final b in _blocks) b.key};
    final others = list.where((e) => !known.contains(e.componentKey)).toList();
    return LayoutBuilder(builder: (context, box) {
      final count = _blocks.length + (others.isEmpty ? 0 : 1) + 1;
      final narrow = box.maxWidth < count * 250 + 40;

      Widget header(String name, Color color, int n, {BankBlock? block}) => Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            ),
            Text('$n', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (block != null) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Nuevo en $name',
                onPressed: () {
                  _component = block.key;
                  _openForm();
                },
                icon: const Icon(Icons.add_rounded, size: 18),
              ),
              if (block.isCustom)
                PopupMenuButton<String>(
                  tooltip: 'Opciones del bloque',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert_rounded, size: 18),
                  onSelected: (v) => v == 'rename' ? _renameBlock(block) : _deleteBlock(block),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Renombrar')),
                    PopupMenuItem(value: 'delete', child: Text('Borrar bloque', style: TextStyle(color: AppColors.error))),
                  ],
                ),
            ],
          ]);

      Widget column(BankBlock? block, String name, List<BankExercise> items) {
        final color = block == null ? AppColors.neutral4 : colorOf(block.key);
        Widget body(bool hovering) => AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: narrow ? 270 : null,
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: hovering ? color.withValues(alpha: 0.16) : AppColors.neutral8.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: hovering ? color : Colors.transparent, width: 2),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                header(name, color, items.length, block: block),
                if (block == null)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text('De bloques de otros entrenadores', style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Text(
                            hovering ? 'Suelta aquí' : 'Arrastra aquí ejercicios tuyos',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _wrapCard(items[i],
                              draggable: draggable || items[i].isMine, compact: true, preview: true),
                        ),
                ),
              ]),
            );
        if (block == null) return body(false);
        return DragTarget<BankExercise>(
          onWillAcceptWithDetails: (d) => d.data.isMine && d.data.componentKey != block.key,
          onAcceptWithDetails: (d) => _moveTo(d.data, block),
          builder: (context, candidate, _) => body(candidate.isNotEmpty),
        );
      }

      final add = Container(
        width: narrow ? 200 : null,
        margin: const EdgeInsets.only(right: 10),
        child: OutlinedButton.icon(
          onPressed: _newBlock,
          style: OutlinedButton.styleFrom(
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            side: const BorderSide(color: AppColors.neutral6, style: BorderStyle.solid),
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Nuevo bloque'),
        ),
      );

      final cols = <Widget>[
        for (final b in _blocks) column(b, b.name, list.where((e) => e.componentKey == b.key).toList()),
        if (others.isNotEmpty) column(null, 'Otros bloques', others),
      ];
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s6, AppSpace.s6, AppSpace.s12),
        child: narrow
            ? ListView(scrollDirection: Axis.horizontal, children: [...cols, add])
            : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final c in cols) Expanded(child: c),
                SizedBox(width: 150, child: add),
              ]),
      );
    });
  }

  Widget _gallery(List<BankExercise> list, {required bool draggable}) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s6, AppSpace.s16, AppSpace.s24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 360,
        mainAxisExtent: 320,
        crossAxisSpacing: AppSpace.s8,
        mainAxisSpacing: AppSpace.s8,
      ),
      itemCount: list.length,
      itemBuilder: (_, i) => _wrapCard(list[i], draggable: draggable, preview: true),
    );
  }

  Widget _listView(List<BankExercise> list, {required bool draggable}) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s6, AppSpace.s16, AppSpace.s24),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.s8),
      itemBuilder: (_, i) => _wrapCard(list[i], draggable: draggable, compact: true),
    );
  }

  /// Panel del día (escritorio): se sueltan aquí los ejercicios.
  Widget _dayPanel() {
    final plan = widget.plan!;
    final day = plan.days[_dayIndex];
    final canDrop = _canReceive(day);
    final pct = plan.weekVpm == 0 ? 0.0 : day.throws / plan.weekVpm;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < plan.days.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.s6),
                  child: ChoiceChip(
                    label: Text(_dayName(plan.days[i])),
                    selected: i == _dayIndex,
                    onSelected: (_) => setState(() => _dayIndex = i),
                  ),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${_dayName(day)} · ${day.label}${day.date == null ? '' : ' ${day.date!.day}'}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
            Text(canDrop ? 'Arrastra ejercicios aquí' : 'Este día no recibe ejercicios',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: pct.clamp(0, 1).toDouble(),
                minHeight: 8,
                backgroundColor: AppColors.surfaceVariant,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            Text('${day.throws} lanzamientos · ${(pct * 100).round()} % del VPM',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s6, AppSpace.s12, AppSpace.s6),
            children: [
              for (final c in day.components.where((c) => c.sections.any((s) => s.throws > 0)))
                for (final s in c.sections.where((s) => s.throws > 0))
                  Container(
                    margin: const EdgeInsets.only(top: AppSpace.s6),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(children: [
                      _CodeBadge(code: s.code, color: colorOf(c.key)),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(child: Text(s.name, style: const TextStyle(fontSize: AppType.label), overflow: TextOverflow.ellipsis)),
                      Text('${s.throws}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
          child: DragTarget<BankExercise>(
            onWillAcceptWithDetails: (_) {
              if (!canDrop) return false;
              setState(() => _hovering = true);
              return true;
            },
            onLeave: (_) => setState(() => _hovering = false),
            onAcceptWithDetails: (d) {
              setState(() => _hovering = false);
              var t = d.data.suggestedThrows;
              if (d.data.componentKey == '2x1' && t.isOdd) t++;
              _add(d.data, _dayIndex, t);
            },
            builder: (context, _, __) => AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _hovering ? AppColors.primary.withValues(alpha: 0.12) : AppColors.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withValues(alpha: _hovering ? 0.8 : 0.35), width: 2),
              ),
              child: Text(
                canDrop ? (_hovering ? 'Suelta para agregar' : 'Suelta aquí un ejercicio') : 'Día bloqueado',
                style: TextStyle(color: canDrop ? AppColors.primary : AppColors.textSecondary, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════

class _CodeBadge extends StatelessWidget {
  final String code;
  final Color color;
  final bool big;
  const _CodeBadge({required this.code, required this.color, this.big = false});

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minWidth: big ? 52 : 40),
        padding: EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: big ? AppSpace.s6 : AppSpace.s2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(7)),
        child: Text(code,
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: big ? 14 : 11.5)),
      );
}

class _Tags extends StatelessWidget {
  final BankExercise exercise;
  final double? effectiveness;
  final bool full;
  const _Tags({required this.exercise, this.effectiveness, this.full = false});

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    Widget tag(String text, {Color? color}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
          decoration: BoxDecoration(
            color: (color ?? AppColors.iconMuted).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(text, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: color ?? AppColors.textSecondary)),
        );
    final goal = e.isOpenGoal
        ? 'Meta ${e.targetHits} aciertos'
        : e.minHitsPerSet != null && (e.throwsPerSet ?? 0) > 0
            ? 'Meta ${e.minHitsPerSet}/${e.throwsPerSet}'
            : null;
    return Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
      if (!e.isBase) tag(e.methodLabel, color: AppColors.primary),
      tag(e.levelLabel),
      for (final m in e.modalities) tag(SectionSetup.modalityLabel(m)),
      for (final c in e.categories) tag(c),
      if (e.defaultThrows != null) tag('${e.defaultThrows} lanz.'),
      if ((e.throwsPerSet ?? 0) > 0) tag('${e.throwsPerSet} por tanda'),
      if (goal != null) tag(goal, color: AppColors.success),
      if (e.setup.box != null) tag('Cajón ${e.setup.box}'),
      if (effectiveness != null) tag('${(effectiveness! * 100).round()} % efectividad', color: AppColors.chart3),
      if (full && e.visibility != 'publico' && !e.isBase)
        tag(e.visibility == 'equipo' ? 'Equipo ${e.teamName ?? ''}'.trim() : 'Solo yo', color: AppColors.warning),
    ]);
  }
}

class _ExerciseCard extends StatelessWidget {
  final BankExercise exercise;
  final Color color;
  final double? effectiveness;
  final bool compact;
  final bool elevated;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;

  /// Muestra la cancha con la animación del ejercicio (galería).
  final bool preview;

  const _ExerciseCard({
    required this.exercise,
    required this.color,
    this.effectiveness,
    this.preview = false,
    this.compact = false,
    this.elevated = false,
    this.onTap,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    return Material(
      color: AppColors.surface,
      elevation: elevated ? 10 : 0,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (preview) ...[
              // Cuadro fijo (el final de la jugada); al tocar, el detalle la anima.
              SizedBox(
                height: compact ? 92 : 130,
                child: Stack(alignment: Alignment.center, children: [
                  IgnorePointer(child: _ExerciseBankScreenState.animationOf(e, animate: false, caption: false)),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s4),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpace.s8),
            ],
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _CodeBadge(code: e.code, color: color),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
                  Text(e.author, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ]),
              ),
              if (onAdd != null)
                IconButton(
                  tooltip: 'Agregar a un día',
                  visualDensity: VisualDensity.compact,
                  onPressed: onAdd,
                  icon: Icon(Icons.add_circle_outline_rounded, color: AppColors.primary),
                ),
            ]),
            if ((e.objective ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.s6),
              Text(e.objective!,
                  maxLines: compact ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: AppSpace.s6),
            _Tags(exercise: e, effectiveness: effectiveness),
          ]),
        ),
      ),
    );
  }
}
