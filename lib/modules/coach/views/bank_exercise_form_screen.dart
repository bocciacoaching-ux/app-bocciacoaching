import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/exercise_bank_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/bank_exercise.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../../data/models/team.dart';
import '../../../data/providers/team_provider.dart';
import '../widgets/macrocycle_style.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import 'play_editor_screen.dart';
import '../widgets/section_setup_widgets.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
  /// Bloques del banco: los del Modelo COA y los propios del entrenador.
  List<BankBlock> _blocks = ExerciseBankService.instance.cachedBlocks ?? BankBlock.standard;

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

  /// Jugada animada del ejercicio.
  PlayScript _play = PlayScript();
  final _playDesc = TextEditingController();
  bool _drafting = false;
  bool _fromAi = false;

  /// Cambia cuando se reemplaza la jugada (reinicia el editor).
  Key _playKey = UniqueKey();

  bool get _editing => widget.exercise != null;

  @override
  void initState() {
    super.initState();
    final e = widget.exercise ?? widget.copyOf;
    if (e != null) {
      _name.text = widget.copyOf != null ? 'bankExerciseForm.miVersion'.trParams({'a': '${e.name}'}) : e.name;
      _code.text = widget.copyOf != null ? '' : e.code;
      _objective.text = e.objective ?? '';
      _description.text = e.description ?? '';
      _component = e.componentKey.isEmpty ? 'propulsion' : e.componentKey;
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
      _play = PlayScript.tryParse(e.playJson) ?? PlayScript();
      _playDesc.text = _play.description ?? '';
    } else if ((widget.componentKey ?? '').isNotEmpty) {
      _component = widget.componentKey!;
    }
    _loadBlocks();
    if (_teamId == null) {
      try {
        _teamId = context.read<TeamProvider>().selectedTeam?.teamId;
      } catch (_) {}
    }
  }

  Future<void> _loadBlocks() async {
    final r = await ExerciseBankService.instance.blocks();
    if (!mounted || !r.ok) return;
    setState(() {
      _blocks = r.data!;
      // Copia de un ejercicio en un bloque de otro entrenador: va a Propulsión.
      if (!_blocks.any((b) => b.key == _component) && !_editing) _component = 'propulsion';
    });
  }

  String get _componentName =>
      _blocks.where((b) => b.key == _component).firstOrNull?.name ??
      (widget.exercise ?? widget.copyOf)?.componentName ??
      'bankExerciseForm.propulsion'.tr;

  Future<void> _newBlock() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('bankExerciseForm.nuevoBloqueEntrenamiento'.tr),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('bankExerciseForm.soloTuLoVes'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: _dec('microPlanner.nombreBloque'.tr, hint: 'bankExerciseForm.ejFuerzaExplosiva'.tr),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, controller.text), child: Text('teamMacrocycle.crear'.tr)),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    final r = await ExerciseBankService.instance.createBlock(name.trim());
    if (!mounted) return;
    if (!r.ok) return showMacroSnack(context, r.error!, error: true);
    setState(() {
      _blocks = [..._blocks, r.data!];
      _component = r.data!.key;
    });
    ExerciseBankService.instance.cachedBlocks = _blocks;
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _objective, _description, _throws, _perSet, _hits, _playDesc]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());
  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showMacroSnack(context, 'bankExerciseForm.escribeNombreEjercicio'.tr, error: true);
      return;
    }
    final hits = _int(_hits);
    _play.description = _playDesc.text.trim().isEmpty ? null : _playDesc.text.trim();
    final draft = BankExercise(
      id: widget.exercise?.id ?? '',
      componentKey: _component,
      componentName: _componentName,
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
      playJson: _play.encode(),
    );
    setState(() => _saving = true);
    final r = await ExerciseBankService.instance.save(draft, id: _editing ? widget.exercise!.id : null);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    showMacroSnack(context, _editing ? 'bf.actualizado'.tr : 'bankExerciseForm.ejercicioGuardadoBanco'.tr, success: true);
    Navigator.of(context).pop(r.data);
  }

  /// Abre el editor de la jugada (herramientas, acciones y pasos) en pantalla completa.
  Future<void> _openPlayEditor() async {
    _play.description = _playDesc.text.trim().isEmpty ? null : _playDesc.text.trim();
    final edited = await Navigator.of(context).push<PlayScript>(MaterialPageRoute(
      builder: (_) => PlayEditorScreen(
        initial: _play,
        title: _name.text.trim().isEmpty ? 'pe.jugada'.tr : 'bankExerciseForm.jugada'.trParams({'a': '${_name.text.trim()}'}),
        ownColor: _setup.ballColor == 'azul' ? 'azul' : 'roja',
        ownBox: _setup.box ?? (_setup.ballColor == 'azul' ? 4 : 3),
      ),
    ));
    if (edited == null || !mounted) return;
    setState(() {
      edited.description = _play.description;
      edited.caption = _play.caption;
      _play = edited;
      _playKey = UniqueKey();
    });
  }

  /// Pide a la IA el borrador de la jugada a partir de la descripción.
  Future<void> _draftPlay() async {
    final text = _playDesc.text.trim();
    if (text.length < 15) {
      showMacroSnack(context, 'bankExerciseForm.describeJugadaConPoco'.tr, error: true);
      return;
    }
    if (!_play.isEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('bankExerciseForm.reemplazarJugada'.tr),
          content: Text('bankExerciseForm.borradorNuevoReemplazaJugada'.tr),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('bankExerciseForm.reemplazar'.tr)),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _drafting = true);
    final r = await ExerciseBankService.instance.draftPlay(
      description: text,
      componentKey: _component,
      code: _code.text.trim().isEmpty ? null : _code.text.trim(),
      name: _name.text.trim(),
      ballColor: _setup.ballColor,
      box: _setup.box,
    );
    if (!mounted) return;
    setState(() => _drafting = false);
    final play = r.ok ? PlayScript.tryParse(r.data) : null;
    if (play == null) {
      showMacroSnack(context, r.error ?? 'bankExerciseForm.iaNoDevolvioJugada'.tr, error: true);
      return;
    }
    setState(() {
      play.description = text;
      _play = play;
      _fromAi = true;
      _playKey = UniqueKey();
    });
    showMacroSnack(context, 'bankExerciseForm.borradorListoRevisaloCancha'.tr, success: true);
  }

  Future<void> _editSetup() async {
    final v = await showSectionSetupSheet(context,
        title: 'bankExerciseForm.montajePorDefecto'.tr, initial: _setup, throws: _int(_throws) ?? 0, applyLabel: 'bankExerciseForm.usarEsteMontaje'.tr);
    if (v != null && mounted) setState(() => _setup = v);
  }

  // ── UI ────────────────────────────────────────────────────────────

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s6),
        child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm, color: AppColors.textSecondary)),
      );

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        isDense: true,
      );

  /// Escritorio: dos columnas (datos a la izquierda, jugada a la derecha con su propio scroll).
  static const double _twoColumns = 1000;

  /// Tablet: una columna con secciones lado a lado.
  static const double _pairs = 700;

  @override
  Widget build(BuildContext context) {
    List<Team> teams = const [];
    try {
      teams = context.watch<TeamProvider>().teams;
    } catch (_) {}
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        centerTitle: true,
        title: Text(_editing ? 'bankExerciseForm.editarEjercicio'.tr : 'microPlanner.nuevoEjercicio'.tr,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
      ),
      bottomNavigationBar: _saveBar(),
      body: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        if (w >= _twoColumns) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1360),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 23,
                  child: ListView(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s6, AppSpace.s24), children: [
                    _generalCard(pairs: true),
                    const SizedBox(height: AppSpace.s12),
                    _pair(_audienceCard(), _visibilityCard(teams)),
                    const SizedBox(height: AppSpace.s12),
                    _defaultsCard(pairs: true),
                  ]),
                ),
                Expanded(
                  flex: 20,
                  child: ListView(padding: const EdgeInsets.fromLTRB(AppSpace.s6, AppSpace.s12, AppSpace.s16, AppSpace.s24), children: [
                    _playCard(courtHeight: 340),
                  ]),
                ),
              ]),
            ),
          );
        }
        final pairs = w >= _pairs;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: pairs ? 980 : 720),
            child: ListView(padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s24), children: [
              _generalCard(pairs: pairs),
              const SizedBox(height: AppSpace.s12),
              if (pairs) _pair(_audienceCard(), _visibilityCard(teams)) else ...[
                _audienceCard(),
                const SizedBox(height: AppSpace.s12),
              ],
              if (pairs) const SizedBox(height: AppSpace.s12),
              _defaultsCard(pairs: pairs),
              const SizedBox(height: AppSpace.s12),
              _playCard(courtHeight: pairs ? 300 : 260),
              if (!pairs) ...[
                const SizedBox(height: AppSpace.s12),
                _visibilityCard(teams),
              ],
            ]),
          ),
        );
      }),
    );
  }

  /// Dos tarjetas lado a lado.
  Widget _pair(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: AppSpace.s12),
        Expanded(child: b),
      ]);

  Widget _title(String text) => Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body));

  Widget _saveBar() => Material(
        color: AppColors.surface,
        elevation: AppElevation.lg,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
            child: LayoutBuilder(builder: (context, c) {
              final save = AppButton.primary(onPressed: _saving ? null : _save, icon: _saving
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                    : const Icon(Symbols.save_rounded, size: 20), child: Text(_editing ? 'pf.guardarCambios'.tr : 'bankExerciseForm.guardarBanco'.tr));
              final cancel = TextButton(
                onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
                child: Text('comun.cancelar'.tr),
              );
              if (c.maxWidth < _pairs) {
                return Row(children: [cancel, const SizedBox(width: AppSpace.s8), Expanded(child: save)]);
              }
              return Row(children: [
                Expanded(
                  child: Text('bankExerciseForm.guardaTuBancoEjercicios'.tr,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ),
                cancel,
                const SizedBox(width: AppSpace.s8),
                save,
              ]);
            }),
          ),
        ),
      );

  Widget _generalCard({required bool pairs}) {
    final objective = TextField(
      controller: _objective,
      maxLength: 500,
      maxLines: pairs ? 4 : 2,
      minLines: pairs ? 3 : 1,
      textCapitalization: TextCapitalization.sentences,
      decoration: _dec('bankExerciseForm.objetivoGanaAtleta'.tr),
    );
    final description = TextField(
      controller: _description,
      maxLength: 2000,
      maxLines: pairs ? 6 : 5,
      minLines: pairs ? 3 : 2,
      textCapitalization: TextCapitalization.sentences,
      decoration: _dec('bankExerciseForm.comoHaceOpcional'.tr, hint: 'bankExerciseForm.consignasVariantesProgresion'.tr),
    );
    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title('bankExerciseForm.datosEjercicio'.tr),
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _name,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: _dec('comp.nombre'.tr, hint: 'bankExerciseForm.ejEscaleraDistancias'.tr),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          SizedBox(
            width: pairs ? 130 : 96,
            child: TextField(
              controller: _code,
              maxLength: 10,
              decoration: _dec('bankExerciseForm.codigo'.tr, hint: 'bankExerciseForm.auto'.tr),
            ),
          ),
        ]),
        _label('bankExerciseForm.bloqueEntrenamiento'.tr),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final b in _blocks)
            ChoiceChip(
              avatar: b.isCustom ? const Icon(Symbols.dashboard_customize_rounded, size: 16) : null,
              label: Text(b.name),
              selected: _component == b.key,
              onSelected: (_) => setState(() => _component = b.key),
            ),
          if (!_blocks.any((b) => b.key == _component))
            ChoiceChip(label: Text(_componentName), selected: true, onSelected: (_) {}),
          ActionChip(
            avatar: Icon(Symbols.add_rounded, size: 18, color: AppColors.primary),
            label: Text('microPlanner.nuevoBloque'.tr),
            onPressed: _newBlock,
          ),
        ]),
        const SizedBox(height: AppSpace.s12),
        if (pairs)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: objective),
            const SizedBox(width: AppSpace.s12),
            Expanded(child: description),
          ])
        else ...[
          objective,
          const SizedBox(height: AppSpace.s6),
          description,
        ],
        _label('bankExerciseForm.metodoEstilo'.tr),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final e in BankExercise.methodLabels.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: _method == e.key,
              onSelected: (_) => setState(() => _method = e.key),
            ),
        ]),
      ]),
    );
  }

  // Jugada: descripción → borrador con IA → corrección en la cancha.
  Widget _playCard({required double courtHeight}) => MacroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: _title('pe.jugada'.tr)),
            if (_fromAi)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Text('bankExerciseForm.borradorIa'.tr,
                    style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primary)),
              ),
          ]),
          Text('bankExerciseForm.describeComoComportanBochas'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s8),
          TextField(
            controller: _playDesc,
            maxLength: 2000,
            maxLines: 6,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: _dec('bankExerciseForm.describeJugada'.tr,
                hint: 'bankExerciseForm.ejBlanca65'.tr),
          ),
          Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            AppButton.primary(onPressed: _drafting ? null : _draftPlay, icon: _drafting
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                  : const Icon(Symbols.auto_awesome_rounded, size: 18), color: AppColors.chart3, child: Text(_drafting ? 'bankExerciseForm.generando'.tr : 'bankExerciseForm.generarAnimacion'.tr)),
            if (!_play.isEmpty)
              TextButton(
                onPressed: () => setState(() {
                  _play.balls.clear();
                  _play.throws.clear();
                  _play.elements.clear();
                  _fromAi = false;
                  _playKey = UniqueKey();
                }),
                child: Text('bankExerciseForm.quitarJugada'.tr),
              ),
          ]),
          const SizedBox(height: AppSpace.s12),
          if (!_play.isEmpty) ...[
            // Vista previa: la animación que verá el atleta.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: courtHeight),
              child: BocciaShotAnimation(
                key: _playKey,
                code: null,
                name: '',
                partName: '',
                setup: _setup,
                ownDiagonal: false,
                script: _play,
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            for (var i = 0; i < _play.throws.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s4),
                child: Text('${i + 1}. ${describeThrow(_play, i)}', style: const TextStyle(fontSize: AppType.label)),
              ),
            const SizedBox(height: AppSpace.s8),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton.secondary(onPressed: _openPlayEditor, icon: const Icon(Symbols.sports_handball_rounded, size: 18), child: Text(_play.isEmpty ? 'bankExerciseForm.armarJugadaCancha'.tr : 'bankExerciseForm.editarJugadaCancha'.tr)),
          ),
          if (_fromAi)
            Padding(
              padding: EdgeInsets.only(top: AppSpace.s8),
              child: Text('bankExerciseForm.revisaBorradorSiAlgo'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ),
        ]),
      );

  Widget _audienceCard() => MacroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title('bankExerciseForm.paraQuien'.tr),
          _label('bankExerciseForm.modalidadVacioTodas'.tr),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (final m in SectionSetup.modalities)
              FilterChip(
                label: Text(SectionSetup.modalityLabel(m)),
                selected: _modalities.contains(m),
                onSelected: (v) => setState(() => v ? _modalities.add(m) : _modalities.remove(m)),
              ),
          ]),
          _label('bankExerciseForm.categoriaVacioTodas'.tr),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (final c in const ['BC1', 'BC2', 'BC3', 'BC4'])
              FilterChip(
                label: Text(c),
                selected: _categories.contains(c),
                onSelected: (v) => setState(() => v ? _categories.add(c) : _categories.remove(c)),
              ),
          ]),
          _label('comp.nivel'.tr),
          SegmentedButton<String>(
            segments: [
              for (final e in BankExercise.levelLabels.entries) ButtonSegment(value: e.key, label: Text(e.value)),
            ],
            selected: {_level},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _level = v.first),
          ),
        ]),
      );

  Widget _visibilityCard(List<Team> teams) => MacroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title('bankExerciseForm.quienLoVe'.tr),
          const SizedBox(height: AppSpace.s8),
          SegmentedButton<String>(
            segments: [
              for (final e in BankExercise.visibilityLabels.entries) ButtonSegment(value: e.key, label: Text(e.value)),
            ],
            selected: {_visibility},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _visibility = v.first),
          ),
          if (_visibility == 'equipo' && teams.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            DropdownButtonFormField<String>(
              initialValue: teams.any((t) => t.teamId == _teamId) ? _teamId : teams.first.teamId,
              decoration: _dec('teamMacrocycle.equipo'.tr),
              items: [for (final t in teams) DropdownMenuItem(value: t.teamId, child: Text(t.nameTeam))],
              onChanged: (v) => setState(() => _teamId = v),
            ),
          ],
          const SizedBox(height: AppSpace.s6),
          Text(
            switch (_visibility) {
              'equipo' => 'bankExerciseForm.loVenEntrenadoresEquipo'.tr,
              'publico' => 'bankExerciseForm.loVenTodosEntrenadores'.tr,
              _ => 'bankExerciseForm.soloTuLoVes2'.tr,
            },
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
        ]),
      );

  Widget _defaultsCard({required bool pairs}) {
    final goal = SegmentedButton<String>(
      segments: [
        ButtonSegment(value: 'volumen', label: Text('microPlanner.volumen'.tr)),
        ButtonSegment(value: 'aciertos', label: Text('microPlanner.soloAciertos'.tr)),
      ],
      selected: {_goal},
      showSelectedIcon: false,
      onSelectionChanged: (v) => setState(() => _goal = v.first),
    );
    final numbers = Row(children: [
      Expanded(
        child: TextField(
          controller: _throws,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: _dec(_goal == 'aciertos' ? 'microPlanner.topeLanzamientos'.tr : 'sx.lanzamientos'.tr),
        ),
      ),
      const SizedBox(width: AppSpace.s8),
      if (_goal == 'volumen') ...[
        Expanded(
          child: TextField(
            controller: _perSet,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _dec('bankExerciseForm.porTanda'.tr, hint: 'bankExerciseForm.equipo'.tr),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
      ],
      Expanded(
        child: TextField(
          controller: _hits,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: _dec(_goal == 'aciertos' ? 'mp.aciertosPedidos'.tr : 'bankExerciseForm.aciertosMinTanda'.tr),
        ),
      ),
    ]);
    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title('bankExerciseForm.valoresPorDefecto'.tr),
        Text('bankExerciseForm.usanAgregarloDiaPlanificador'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        _label('bankExerciseForm.meta'.tr),
        if (pairs)
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 2, child: goal),
            const SizedBox(width: AppSpace.s12),
            Expanded(flex: 3, child: numbers),
          ])
        else ...[
          goal,
          const SizedBox(height: AppSpace.s12),
          numbers,
        ],
        _label('bankExerciseForm.montajeCancha'.tr),
        if (!_setup.isEmpty) ...[SectionSetupChips(setup: _setup, dense: false), const SizedBox(height: AppSpace.s8)],
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton.secondary(onPressed: _editSetup, icon: const Icon(Symbols.tune_rounded, size: 18), child: Text(_setup.isEmpty ? 'bankExerciseForm.definirModalidadCajonBlanca'.tr : 'bankExerciseForm.cambiarMontaje'.tr)),
        ),
      ]),
    );
  }
}
