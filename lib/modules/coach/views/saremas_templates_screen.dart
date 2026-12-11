import 'package:flutter/material.dart';

import '../../../core/services/saremas_template_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/saremas_plan.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/saremas_level_animation.dart';
import '../widgets/macrocycle_style.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

Color get _red => AppColors.teamRed;
Color get _blue => AppColors.teamBlue;
Color _diagColor(String d) => d == 'Azul' ? _blue : _red;

/// Pruebas SAREMAS+ del entrenador: la estándar (28) y las que diseña él
/// (componentes técnicos, orden, diagonal y descripción de los niveles 0-5).
class SaremasTemplatesScreen extends StatefulWidget {
  const SaremasTemplatesScreen({super.key});

  @override
  State<SaremasTemplatesScreen> createState() => _SaremasTemplatesScreenState();
}

class _SaremasTemplatesScreenState extends State<SaremasTemplatesScreen> {
  List<SaremasTemplate> _templates = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = _templates.isEmpty);
    final r = await SaremasTemplateService.instance.list();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _templates = r.data ?? [];
      _error = r.error;
    });
  }

  /// Lista + detalle en pantallas grandes: el editor se abre a la derecha.
  final _md = MasterDetailController();

  @override
  void dispose() {
    _md.dispose();
    super.dispose();
  }

  Future<void> _openEditor(SaremasTemplate? t, {bool copy = false}) async {
    final base = t ?? const SaremasTemplate(name: '', plan: SaremasPlan(items: []));
    final initial = copy
        ? SaremasTemplate(name: 'Copia de ${base.name}', description: base.description, plan: base.plan)
        : base;
    final saved = await _md.open<bool>(
      context,
      (_) => SaremasTemplateEditorScreen(template: initial),
      key: copy || t?.id == null ? null : t!.id,
    );
    if (saved == true) _load();
  }

  Future<void> _delete(SaremasTemplate t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar prueba'),
        content: Text('¿Eliminar "${t.name}"? Las evaluaciones ya hechas con ella no cambian.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || t.id == null) return;
    final r = await SaremasTemplateService.instance.delete(t.id!);
    if (!mounted) return;
    showMacroSnack(context, r.ok ? 'Prueba eliminada' : r.error!, error: !r.ok, success: r.ok);
    if (r.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Pruebas SAREMAS+',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      floatingActionButton: ValueListenableBuilder<int>(
        valueListenable: MasterDetail.openDetails,
        builder: (_, open, __) => open > 0
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                onPressed: () => _openEditor(null),
                backgroundColor: AppColors.primaryFill,
                foregroundColor: AppColors.white,
                icon: const Icon(Icons.add),
                label: const Text('Nueva prueba'),
              ),
      ),
      body: MasterDetailLayout(
        controller: _md,
        masterWidth: 380,
        master: ValueListenableBuilder<Object?>(
          valueListenable: _md.selected,
          builder: (_, __, ___) => ResponsiveUtils.constrainedContainer(
            maxWidth: 900,
            child: RefreshIndicator(onRefresh: _load, child: _body()),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return Center(child: CircularProgressIndicator(color: AppColors.primary));
    final own = _templates.where((t) => !t.isBuiltIn).length;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 96),
      children: [
        MacroHeader(
          title: 'Diseña tus pruebas',
          subtitle: 'Elige qué componentes técnicos evaluar, en qué orden y en qué diagonal. '
              'Cada lanzamiento se califica tocando la animación del nivel 0 a 5.',
          icon: Icons.design_services_outlined,
          chips: [
            MacroHeaderChip(icon: Icons.tune_rounded, label: '$own propias'),
            MacroHeaderChip(icon: Icons.category_outlined, label: '${kSaremasComponents.length} componentes'),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Text(_error!, style: TextStyle(color: AppColors.textPrimary)),
          ),
        ],
        const SizedBox(height: AppSpace.s16),
        for (final t in _templates) _card(t),
      ],
    );
  }

  Widget _card(SaremasTemplate t) {
    final reds = t.plan.items.where((i) => i.isRed).length;
    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      accent: t.isBuiltIn ? AppColors.primaryStrong : AppColors.primary,
      onTap: t.isBuiltIn ? () => _openEditor(t, copy: true) : () => _openEditor(t),
      selected: _md.isSelected(t.id),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(t.isBuiltIn ? Icons.verified_outlined : Icons.tune_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
              if ((t.description ?? '').isNotEmpty)
                Text(t.description!, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'edit') _openEditor(t);
              if (v == 'copy') _openEditor(t, copy: true);
              if (v == 'delete') _delete(t);
            },
            itemBuilder: (_) => [
              if (!t.isBuiltIn) const PopupMenuItem(value: 'edit', child: Text('Editar')),
              const PopupMenuItem(value: 'copy', child: Text('Duplicar y editar')),
              if (!t.isBuiltIn)
                PopupMenuItem(value: 'delete', child: Text('Eliminar', style: TextStyle(color: AppColors.error))),
            ],
          ),
        ]),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          MacroTag(label: '${t.plan.length} lanzamientos', color: AppColors.primary, icon: Icons.sports_baseball_outlined),
          MacroTag(label: '$reds diagonal roja', color: _red),
          MacroTag(label: '${t.plan.length - reds} diagonal azul', color: _blue),
          if (t.plan.rubrics.isNotEmpty)
            MacroTag(label: 'Niveles propios', color: AppColors.chart4, icon: Icons.edit_note_rounded),
          if (t.isBuiltIn) MacroTag(label: 'Toca para duplicarla', color: AppColors.iconMuted),
        ]),
        const SizedBox(height: AppSpace.s8),
        SaremasPlanStrip(plan: t.plan),
      ]),
    );
  }
}

