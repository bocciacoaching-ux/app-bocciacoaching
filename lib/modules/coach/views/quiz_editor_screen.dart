import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/theory_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/theory.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/theory_widgets.dart';
import 'quiz_results_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Editor de un cuestionario: título, nota para aprobar, orden aleatorio y
/// preguntas (del banco del reglamento o propias), con sus puntos.
class QuizEditorScreen extends StatefulWidget {
  final String? quizId;
  final Quiz? draft;
  const QuizEditorScreen({super.key, this.quizId, this.draft});

  @override
  State<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

class _QuizEditorScreenState extends State<QuizEditorScreen> {
  final _service = TheoryService.instance;
  late Quiz _quiz;
  final _title = TextEditingController();
  final _description = TextEditingController();
  bool _loading = false;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _quiz = widget.draft ?? Quiz();
    _title.text = _quiz.title;
    _description.text = _quiz.description ?? '';
    if (widget.quizId != null) _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await _service.quiz(widget.quizId!);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _quiz = r.data!;
        _title.text = _quiz.title;
        _description.text = _quiz.description ?? '';
      }
    });
    if (!r.ok) showMacroSnack(context, r.error!, error: true);
  }

  void _touch(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  Future<void> _save() async {
    _quiz
      ..title = _title.text.trim()
      ..description = _description.text.trim().isEmpty ? null : _description.text.trim();
    if (_quiz.title.isEmpty) {
      showMacroSnack(context, 'quizEditor.ponleTituloCuestionario'.tr, error: true);
      return;
    }
    if (_quiz.items.isEmpty) {
      showMacroSnack(context, 'quizEditor.agregaMenosPregunta'.tr, error: true);
      return;
    }
    setState(() => _saving = true);
    final r = await _service.saveQuiz(_quiz);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    setState(() {
      _quiz = r.data!;
      _dirty = false;
    });
    showMacroSnack(context, 'qe.guardado'.tr, success: true);
    Navigator.of(context).pop(true);
  }

  Future<void> _addFromBank() async {
    final picked = await Navigator.of(context).push<List<BankQuestion>>(MaterialPageRoute(
      builder: (_) => QuestionBankScreen(alreadyAdded: _quiz.items.map((i) => i.sourceId).whereType<String>().toSet()),
    ));
    if (picked == null || picked.isEmpty) return;
    _touch(() => _quiz.items.addAll(picked.map((q) => q.toItem())));
    if (mounted) showMacroSnack(context, 'qe.agregadas'.trParams({'a': '${picked.length}'}), success: true);
  }

  Future<void> _editItem([int? index]) async {
    final current = index == null ? null : _quiz.items[index];
    final result = await Navigator.of(context).push<QuizItem>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => QuestionEditorScreen(item: current?.copy()),
    ));
    if (result == null) return;
    _touch(() {
      if (index == null) {
        _quiz.items.add(result);
      } else {
        _quiz.items[index] = result;
      }
    });
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('teamForm.salirSinGuardar'.tr),
        content: Text('quizEditor.tienesCambiosSinGuardar'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('communityProfileEdit.seguirEditando'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('changePassword.salir'.tr)),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: AppScaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          title: Text(widget.quizId == null ? 'quizEditor.nuevoCuestionario'.tr : 'quizEditor.editarCuestionario'.tr,
              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
          actions: [
            if (_quiz.id != null)
              IconButton(
                tooltip: 'quizEditor.resultados'.tr,
                icon: Icon(Symbols.bar_chart_rounded, color: AppColors.primary),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => QuizResultsScreen(quizId: _quiz.id!, title: _quiz.title))),
              ),
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s8),
              child: AppButton.primary(onPressed: _saving ? null : _save, icon: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Symbols.save_rounded, size: 18), child: Text('comun.guardar'.tr)),
            ),
          ],
        ),
        body: _loading
            ? Center(child: CircularProgressIndicator(color: AppColors.primary))
            : ResponsiveUtils.constrainedContainer(maxWidth: 900, child: _content()),
      ),
    );
  }

  Widget _content() {
    final items = _quiz.items;
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 120),
      header: _header(),
      footer: _footer(),
      itemCount: items.length,
      buildDefaultDragHandles: false,
      onReorder: (from, to) => _touch(() {
        if (to > from) to--;
        final it = items.removeAt(from);
        items.insert(to, it);
      }),
      itemBuilder: (context, i) => _itemCard(i, items[i], key: ValueKey(items[i])),
    );
  }

  Widget _header() {
    final byType = <QuestionType, int>{};
    for (final i in _quiz.items) {
      byType[i.type] = (byType[i.type] ?? 0) + 1;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MacroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _title,
            onChanged: (_) => _dirty = true,
            style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800),
            decoration: InputDecoration(labelText: 'av.titulo'.tr, hintText: 'quizEditor.ejViolacionesSanciones'.tr, border: OutlineInputBorder()),
          ),
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: _description,
            onChanged: (_) => _dirty = true,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
                labelText: 'quizEditor.instruccionesParaAtletaOpcional'.tr, border: OutlineInputBorder()),
          ),
          const SizedBox(height: AppSpace.s12),
          Row(children: [
            Icon(Symbols.emoji_events_rounded, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s6),
            Text('quizEditor.apruebaCon'.trParams({'a': '${_quiz.passPercent}'}), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          Slider(
            value: _quiz.passPercent.toDouble(),
            min: 0,
            max: 100,
            divisions: 20,
            label: '${_quiz.passPercent} %',
            onChanged: (v) => _touch(() => _quiz.passPercent = v.round()),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _quiz.shuffleQuestions,
            onChanged: (v) => _touch(() => _quiz.shuffleQuestions = v),
            title: Text('quizEditor.preguntasOrdenAleatorio'.tr),
            subtitle: Text('quizEditor.cadaAtletaVeOrden'.tr),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _quiz.shuffleOptions,
            onChanged: (v) => _touch(() => _quiz.shuffleOptions = v),
            title: Text('quizEditor.opcionesOrdenAleatorio'.tr),
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.s16),
      Row(children: [
        Expanded(
          child: MacroSectionTitle(
            title: 'quizEditor.preguntas'.trParams({'a': '${_quiz.items.length}'}),
            icon: Symbols.help_rounded,
          ),
        ),
        Text('quizEditor.pts'.trParams({'a': '${formatPoints(_quiz.maxScore)}'}),
            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
      ]),
      if (byType.isNotEmpty) ...[
        const SizedBox(height: AppSpace.s6),
        Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
          for (final e in byType.entries)
            MacroTag(label: '${e.value} · ${e.key.label}', color: questionTypeColor(e.key), icon: questionTypeIcon(e.key)),
        ]),
      ],
      const SizedBox(height: AppSpace.s8),
      if (_quiz.items.isEmpty)
        Container(
          padding: const EdgeInsets.all(AppSpace.s24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(children: [
            Icon(Symbols.playlist_add_rounded, size: 40, color: AppColors.iconMuted),
            SizedBox(height: AppSpace.s8),
            Text('quizEditor.agregaPreguntasBancoReglamento'.tr,
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
    ]);
  }

  Widget _footer() => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s8),
        child: Row(children: [
          Expanded(
            child: AppButton.secondary(onPressed: _addFromBank, icon: const Icon(Symbols.menu_book_rounded), child: Text('quizEditor.banco'.tr)),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: AppButton.primary(onPressed: () => _editItem(), icon: const Icon(Symbols.add_rounded), child: Text('quizEditor.nuevaPregunta'.tr)),
          ),
        ]),
      );

  Widget _itemCard(int index, QuizItem it, {required Key key}) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () => _editItem(index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s6, AppSpace.s8, AppSpace.s8, AppSpace.s8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s4, AppSpace.s6, AppSpace.s4),
                child: Icon(Symbols.drag_indicator_rounded, color: AppColors.iconMuted),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${index + 1}.', style: const TextStyle(fontWeight: FontWeight.w900)),
                  QuestionTypeTag(it.type),
                  RuleRefTag(it.ruleRef),
                  if (!it.official)
                    MacroTag(label: 'quizEditor.propia'.tr, color: AppColors.chart4, icon: Symbols.person_outline_rounded),
                ]),
                const SizedBox(height: AppSpace.s6),
                Text(it.text, style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w600, height: 1.3)),
                if (it.type != QuestionType.open && it.options.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s6),
                  for (final o in it.options)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s2),
                      child: Row(children: [
                        Icon(o.correct ? Symbols.check_circle_rounded : Symbols.circle_rounded,
                            size: 14, color: o.correct ? AppColors.success : AppColors.iconMuted),
                        const SizedBox(width: AppSpace.s6),
                        Expanded(
                          child: Text(o.text,
                              style: TextStyle(
                                fontSize: AppType.label,
                                color: o.correct ? AppColors.success : AppColors.textSecondary,
                                fontWeight: o.correct ? FontWeight.w700 : FontWeight.w400,
                              )),
                        ),
                      ]),
                    ),
                ],
              ]),
            ),
            const SizedBox(width: AppSpace.s6),
            Column(children: [
              _pointsStepper(it),
              IconButton(
                tooltip: 'eq.quitar'.tr,
                visualDensity: VisualDensity.compact,
                icon: Icon(Symbols.delete_outline_rounded, color: AppColors.error, size: 20),
                onPressed: () => _touch(() => _quiz.items.removeAt(index)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _pointsStepper(QuizItem it) => Container(
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(children: [
          InkWell(
            onTap: it.points >= 10 ? null : () => _touch(() => it.points += 0.5),
            child: Padding(padding: EdgeInsets.all(AppSpace.s2), child: Icon(Symbols.keyboard_arrow_up_rounded, size: 18, color: AppColors.primary, semanticLabel: 'quizEditor.sumarMedioPunto'.tr)),
          ),
          Text('quizEditor.pt'.trParams({'a': '${formatPoints(it.points)}'}), style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primary)),
          InkWell(
            onTap: it.points <= 0.5 ? null : () => _touch(() => it.points -= 0.5),
            child: Padding(padding: EdgeInsets.all(AppSpace.s2), child: Icon(Symbols.keyboard_arrow_down_rounded, size: 18, color: AppColors.primary, semanticLabel: 'quizEditor.restarMedioPunto'.tr)),
          ),
        ]),
      );
}

// ════════════════════════════════════════════════════════════════════
// BANCO DE PREGUNTAS
// ════════════════════════════════════════════════════════════════════

/// Banco del reglamento + preguntas propias, con filtros y selección múltiple.
class QuestionBankScreen extends StatefulWidget {
  /// Ids de preguntas que ya están en el cuestionario.
  final Set<String> alreadyAdded;
  const QuestionBankScreen({super.key, this.alreadyAdded = const {}});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  final _search = TextEditingController();
  QuestionBank _bank = const QuestionBank();
  bool _loading = true;
  String? _error;
  String? _topic;
  QuestionType? _type;
  String _source = 'all';
  final Map<String, BankQuestion> _picked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await TheoryService.instance.bank(source: 'all');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _bank = r.data!;
        _error = null;
      } else {
        _error = r.error;
      }
    });
  }

  List<BankQuestion> get _visible {
    final s = _fold(_search.text);
    return _bank.questions.where((q) {
      if (_topic != null && q.topic != _topic) return false;
      if (_type != null && q.type != _type) return false;
      if (_source == 'official' && !q.official) return false;
      if (_source == 'mine' && q.official) return false;
      if (s.isNotEmpty &&
          !_fold(q.text).contains(s) &&
          !_fold(q.ruleRef ?? '').contains(s) &&
          !q.options.any((o) => _fold(o.text).contains(s))) {
        return false;
      }
      return true;
    }).toList();
  }

  static String _fold(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u');

  Future<void> _newOwn() async {
    final item = await Navigator.of(context).push<QuizItem>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const QuestionEditorScreen(saveToBankDefault: true, bankOnly: true),
    ));
    if (item != null) _load();
  }

  Future<void> _deleteOwn(BankQuestion q) async {
    final r = await TheoryService.instance.deleteQuestion(q.id);
    if (!mounted) return;
    showMacroSnack(context, r.ok ? 'quizEditor.preguntaEliminadaTuBanco'.tr : r.error!, error: !r.ok, success: r.ok);
    if (r.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('quizEditor.bancoPreguntas'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          IconButton(
            tooltip: 'quizEditor.nuevaPreguntaPropia'.tr,
            icon: Icon(Symbols.add_circle_rounded, color: AppColors.primary),
            onPressed: _newOwn,
          ),
        ],
      ),
      bottomNavigationBar: _picked.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
                child: SizedBox(
                  height: 50,
                  child: AppButton.primary(onPressed: () => Navigator.of(context).pop(_picked.values.toList()), icon: const Icon(Symbols.playlist_add_check_rounded), child: Text((_picked.length == 1 ? 'qe.agregar1' : 'qe.agregarN').trParams({'a': '${_picked.length}'}),
                        style: const TextStyle(fontWeight: FontWeight.w800))),
                ),
              ),
            ),
      body: ResponsiveUtils.constrainedContainer(
        maxWidth: 900,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'quizEditor.buscarPorTextoNumero'.tr,
                prefixIcon: const Icon(Symbols.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(tooltip: 'comun.cerrar'.tr, icon: const Icon(Symbols.close_rounded), onPressed: () => setState(_search.clear)),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s6),
            child: Row(children: [
              for (final s in [('all', 'ae.todas'.tr), ('official', 'qe.reglamento'.tr), ('mine', 'quizEditor.mias'.tr)])
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.s6),
                  child: ChoiceChip(
                    label: Text(s.$2),
                    selected: _source == s.$1,
                    onSelected: (_) => setState(() => _source = s.$1),
                  ),
                ),
              const SizedBox(width: AppSpace.s6),
              for (final t in QuestionType.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.s6),
                  child: FilterChip(
                    avatar: Icon(questionTypeIcon(t), size: 15, color: questionTypeColor(t)),
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (v) => setState(() => _type = v ? t : null),
                  ),
                ),
            ]),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.s6),
                  child: ChoiceChip(label: Text('quizEditor.todosTemas'.tr), selected: _topic == null, onSelected: (_) => setState(() => _topic = null)),
                ),
                for (final t in _bank.topics)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.s6),
                    child: ChoiceChip(label: Text(t), selected: _topic == t, onSelected: (v) => setState(() => _topic = v ? t : null)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s2, AppSpace.s16, AppSpace.s4),
            child: Row(children: [
              Text('quizEditor.preguntas2'.trParams({'a': '${list.length}'}), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const Spacer(),
              if (list.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() {
                    for (final q in list) {
                      if (!widget.alreadyAdded.contains(q.id)) _picked[q.id] = q;
                    }
                  }),
                  child: Text('quizEditor.seleccionarTodas'.tr),
                ),
            ]),
          ),
          Expanded(child: _list(list)),
        ]),
      ),
    );
  }

  Widget _list(List<BankQuestion> list) {
    if (_loading) return Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_error != null) return Center(child: Text(_error!, textAlign: TextAlign.center));
    if (list.isEmpty) {
      return Center(child: Text('quizEditor.noHayPreguntasCon'.tr, style: TextStyle(color: AppColors.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s4, AppSpace.s16, AppSpace.s24),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final q = list[i];
        final added = widget.alreadyAdded.contains(q.id);
        final picked = _picked.containsKey(q.id);
        return Container(
          margin: const EdgeInsets.only(bottom: AppSpace.s8),
          decoration: BoxDecoration(
            color: picked ? AppColors.primary10 : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: picked ? AppColors.primary : AppColors.border),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s2, AppSpace.s12, AppSpace.s2),
              childrenPadding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s12),
              leading: Checkbox(
                value: added || picked,
                onChanged: added
                    ? null
                    : (v) => setState(() => v == true ? _picked[q.id] = q : _picked.remove(q.id)),
              ),
              title: Text(q.text, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, height: 1.3)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: AppSpace.s6),
                child: Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
                  QuestionTypeTag(q.type),
                  RuleRefTag(q.ruleRef),
                  Text(q.topic, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  if (added) MacroTag(label: 'quizEditor.yaAgregada'.tr, color: AppColors.success),
                  if (!q.official) MacroTag(label: 'quizEditor.propia'.tr, color: AppColors.chart4),
                ]),
              ),
              children: [
                for (final o in q.options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s2),
                    child: Row(children: [
                      Icon(o.correct ? Symbols.check_circle_rounded : Symbols.circle_rounded,
                          size: 15, color: o.correct ? AppColors.success : AppColors.iconMuted),
                      const SizedBox(width: AppSpace.s6),
                      Expanded(child: Text(o.text, style: const TextStyle(fontSize: AppType.label))),
                    ]),
                  ),
                if ((q.explanation ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.s6),
                    child: Text(q.explanation!,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
                  ),
                if (!q.official)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _deleteOwn(q),
                      style: TextButton.styleFrom(foregroundColor: AppColors.error),
                      icon: const Icon(Symbols.delete_outline_rounded, size: 18),
                      label: Text('quizEditor.eliminarMiBanco'.tr),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// EDITOR DE PREGUNTA
// ════════════════════════════════════════════════════════════════════

/// Crea o edita una pregunta: tipo, enunciado, opciones (marcando las
/// correctas), explicación, regla y puntos. Puede guardarla en "mi banco".
class QuestionEditorScreen extends StatefulWidget {
  final QuizItem? item;
  final bool saveToBankDefault;

  /// Solo para el banco (sin puntos).
  final bool bankOnly;
  const QuestionEditorScreen({super.key, this.item, this.saveToBankDefault = false, this.bankOnly = false});

  @override
  State<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends State<QuestionEditorScreen> {
  late QuestionType _type;
  final _text = TextEditingController();
  final _explanation = TextEditingController();
  final _rule = TextEditingController();
  final _topic = TextEditingController();
  late List<TextEditingController> _options;
  late List<bool> _correct;
  bool _isTrue = true;
  double _points = 1;
  late bool _saveToBank;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _type = it?.type ?? QuestionType.single;
    _text.text = it?.text ?? '';
    _explanation.text = it?.explanation ?? '';
    _rule.text = it?.ruleRef ?? '';
    _topic.text = it?.topic ?? '';
    _points = it?.points ?? 1;
    _saveToBank = widget.saveToBankDefault;
    final opts = (it != null && it.type != QuestionType.trueFalse) ? it.options : <QuestionOption>[];
    _options = opts.isEmpty
        ? List.generate(4, (_) => TextEditingController())
        : opts.map((o) => TextEditingController(text: o.text)).toList();
    _correct = opts.isEmpty ? List.filled(4, false, growable: true) : opts.map((o) => o.correct).toList();
    if (it?.type == QuestionType.trueFalse) {
      _isTrue = it!.options.any((o) => o.id == 'v' && o.correct);
    }
  }

  @override
  void dispose() {
    for (final c in [_text, _explanation, _rule, _topic, ..._options]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    if (_text.text.trim().length < 5) return 'quizEditor.escribeEnunciadoPregunta'.tr;
    if (_type == QuestionType.single || _type == QuestionType.multiple) {
      final filled = [for (var i = 0; i < _options.length; i++) if (_options[i].text.trim().isNotEmpty) i];
      if (filled.length < 2) return 'quizEditor.escribeMenos2Opciones'.tr;
      final correct = filled.where((i) => _correct[i]).length;
      if (correct == 0) return 'quizEditor.marcaOpcionCorrecta'.tr;
      if (_type == QuestionType.single && correct > 1) return 'quizEditor.opcionUnicaSoloHay'.tr;
    }
    return null;
  }

  QuizItem _build() {
    final letters = ['a', 'b', 'c', 'd', 'e', 'f'];
    final options = switch (_type) {
      QuestionType.trueFalse => QuestionOption.trueFalse(_isTrue),
      QuestionType.open => <QuestionOption>[],
      _ => [
          for (var i = 0, n = 0; i < _options.length; i++)
            if (_options[i].text.trim().isNotEmpty)
              QuestionOption(id: letters[n++], text: _options[i].text.trim(), correct: _correct[i]),
        ],
    };
    return QuizItem(
      itemId: widget.item?.itemId,
      sourceId: widget.item?.sourceId,
      type: _type,
      topic: _topic.text.trim().isEmpty ? null : _topic.text.trim(),
      ruleRef: _rule.text.trim().isEmpty ? null : _rule.text.trim(),
      text: _text.text.trim(),
      options: options,
      explanation: _explanation.text.trim().isEmpty ? null : _explanation.text.trim(),
      points: _points,
    );
  }

  Future<void> _done() async {
    final error = _validate();
    if (error != null) {
      showMacroSnack(context, error, error: true);
      return;
    }
    var item = _build();
    if (_saveToBank) {
      setState(() => _saving = true);
      final r = await TheoryService.instance.saveQuestion(item);
      if (!mounted) return;
      setState(() => _saving = false);
      if (!r.ok) {
        showMacroSnack(context, r.error!, error: true);
        return;
      }
      item = item..sourceId = r.data!.id;
    }
    if (mounted) Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final choice = _type == QuestionType.single || _type == QuestionType.multiple;
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(widget.item == null ? 'quizEditor.nuevaPregunta'.tr : 'quizEditor.editarPregunta'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
            child: AppButton.primary(onPressed: _saving ? null : _done, child: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text('athleteAddDialogs.listo'.tr)),
          ),
        ],
      ),
      body: ResponsiveUtils.constrainedContainer(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s40),
          children: [
            Text('quizEditor.tipoPregunta'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.s8),
            Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
              for (final t in QuestionType.values)
                ChoiceChip(
                  avatar: Icon(questionTypeIcon(t), size: 16, color: _type == t ? AppColors.white : questionTypeColor(t)),
                  label: Text(t.label),
                  selected: _type == t,
                  selectedColor: questionTypeColor(t),
                  labelStyle: TextStyle(color: _type == t ? AppColors.white : AppColors.textPrimary, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() {
                    _type = t;
                    // En opción única solo puede quedar una marcada.
                    if (t == QuestionType.single && _correct.where((c) => c).length > 1) {
                      final first = _correct.indexOf(true);
                      _correct = List.generate(_correct.length, (i) => i == first, growable: true);
                    }
                  }),
                ),
            ]),
            const SizedBox(height: AppSpace.s16),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: _type == QuestionType.trueFalse ? 'quizEditor.afirmacion'.tr : 'quizEditor.pregunta'.tr,
                hintText: _type == QuestionType.trueFalse
                    ? 'quizEditor.ejOperadorRampaPuede'.tr
                    : 'quizEditor.ejCuantoTiempoTiene'.tr,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpace.s16),
            if (_type == QuestionType.trueFalse) ...[
              Text('quizEditor.respuestaCorrecta'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpace.s8),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, icon: Icon(Symbols.check_rounded), label: Text('quizEditor.verdadero'.tr)),
                  ButtonSegment(value: false, icon: Icon(Symbols.close_rounded), label: Text('quizEditor.falso'.tr)),
                ],
                selected: {_isTrue},
                onSelectionChanged: (v) => setState(() => _isTrue = v.first),
              ),
            ],
            if (choice) ...[
              Row(children: [
                Text(_type == QuestionType.single ? 'quizEditor.opcionesMarcaCorrecta'.tr : 'quizEditor.opcionesMarcaTodasCorrectas'.tr,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                if (_options.length < 6)
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _options.add(TextEditingController());
                      _correct.add(false);
                    }),
                    icon: const Icon(Symbols.add_rounded, size: 18),
                    label: Text('quizEditor.opcion'.tr),
                  ),
              ]),
              for (var i = 0; i < _options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s8),
                  child: Row(children: [
                    if (_type == QuestionType.single)
                      Radio<int>(
                        value: i,
                        groupValue: _correct.indexOf(true),
                        onChanged: (_) => setState(() => _correct = List.generate(_options.length, (k) => k == i, growable: true)),
                      )
                    else
                      Checkbox(value: _correct[i], onChanged: (v) => setState(() => _correct[i] = v == true)),
                    Expanded(
                      child: TextField(
                        controller: _options[i],
                        decoration: InputDecoration(
                          hintText: 'quizEditor.opcion2'.trParams({'a': '${String.fromCharCode(65 + i)}'}),
                          isDense: true,
                          fillColor: _correct[i] ? AppColors.successBg : null,
                        ),
                      ),
                    ),
                    if (_options.length > 2)
                      IconButton(tooltip: 'teamTrainingSettings.restar'.tr,
                        icon: Icon(Symbols.remove_circle_rounded, color: AppColors.iconMuted),
                        onPressed: () => setState(() {
                          _options.removeAt(i).dispose();
                          _correct.removeAt(i);
                        }),
                      ),
                  ]),
                ),
            ],
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _explanation,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: _type == QuestionType.open ? 'quizEditor.respuestaEsperadaGuiaPara'.tr : 'quizEditor.explicacionVeAtletaTerminar'.tr,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpace.s12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _rule,
                  decoration: InputDecoration(labelText: 'quizEditor.regla'.tr, hintText: 'quizEditor.ej1016'.tr, border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _topic,
                  decoration: InputDecoration(labelText: 'quizEditor.tema'.tr, hintText: 'quizEditor.ejViolaciones'.tr, border: OutlineInputBorder()),
                ),
              ),
            ]),
            if (!widget.bankOnly) ...[
              const SizedBox(height: AppSpace.s16),
              Row(children: [
                Icon(Symbols.star_rounded, color: AppColors.primary),
                const SizedBox(width: AppSpace.s6),
                Text((_points == 1 ? 'qe.vale1' : 'qe.valeN').trParams({'a': formatPoints(_points)}),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              Slider(
                value: _points,
                min: 0.5,
                max: 10,
                divisions: 19,
                label: formatPoints(_points),
                onChanged: (v) => setState(() => _points = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _saveToBank,
                onChanged: (v) => setState(() => _saveToBank = v),
                title: Text('quizEditor.guardarTambienMiBanco'.tr),
                subtitle: Text('quizEditor.paraReutilizarlaOtrosCuestionari'.tr),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
