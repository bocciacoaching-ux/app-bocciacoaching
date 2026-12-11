import 'package:flutter/material.dart';

import '../../../core/services/theory_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/theory.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/theory_widgets.dart';
import 'quiz_editor_screen.dart';
import 'quiz_results_screen.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// Entrenamiento teórico del entrenador: cuestionarios sobre el reglamento
/// World Boccia. Se crean a mano, desde el banco de preguntas o generados al
/// azar, y se agregan como bloque teórico a las sesiones.
class QuizzesScreen extends StatefulWidget {
  /// Si se pasa, al tocar un cuestionario se devuelve (para elegir uno y
  /// agregarlo a una sesión) en lugar de abrir el editor.
  final bool pickMode;
  const QuizzesScreen({super.key, this.pickMode = false});

  @override
  State<QuizzesScreen> createState() => _QuizzesScreenState();
}

class _QuizzesScreenState extends State<QuizzesScreen> {
  final _service = TheoryService.instance;
  List<QuizSummary> _quizzes = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _quizzes.isEmpty;
      _error = null;
    });
    final r = await _service.quizzes();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _quizzes = r.data!;
      } else {
        _error = r.error;
      }
    });
  }

  /// Lista + detalle en pantallas grandes: editor y resultados a la derecha.
  final _md = MasterDetailController();

  @override
  void dispose() {
    _md.dispose();
    super.dispose();
  }

  Future<void> _openEditor({String? id, Quiz? draft}) async {
    final saved = await _md.open<bool>(
      context,
      (_) => QuizEditorScreen(quizId: id, draft: draft),
      key: id == null ? null : 'edit:$id',
    );
    if (saved == true) _load();
  }

  void _openResults(QuizSummary q) {
    _md
        .open(context, (_) => QuizResultsScreen(quizId: q.id, title: q.title), key: 'results:${q.id}')
        .then((_) => _load());
  }

  Future<void> _generate() async {
    final quiz = await showAppModal<Quiz>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _GenerateSheet(),
    );
    if (quiz == null || !mounted) return;
    showMacroSnack(context, 'Cuestionario generado con ${quiz.items.length} preguntas. Revísalo y ajústalo.', success: true);
    await _openEditor(id: quiz.id);
  }

  Future<void> _delete(QuizSummary q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar cuestionario'),
        content: Text(
            '¿Eliminar "${q.title}"? Las sesiones y los resultados que ya lo usan conservan sus datos.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await _service.deleteQuiz(q.id);
    if (!mounted) return;
    showMacroSnack(context, r.ok ? 'Cuestionario eliminado' : r.error!, error: !r.ok, success: r.ok);
    if (r.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(widget.pickMode ? 'Elige un cuestionario' : 'Entrenamiento teórico',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      floatingActionButton: ValueListenableBuilder<int>(
        valueListenable: MasterDetail.openDetails,
        builder: (_, open, __) => open > 0
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                onPressed: () => _openEditor(),
                backgroundColor: AppColors.primaryFill,
                foregroundColor: AppColors.white,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo cuestionario'),
              ),
      ),
      body: widget.pickMode
          ? ResponsiveUtils.constrainedContainer(
              maxWidth: 900,
              child: RefreshIndicator(onRefresh: _load, child: _body()),
            )
          : MasterDetailLayout(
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
    if (_error != null) {
      return ListView(children: [
        const SizedBox(height: 80),
        Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.primary),
        const SizedBox(height: AppSpace.s8),
        Text(_error!, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.s12),
        Center(child: FilledButton(onPressed: _load, child: const Text('Reintentar'))),
      ]);
    }
    final attempts = _quizzes.fold<int>(0, (a, q) => a + q.attempts);
    final pending = _quizzes.fold<int>(0, (a, q) => a + q.pendingReview);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 96),
      children: [
        MacroHeader(
          title: 'Reglamento World Boccia',
          subtitle: 'Cuestionarios para tus sesiones teóricas (reglamento 2025-2028)',
          icon: Icons.menu_book_rounded,
          chips: [
            MacroHeaderChip(icon: Icons.quiz_outlined, label: '${_quizzes.length} cuestionarios'),
            MacroHeaderChip(icon: Icons.how_to_reg_outlined, label: '$attempts respuestas'),
            if (pending > 0) MacroHeaderChip(icon: Icons.hourglass_top_rounded, label: '$pending por calificar'),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        MacroCard(
          accent: AppColors.chart4,
          onTap: _generate,
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppColors.chart4Fill, AppColors.chart3Fill]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: AppColors.white),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Generar desde el reglamento',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                SizedBox(height: AppSpace.s2),
                Text('Elige temas, tipos y número de preguntas; luego lo ajustas como quieras.',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
          ]),
        ),
        const SizedBox(height: AppSpace.s16),
        if (_quizzes.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.s40),
            child: Column(children: [
              Icon(Icons.quiz_outlined, size: 56, color: AppColors.iconMuted),
              SizedBox(height: AppSpace.s8),
              Text('Aún no tienes cuestionarios', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
              SizedBox(height: AppSpace.s4),
              Text('Genera uno desde el reglamento o créalo desde cero.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            ]),
          )
        else ...[
          const MacroSectionTitle(title: 'Mis cuestionarios', icon: Icons.folder_open_rounded),
          const SizedBox(height: AppSpace.s8),
          for (final q in _quizzes) _quizCard(q),
        ],
      ],
    );
  }

  Widget _quizCard(QuizSummary q) {
    final avg = q.averagePercent;
    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      accent: AppColors.primary,
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s4, AppSpace.s12),
      onTap: () => widget.pickMode ? Navigator.of(context).pop(q) : _openEditor(id: q.id),
      selected: _md.isSelected('edit:${q.id}') || _md.isSelected('results:${q.id}'),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(q.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
            if ((q.description ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.s2),
              Text(q.description!,
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: AppSpace.s8),
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
              MacroTag(label: '${q.questions} preguntas', color: AppColors.primary, icon: Icons.help_outline_rounded),
              MacroTag(label: '${formatPoints(q.maxScore)} pts · aprueba ${q.passPercent} %', color: AppColors.iconMuted),
              if (q.usedInSessions > 0)
                MacroTag(label: 'En ${q.usedInSessions} sesiones', color: AppColors.chart2, icon: Icons.event_note_rounded),
              if (q.attempts > 0)
                MacroTag(
                  label: '${q.attempts} respuestas${avg == null ? '' : ' · prom. ${avg.round()} %'}',
                  color: avg != null && avg >= q.passPercent ? AppColors.success : AppColors.warning,
                  icon: Icons.bar_chart_rounded,
                ),
              if (q.pendingReview > 0)
                MacroTag(label: '${q.pendingReview} por calificar', color: AppColors.chart4, icon: Icons.hourglass_top_rounded),
            ]),
          ]),
        ),
        if (!widget.pickMode)
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: AppColors.iconMuted),
            onSelected: (v) {
              switch (v) {
                case 'edit':
                  _openEditor(id: q.id);
                case 'results':
                  _openResults(q);
                case 'delete':
                  _delete(q);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: ListTile(dense: true, leading: Icon(Icons.edit_outlined), title: Text('Editar'))),
              PopupMenuItem(
                  value: 'results', child: ListTile(dense: true, leading: Icon(Icons.bar_chart_rounded), title: Text('Resultados'))),
              PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                      dense: true,
                      leading: Icon(Icons.delete_outline_rounded, color: AppColors.error),
                      title: Text('Eliminar', style: TextStyle(color: AppColors.error)))),
            ],
          )
        else
          Padding(
            padding: EdgeInsets.only(right: AppSpace.s8),
            child: Icon(Icons.add_circle_outline_rounded, color: AppColors.primary),
          ),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// GENERAR DESDE EL REGLAMENTO