/// Lanzamientos de una prueba en orden, coloreados por diagonal.
class SaremasPlanStrip extends StatelessWidget {
  final SaremasPlan plan;
  const SaremasPlanStrip({super.key, required this.plan});

  @override
  Widget build(BuildContext context) {
    if (plan.items.isEmpty) {
      return Text('Sin lanzamientos', style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label));
    }
    return Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
      for (final it in plan.items)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
          decoration: BoxDecoration(
            color: _diagColor(it.diagonal).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _diagColor(it.diagonal).withValues(alpha: 0.45)),
          ),
          child: Text('${it.number}. ${it.component}',
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        ),
    ]);
  }
}

// ══════════════════════════════════════════════════════════════════════
// EDITOR DE LA PRUEBA
// ══════════════════════════════════════════════════════════════════════

class SaremasTemplateEditorScreen extends StatefulWidget {
  final SaremasTemplate template;
  const SaremasTemplateEditorScreen({super.key, required this.template});

  @override
  State<SaremasTemplateEditorScreen> createState() => _SaremasTemplateEditorScreenState();
}

class _SaremasTemplateEditorScreenState extends State<SaremasTemplateEditorScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.template.name);
  late final TextEditingController _description = TextEditingController(text: widget.template.description ?? '');
  late List<SaremasPlanItem> _items = [...widget.template.plan.items];
  late final Map<String, List<String>> _rubrics = {
    for (final e in widget.template.plan.rubrics.entries) e.key: [...e.value],
  };
  bool _dirty = false;
  bool _saving = false;

  static const _maxItems = 60;

  SaremasPlan get _plan => SaremasPlan(
        items: [for (var i = 0; i < _items.length; i++) _items[i].copyWith(number: i + 1)],
        rubrics: _rubrics,
      );

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _touch(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  // ── Lanzamientos ────────────────────────────────────────────────

  Future<void> _add() async {
    if (_items.length >= _maxItems) {
      showMacroSnack(context, 'La prueba puede tener máximo $_maxItems lanzamientos.', error: true);
      return;
    }
    final c = await _pickComponent(context);
    if (c == null) return;
    _touch(() => _items.add(SaremasPlanItem(
          number: _items.length + 1,
          component: c,
          diagonal: _items.isEmpty ? 'Roja' : _items.last.diagonal,
        )));
  }

  Future<void> _change(int i) async {
    final c = await _pickComponent(context, current: _items[i].component);
    if (c == null) return;
    _touch(() => _items[i] = _items[i].copyWith(component: c));
  }

  void _toggleDiagonal(int i) =>
      _touch(() => _items[i] = _items[i].copyWith(diagonal: _items[i].isRed ? 'Azul' : 'Roja'));

  void _duplicate(int i) {
    if (_items.length >= _maxItems) return;
    _touch(() => _items.insert(i + 1, _items[i]));
  }

  void _remove(int i) => _touch(() => _items.removeAt(i));

  /// Repite toda la lista en la otra diagonal (ej. 7 en roja → 7 más en azul).
  void _mirror() {
    if (_items.isEmpty || _items.length * 2 > _maxItems) {
      showMacroSnack(context, 'No caben: máximo $_maxItems lanzamientos.', error: true);
      return;
    }
    _touch(() => _items = [
          ..._items,
          for (final it in _items) it.copyWith(diagonal: it.isRed ? 'Azul' : 'Roja'),
        ]);
  }

  void _setAllDiagonal(String? d) => _touch(() {
        _items = [
          for (var i = 0; i < _items.length; i++)
            _items[i].copyWith(diagonal: d ?? ((i ~/ 7).isEven ? 'Roja' : 'Azul')),
        ];
      });

  Future<void> _editRubric(String component) async {
    final result = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
      builder: (_) => _RubricEditorScreen(
        component: component,
        current: _plan.rubricFor(component),
        diagonal: _items.firstWhere((i) => i.component == component, orElse: () => _items.first).diagonal,
      ),
    ));
    if (result == null) return;
    _touch(() {
      if (result.every((t) => t.isEmpty)) {
        _rubrics.remove(component);
      } else {
        _rubrics[component] = result;
      }
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showMacroSnack(context, 'Ponle un nombre a la prueba.', error: true);
      return;
    }
    if (_items.isEmpty) {
      showMacroSnack(context, 'Agrega al menos un lanzamiento.', error: true);
      return;
    }
    setState(() => _saving = true);
    final t = SaremasTemplate(
      id: widget.template.isBuiltIn ? null : widget.template.id,
      name: _name.text.trim(),
      description: _description.text.trim().isEmpty ? null : _description.text.trim(),
      plan: _plan,
    );
    final r = await SaremasTemplateService.instance.save(t);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    _dirty = false;
    showMacroSnack(context, widget.template.id == null ? 'Prueba creada' : 'Prueba actualizada', success: true);
    Navigator.of(context).pop(true);
  }

  Future<bool> _confirmDiscard() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cambios sin guardar'),
        content: const Text('¿Salir sin guardar la prueba?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir editando')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salir')),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final reds = _items.where((i) => i.isRed).length;
    final components = _plan.components;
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
          elevation: 0,
          title: Text(widget.template.id == null ? 'Nueva prueba' : 'Editar prueba',
              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s8),
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.save_outlined, size: 18),
                label: const Text('Guardar'),
              ),
            ),
          ],
        ),
        body: ResponsiveUtils.constrainedContainer(
          maxWidth: 900,
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s40),
            buildDefaultDragHandles: false,
            itemCount: _items.length,
            onReorder: (from, to) => _touch(() {
              final target = to > from ? to - 1 : to;
              final it = _items.removeAt(from);
              _items.insert(target, it);
            }),
            header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _name,
                maxLength: 120,
                onChanged: (_) => _dirty = true,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la prueba',
                  hintText: 'Ej.: SAREMAS corta de romper y arrimar',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpace.s6),
              TextField(
                controller: _description,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => _dirty = true,
                decoration: const InputDecoration(labelText: 'Descripción (opcional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: AppSpace.s8),
              Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                MacroTag(label: '${_items.length} lanzamientos', color: AppColors.primary, icon: Icons.sports_baseball_outlined),
                MacroTag(label: '$reds en roja', color: _red),
                MacroTag(label: '${_items.length - reds} en azul', color: _blue),
                MacroTag(label: 'Máximo ${_items.length * 5} puntos', color: AppColors.primary, icon: Icons.emoji_events_outlined),
              ]),
              const SizedBox(height: AppSpace.s16),
              Row(children: [
                const Expanded(child: MacroSectionTitle(title: 'Orden de evaluación', icon: Icons.format_list_numbered_rounded)),
                PopupMenuButton<String>(
                  tooltip: 'Diagonales',
                  icon: const Icon(Icons.swap_horiz_rounded),
                  onSelected: (v) {
                    if (v == 'mirror') _mirror();
                    if (v == 'red') _setAllDiagonal('Roja');
                    if (v == 'blue') _setAllDiagonal('Azul');
                    if (v == 'blocks') _setAllDiagonal(null);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'mirror', child: Text('Repetir todo en la otra diagonal')),
                    PopupMenuItem(value: 'blocks', child: Text('Alternar diagonal cada 7')),
                    PopupMenuItem(value: 'red', child: Text('Todo en diagonal roja')),
                    PopupMenuItem(value: 'blue', child: Text('Todo en diagonal azul')),
                  ],
                ),
              ]),
              Text('Arrastra para cambiar el orden. Toca la diagonal para cambiarla.',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s8),
              if (_items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(AppSpace.s20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text('Agrega el primer componente técnico a evaluar.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                ),
            ]),
            footer: Column(
              key: const ValueKey('footer'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpace.s8),
                OutlinedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Agregar lanzamiento'),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: AppSpace.s12)),
                ),
                if (components.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s20),
                  const MacroSectionTitle(title: 'Qué vale cada nivel', icon: Icons.stairs_outlined),
                  const SizedBox(height: AppSpace.s4),
                  Text('Revisa o reescribe la descripción de los niveles 0 a 5 de cada componente de esta prueba.',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s8),
                  for (final c in components) _rubricRow(c),
                ],
              ],
            ),
            itemBuilder: (_, i) => _itemRow(i),
          ),
        ),
      ),
    );
  }

  Widget _itemRow(int i) {
    final it = _items[i];
    final info = saremasComponent(it.component);
    final c = _diagColor(it.diagonal);
    final newBlock = i > 0 && i % 7 == 0;
    return Container(
      key: ValueKey('item-$i-${it.component}-${it.diagonal}-${_items.length}'),
      margin: EdgeInsets.only(bottom: AppSpace.s6, top: newBlock ? AppSpace.s8 : 0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: c, width: 4)),
      ),
      child: Row(children: [
        ReorderableDragStartListener(
          index: i,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s12),
            child: Icon(Icons.drag_indicator_rounded, color: AppColors.iconMuted),
          ),
        ),
        CircleAvatar(
          radius: 14,
          backgroundColor: c.withValues(alpha: 0.12),
          child: Text('${i + 1}', style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: AppType.label)),
        ),
        const SizedBox(width: AppSpace.s8),
        Icon(info.icon, size: 20, color: AppColors.primary),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: InkWell(
            onTap: () => _change(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.component, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
                Text(info.hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ),
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _toggleDiagonal(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14)),
            child: Text(it.diagonal, style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.label)),
          ),
        ),
        PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'change') _change(i);
            if (v == 'dup') _duplicate(i);
            if (v == 'levels') _editRubric(it.component);
            if (v == 'delete') _remove(i);
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'change', child: Text('Cambiar componente')),
            PopupMenuItem(value: 'dup', child: Text('Duplicar')),
            PopupMenuItem(value: 'levels', child: Text('Ver / editar niveles')),
            PopupMenuItem(value: 'delete', child: Text('Quitar', style: TextStyle(color: AppColors.error))),
          ],
        ),
      ]),
    );
  }

  Widget _rubricRow(String component) {
    final info = saremasComponent(component);
    final own = _plan.hasOwnRubric(component);
    final count = _items.where((i) => i.component == component).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: Icon(info.icon, color: AppColors.primary),
          title: Text(component, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('$count ${count == 1 ? 'lanzamiento' : 'lanzamientos'} · ${own ? 'Niveles propios' : 'Niveles estándar'}'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _editRubric(component),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// ELEGIR COMPONENTE
// ══════════════════════════════════════════════════════════════════════

Future<String?> _pickComponent(BuildContext context, {String? current}) {
  return showAppModal<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _ComponentPicker(current: current),
  );
}

class _ComponentPicker extends StatefulWidget {
  final String? current;
  const _ComponentPicker({this.current});

  @override
  State<_ComponentPicker> createState() => _ComponentPickerState();
}

class _ComponentPickerState extends State<_ComponentPicker> {
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s20),
          children: [
            const Text('Componente técnico', style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
            const SizedBox(height: AppSpace.s8),
            for (final c in kSaremasComponents)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s6),
                leading: Icon(c.icon, color: AppColors.primary),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(c.hint),
                selected: c.name == widget.current,
                trailing: c.name == widget.current ? Icon(Icons.check_rounded, color: AppColors.primary) : null,
                onTap: () => Navigator.pop(context, c.name),
              ),
            const Divider(height: 24),
            const Text('Componente propio', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpace.s4),
            Text('Se califica con los niveles de "libre"; puedes reescribirlos.',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _custom,
                  maxLength: 40,
                  decoration: const InputDecoration(hintText: 'Ej.: Tabla (banda)', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              FilledButton(
                onPressed: () {
                  final v = _custom.text.trim();
                  if (v.isNotEmpty) Navigator.pop(context, v);
                },
                child: const Text('Usar'),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// EDITAR LOS NIVELES 0-5 DE UN COMPONENTE
// ══════════════════════════════════════════════════════════════════════

class _RubricEditorScreen extends StatefulWidget {
  final String component;
  final List<String> current;
  final String diagonal;
  const _RubricEditorScreen({required this.component, required this.current, required this.diagonal});

  @override
  State<_RubricEditorScreen> createState() => _RubricEditorScreenState();
}

class _RubricEditorScreenState extends State<_RubricEditorScreen> {
  late final List<String> _defaults = saremasComponent(widget.component).defaultRubric;
  late final List<TextEditingController> _ctrl = [
    for (var i = 0; i < 6; i++) TextEditingController(text: widget.current[i]),
  ];

  @override
  void dispose() {
    for (final c in _ctrl) {
      c.dispose();
    }
    super.dispose();
  }

  /// Vacío = estándar.
  List<String> get _result => [
        for (var i = 0; i < 6; i++) _ctrl[i].text.trim() == _defaults[i] ? '' : _ctrl[i].text.trim(),
      ];

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Niveles · ${widget.component}',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              for (var i = 0; i < 6; i++) {
                _ctrl[i].text = _defaults[i];
              }
            }),
            child: const Text('Restablecer'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
            child: FilledButton(onPressed: () => Navigator.pop(context, _result), child: const Text('Listo')),
          ),
        ],
      ),
      body: ResponsiveUtils.constrainedContainer(
        maxWidth: 900,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s40),
          children: [
            Text(
              'Así verá el evaluador cada nivel. La animación es la misma para todos; '
              'el texto lo puedes adaptar a tu criterio.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s12),
            for (var level = 5; level >= 0; level--) _levelRow(level),
          ],
        ),
      ),
    );
  }

  Widget _levelRow(int level) {
    final color = saremasLevelColor(level);
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 560;
      final anim = SizedBox(
        width: wide ? 220 : double.infinity,
        child: SaremasLevelAnimation(component: widget.component, diagonal: widget.diagonal, level: level),
      );
      final field = TextField(
        controller: _ctrl[level],
        minLines: 2,
        maxLines: 4,
        maxLength: 300,
        decoration: InputDecoration(
          labelText: 'Nivel $level',
          border: const OutlineInputBorder(),
          helperText: _ctrl[level].text.trim() == _defaults[level] ? 'Estándar' : 'Propio',
        ),
        onChanged: (_) => setState(() {}),
      );
      return Container(
        margin: const EdgeInsets.only(bottom: AppSpace.s12),
        padding: const EdgeInsets.all(AppSpace.s8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border(left: BorderSide(color: color, width: 5)),
        ),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [anim, const SizedBox(width: AppSpace.s12), Expanded(child: field)])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [anim, const SizedBox(height: AppSpace.s8), field]),
      );
    });
  }
}
