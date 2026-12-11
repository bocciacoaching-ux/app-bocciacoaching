import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/exercise_bank_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/bank_exercise.dart';
import '../../../data/models/section_setup.dart';
import '../../../data/models/team.dart';
import '../../../data/providers/team_provider.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/section_setup_widgets.dart';

/// Crear o editar un ejercicio del banco. Con [copyOf] crea uno propio a partir
/// de otro (p. ej. uno del Modelo COA).
class BankExerciseFormScreen extends StatefulWidget {
  final BankExercise? exercise;
  final BankExercise? copyOf;

  /// Componente inicial al crear (propulsion, saremas, 2x1, escenarios).
  final String? componentKey;

  const BankExerciseFormScreen({super.key, this.exercise, this.copyOf, this.componentKey});

  @override
  State<BankExerciseFormScreen> createState() => _BankExerciseFormScreenState();
}

class _BankExerciseFormScreenState extends State<BankExerciseFormScreen> {
  static const components = {
    'propulsion': 'Propulsión',
    'saremas': 'SAREMAS+',
    '2x1': '2x1',
    'escenarios': 'Escenarios de juego',
  };

  final _name = TextEditingController();
  final _code = TextEditingController();
  final _objective = TextEditingController();
  final _description = TextEditingController();
  final _throws = TextEditingController();
  final _perSet = TextEditingController();
  final _hits = TextEditingController();

  String _component = 'propulsion';
  String _method = 'propio';
  String _level = 'intermedio';
  final Set<String> _modalities = {};
  final Set<String> _categories = {};
  String _goal = 'volumen';
  SectionSetup _setup = SectionSetup.empty;
  String _visibility = 'privado';
  String? _teamId;
  bool _saving = false;

  bool get _editing => widget.exercise != null;

