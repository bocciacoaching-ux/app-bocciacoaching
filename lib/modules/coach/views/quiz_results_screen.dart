import 'package:flutter/material.dart';

import '../../../core/services/theory_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/theory.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/theory_widgets.dart';

/// Resultados de un cuestionario: quién lo respondió, su nota y si aprobó.
/// Desde aquí se califican las preguntas abiertas.
class QuizResultsScreen extends StatefulWidget {
  final String quizId;
  final String title;
  const QuizResultsScreen({super.key, required this.quizId, required this.title});

  @override
  State<QuizResultsScreen> createState() => _QuizResultsScreenState();
}

class _QuizResultsScreenState extends State<QuizResultsScreen> {
  List<QuizAttempt> _attempts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await TheoryService.instance.attempts(widget.quizId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _attempts = r.data!;
        _error = null;
      } else {
        _error = r.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _attempts.where((a) => !a.pendingReview).toList();
    final avg = done.isEmpty ? null : done.fold<double>(0, (s, a) => s + a.percent) / done.length;
    final passed = done.where((a) => a.passed).length;
    final pending = _attempts.length - done.length;

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text('Resultados', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: ResponsiveUtils.constrainedContainer(
        maxWidth: 900,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _error != null
                ? Center(child: Text(_error!, textAlign: TextAlign.center))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        MacroHeader(
                          title: widget.title,
                          subtitle: 'Respuestas de tus atletas',
                          icon: Icons.bar_chart_rounded,
                          chips: [
                            MacroHeaderChip(icon: Icons.how_to_reg_outlined, label: '${_attempts.length} respuestas'),
                            if (avg != null) MacroHeaderChip(icon: Icons.percent_rounded, label: 'Promedio ${avg.round()} %'),
                            if (done.isNotEmpty) MacroHeaderChip(icon: Icons.emoji_events_outlined, label: '$passed aprobaron'),
                            if (pending > 0) MacroHeaderChip(icon: Icons.hourglass_top_rounded, label: '$pending por calificar'),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (_attempts.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Column(children: [
                              Icon(Icons.inbox_outlined, size: 52, color: AppColors.neutral6),
                              SizedBox(height: 8),
                              Text('Aún nadie ha respondido este cuestionario.',
                                  style: TextStyle(color: AppColors.textSecondary)),
                            ]),
                          ),
                        for (final a in _attempts) _attemptTile(a),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _attemptTile(QuizAttempt a) {
    final color = a.pendingReview
        ? AppColors.warning
        : a.passed
            ? AppColors.success
            : AppColors.error;
    final d = a.submittedAt;
    return MacroCard(
      margin: const EdgeInsets.only(bottom: 10),
      accent: color,
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AttemptReviewScreen(attemptId: a.id)));
        _load();
      },
      child: Row(children: [
        PercentRing(percent: a.percent, passed: a.pendingReview ? null : a.passed, size: 54),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.athleteName ?? 'Atleta', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              '${formatPoints(a.score)} de ${formatPoints(a.maxScore)} pts'
              '${d == null ? '' : ' · ${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ]),
        ),
        MacroTag(
          label: a.pendingReview ? 'Por calificar' : (a.passed ? 'Aprobó' : 'No aprobó'),
          color: color,
          icon: a.pendingReview ? Icons.edit_note_rounded : (a.passed ? Icons.check_rounded : Icons.close_rounded),
        ),
      ]),
    );
  }
}

/// Detalle de un intento: respuestas corregidas y calificación de las abiertas.
class AttemptReviewScreen extends StatefulWidget {
  final String attemptId;
  const AttemptReviewScreen({super.key, required this.attemptId});

  @override
  State<AttemptReviewScreen> createState() => _AttemptReviewScreenState();
}

class _AttemptReviewScreenState extends State<AttemptReviewScreen> {
  QuizAttempt? _attempt;
  bool _saving = false;
  final Map<String, double> _points = {};
  final Map<String, TextEditingController> _feedback = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _feedback.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final r = await TheoryService.instance.attempt(widget.attemptId);
    if (!mounted) return;
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    setState(() {
      _attempt = r.data;
      for (final a in r.data!.answers.where((a) => a.type == QuestionType.open)) {
        _points[a.itemId] = a.points ?? 0;
        _feedback.putIfAbsent(a.itemId, () => TextEditingController(text: a.feedback ?? ''));
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final r = await TheoryService.instance.grade(widget.attemptId, [
      for (final e in _points.entries)
        (itemId: e.key, points: e.value, feedback: _feedback[e.key]?.text.trim().isEmpty == true ? null : _feedback[e.key]?.text.trim()),
    ]);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!r.ok) {
      showMacroSnack(context, r.error!, error: true);
      return;
    }
    setState(() => _attempt = r.data);
    showMacroSnack(context, 'Calificación guardada. El atleta recibió una notificación.', success: true);
  }

  @override
  Widget build(BuildContext context) {
    final a = _attempt;
    final hasOpen = a?.answers.any((x) => x.type == QuestionType.open) ?? false;
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(a?.athleteName ?? 'Respuestas',
            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      bottomNavigationBar: !hasOpen
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_outlined),
                    label: const Text('Guardar calificación', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ),
      body: a == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : ResponsiveUtils.constrainedContainer(
              maxWidth: 860,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  MacroCard(
                    child: Row(children: [
                      PercentRing(percent: a.percent, passed: a.pendingReview ? null : a.passed, size: 84),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.quizTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          const SizedBox(height: 4),
                          Text('${formatPoints(a.score)} de ${formatPoints(a.maxScore)} puntos · aprueba con ${a.passPercent} %',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                          if (a.pendingReview)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text('Califica las preguntas abiertas para cerrar la nota.',
                                  style: TextStyle(fontSize: 12.5, color: AppColors.warning, fontWeight: FontWeight.w700)),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  for (final x in a.answers)
                    AnswerReviewCard(
                      answer: x,
                      selectedLabel: 'Respondió',
                      footer: x.type == QuestionType.open ? _gradeBox(x) : null,
                    ),
                ],
              ),
            ),
    );
  }

  Widget _gradeBox(AnswerResult x) {
    final value = _points[x.itemId] ?? 0;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.accent4.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.grading_rounded, size: 18, color: AppColors.accent4),
          const SizedBox(width: 6),
          Text('Calificación: ${formatPoints(value)} de ${formatPoints(x.maxPoints)}',
              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent4)),
        ]),
        Slider(
          value: value.clamp(0, x.maxPoints).toDouble(),
          min: 0,
          max: x.maxPoints,
          divisions: (x.maxPoints * 2).round().clamp(1, 40),
          label: formatPoints(value),
          activeColor: AppColors.accent4,
          onChanged: (v) => setState(() => _points[x.itemId] = (v * 2).round() / 2),
        ),
        TextField(
          controller: _feedback[x.itemId],
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Comentario para el atleta (opcional)', isDense: true),
        ),
      ]),
    );
  }
}