// ════════════════════════════════════════════════════════════════════

class _GenerateSheet extends StatefulWidget {
  const _GenerateSheet();

  @override
  State<_GenerateSheet> createState() => _GenerateSheetState();
}

class _GenerateSheetState extends State<_GenerateSheet> {
  final _title = TextEditingController();
  List<String> _topics = [];
  final Set<String> _selectedTopics = {};
  final Set<QuestionType> _types = {QuestionType.single, QuestionType.trueFalse, QuestionType.multiple};
  int _count = 10;
  int? _difficulty;
  bool _includeMine = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    TheoryService.instance.bank(source: 'official').then((r) {
      if (mounted && r.ok) setState(() => _topics = r.data!.topics);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_types.isEmpty) {
      showMacroSnack(context, 'Elige al menos un tipo de pregunta.', error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await TheoryService.instance.generate(
      title: _title.text.trim().isEmpty ? null : _title.text.trim(),
      count: _count,
      topics: _selectedTopics.toList(),
      types: _types.map((t) => t.key).toList(),
      difficulty: _difficulty,
      includeMine: _includeMine,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    Navigator.of(context).pop(r.data);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20),
            children: [
              Row(children: [
                Icon(Icons.auto_awesome_rounded, color: AppColors.chart4),
                SizedBox(width: AppSpace.s8),
                Text('Generar cuestionario', style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: AppSpace.s4),
              Text('Se eligen preguntas al azar del banco del reglamento, repartidas entre los temas.',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s16),
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Título (opcional)',
                  hintText: 'Ej.: Repaso de violaciones',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Text('Número de preguntas: $_count', style: const TextStyle(fontWeight: FontWeight.w700)),
              Slider(
                value: _count.toDouble(),
                min: 5,
                max: 40,
                divisions: 35,
                label: '$_count',
                onChanged: (v) => setState(() => _count = v.round()),
              ),
              const SizedBox(height: AppSpace.s8),
              const Text('Tipos de pregunta', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpace.s8),
              Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                for (final t in QuestionType.values)
                  FilterChip(
                    avatar: Icon(questionTypeIcon(t), size: 16, color: questionTypeColor(t)),
                    label: Text(t.label),
                    selected: _types.contains(t),
                    onSelected: (v) => setState(() => v ? _types.add(t) : _types.remove(t)),
                  ),
              ]),
              const SizedBox(height: AppSpace.s16),
              const Text('Dificultad', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpace.s8),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Todas')),
                  ButtonSegment(value: 1, label: Text('Básica')),
                  ButtonSegment(value: 2, label: Text('Media')),
                  ButtonSegment(value: 3, label: Text('Avanzada')),
                ],
                selected: {_difficulty ?? 0},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _difficulty = v.first == 0 ? null : v.first),
              ),
              const SizedBox(height: AppSpace.s16),
              Row(children: [
                const Expanded(child: Text('Temas', style: TextStyle(fontWeight: FontWeight.w700))),
                Text(_selectedTopics.isEmpty ? 'Todos' : '${_selectedTopics.length} elegidos',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ]),
              const SizedBox(height: AppSpace.s8),
              if (_topics.isEmpty)
                const LinearProgressIndicator(minHeight: 2)
              else
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                  for (final t in _topics)
                    FilterChip(
                      label: Text(t, style: const TextStyle(fontSize: AppType.label)),
                      selected: _selectedTopics.contains(t),
                      onSelected: (v) => setState(() => v ? _selectedTopics.add(t) : _selectedTopics.remove(t)),
                    ),
                ]),
              const SizedBox(height: AppSpace.s8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _includeMine,
                onChanged: (v) => setState(() => _includeMine = v),
                title: const Text('Incluir mis preguntas'),
                subtitle: const Text('Además del banco oficial del reglamento'),
              ),
              const SizedBox(height: AppSpace.s12),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _go,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Generar', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