  @override
  void initState() {
    super.initState();
    final e = widget.exercise ?? widget.copyOf;
    if (e != null) {
      _name.text = widget.copyOf != null ? '${e.name} (mi versión)' : e.name;
      _code.text = widget.copyOf != null ? '' : e.code;
      _objective.text = e.objective ?? '';
      _description.text = e.description ?? '';
      _component = components.containsKey(e.componentKey) ? e.componentKey : 'propulsion';
      _method = widget.copyOf != null && e.method == 'coa' ? 'coa' : e.method;
      _level = e.level;
      _modalities.addAll(e.modalities);
      _categories.addAll(e.categories);
      _throws.text = e.defaultThrows?.toString() ?? '';
      _perSet.text = e.throwsPerSet?.toString() ?? '';
      _goal = e.goalMode == 'aciertos' ? 'aciertos' : 'volumen';
      _hits.text = (_goal == 'aciertos' ? e.targetHits : e.minHitsPerSet)?.toString() ?? '';
      _setup = e.setup;
      _visibility = widget.copyOf != null ? 'privado' : e.visibility;
      _teamId = e.teamId;
    } else if (widget.componentKey != null && components.containsKey(widget.componentKey)) {
      _component = widget.componentKey!;
    }
    if (_teamId == null) {
      try {
        _teamId = context.read<TeamProvider>().selectedTeam?.teamId;
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _objective, _description, _throws, _perSet, _hits]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());
  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showMacroSnack(context, 'Escribe el nombre del ejercicio.', error: true);
      return;
    }
    final hits = _int(_hits);
    final draft = BankExercise(
      id: widget.exercise?.id ?? '',
      componentKey: _component,
      componentName: components[_component]!,
      code: _code.text.trim(),
      name: _name.text.trim(),
      objective: _text(_objective),
      description: _text(_description),
      method: _method,
      modalities: _modalities.toList(),
      categories: _categories.toList()..sort(),
      level: _level,
      defaultThrows: _int(_throws),
      throwsPerSet: _goal == 'aciertos' ? null : _int(_perSet),
      goalMode: _goal,
      minHitsPerSet: _goal == 'volumen' ? hits : null,
      targetHits: _goal == 'aciertos' ? hits : null,
      setup: _setup,
      visibility: _visibility,
      teamId: _visibility == 'equipo' ? _teamId : null,
    );
    setState(() => _saving = true);
    final r = await ExerciseBankService.instance.save(draft, id: _editing ? widget.exercise!.id : null);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    showMacroSnack(context, _editing ? 'Ejercicio actualizado' : 'Ejercicio guardado en el banco', success: true);
    Navigator.of(context).pop(r.data);
  }

  Future<void> _editSetup() async {
    final v = await showSectionSetupSheet(context,
        title: 'Montaje por defecto', initial: _setup, throws: _int(_throws) ?? 0, applyLabel: 'Usar este montaje');
    if (v != null && mounted) setState(() => _setup = v);
  }

  // ── UI ────────────────────────────────────────────────────────────

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textSecondary)),
      );

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        isDense: true,
      );

  @override
  Widget build(BuildContext context) {
    List<Team> teams = const [];
    try {
      teams = context.watch<TeamProvider>().teams;
    } catch (_) {}
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(_editing ? 'Editar ejercicio' : 'Nuevo ejercicio',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              MacroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _name,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _dec('Nombre', hint: 'Ej.: Escalera de distancias'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 96,
                      child: TextField(
                        controller: _code,
                        maxLength: 10,
                        decoration: _dec('Código', hint: 'Auto'),
                      ),
                    ),
                  ]),
                  _label('Bloque / componente'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final e in components.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: _component == e.key,
                        onSelected: (_) => setState(() => _component = e.key),
                      ),
                  ]),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _objective,
                    maxLength: 500,
                    maxLines: 2,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _dec('Objetivo: qué gana el atleta'),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _description,
                    maxLength: 2000,
                    maxLines: 5,
                    minLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _dec('Cómo se hace (opcional)', hint: 'Consignas, variantes, progresión…'),
                  ),
                  _label('Método o estilo'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final e in BankExercise.methodLabels.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: _method == e.key,
                        onSelected: (_) => setState(() => _method = e.key),
                      ),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              // Cómo lo verá el atleta: la animación usa el código, el nombre y el montaje.
              MacroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Así lo verá el atleta', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 250),
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_name, _code]),
                      builder: (_, __) => BocciaShotAnimation(
                        code: _code.text.trim().isEmpty ? null : _code.text.trim(),
                        name: _name.text.trim(),
                        partName: components[_component]!,
                        setup: _setup,
                        ownDiagonal: false,
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              MacroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Para quién', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                  _label('Modalidad (vacío = todas)'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final m in SectionSetup.modalities)
                      FilterChip(
                        label: Text(SectionSetup.modalityLabel(m)),
                        selected: _modalities.contains(m),
                        onSelected: (v) => setState(() => v ? _modalities.add(m) : _modalities.remove(m)),
                      ),
                  ]),
                  _label('Categoría (vacío = todas)'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in const ['BC1', 'BC2', 'BC3', 'BC4'])
                      FilterChip(
                        label: Text(c),
                        selected: _categories.contains(c),
                        onSelected: (v) => setState(() => v ? _categories.add(c) : _categories.remove(c)),
                      ),
                  ]),
                  _label('Nivel'),
                  SegmentedButton<String>(
                    segments: [
                      for (final e in BankExercise.levelLabels.entries) ButtonSegment(value: e.key, label: Text(e.value)),
                    ],
                    selected: {_level},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _level = v.first),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              MacroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Valores por defecto', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                  const Text('Se usan al agregarlo a un día; en el planificador se pueden cambiar.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  _label('Meta'),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'volumen', label: Text('Volumen')),
                      ButtonSegment(value: 'aciertos', label: Text('Solo aciertos')),
                    ],
                    selected: {_goal},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _goal = v.first),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _throws,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: _dec(_goal == 'aciertos' ? 'Tope de lanzamientos' : 'Lanzamientos'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (_goal == 'volumen') ...[
                      Expanded(
                        child: TextField(
                          controller: _perSet,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: _dec('Por tanda', hint: 'Del equipo'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: TextField(
                        controller: _hits,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: _dec(_goal == 'aciertos' ? 'Aciertos pedidos' : 'Aciertos mín./tanda'),
                      ),
                    ),
                  ]),
                  _label('Montaje en la cancha'),
                  if (!_setup.isEmpty) ...[SectionSetupChips(setup: _setup, dense: false), const SizedBox(height: 8)],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _editSetup,
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(_setup.isEmpty ? 'Definir modalidad, cajón y blanca' : 'Cambiar montaje'),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              MacroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Quién lo ve', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: [
                      for (final e in BankExercise.visibilityLabels.entries) ButtonSegment(value: e.key, label: Text(e.value)),
                    ],
                    selected: {_visibility},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _visibility = v.first),
                  ),
                  if (_visibility == 'equipo' && teams.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: teams.any((t) => t.teamId == _teamId) ? _teamId : teams.first.teamId,
                      decoration: _dec('Equipo'),
                      items: [for (final t in teams) DropdownMenuItem(value: t.teamId, child: Text(t.nameTeam))],
                      onChanged: (v) => setState(() => _teamId = v),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    switch (_visibility) {
                      'equipo' => 'Lo ven los entrenadores del equipo elegido.',
                      'publico' => 'Lo ven todos los entrenadores de la app.',
                      _ => 'Solo tú lo ves.',
                    },
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(48)),
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                    : const Icon(Icons.save_outlined, size: 20),
                label: Text(_editing ? 'Guardar cambios' : 'Guardar en el banco'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
