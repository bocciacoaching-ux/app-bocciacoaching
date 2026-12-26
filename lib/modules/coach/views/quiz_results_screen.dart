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
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
        elevation: AppElevation.none,
        title: Text('quizEditor.resultados'.tr, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      body: ResponsiveUtils.constrainedContainer(
        maxWidth: 900,
        child: _loading
            ? Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _error != null
                ? Center(child: Text(_error!, textAlign: TextAlign.center))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
                      children: [
                        MacroHeader(
                          title: widget.title,
                          subtitle: 'quizResults.respuestasTusAtletas'.tr,
                          icon: Symbols.bar_chart_rounded,
                          chips: [
                            MacroHeaderChip(icon: Symbols.how_to_reg_rounded, label: 'quizzes.respuestas'.trParams({'a': '${_attempts.length}'})),
                            if (avg != null) MacroHeaderChip(icon: Symbols.percent_rounded, label: 'quizResults.promedio'.trParams({'a': '${avg.round()}'})),
                            if (done.isNotEmpty) MacroHeaderChip(icon: Symbols.emoji_events_rounded, label: 'quizResults.aprobaron'.trParams({'a': '$passed'})),
                            if (pending > 0) MacroHeaderChip(icon: Symbols.hourglass_top_rounded, label: 'quizzes.porCalificar'.trParams({'a': '$pending'})),
                          ],
                        ),
                        const SizedBox(height: AppSpace.s12),
                        if (_attempts.isEmpty)
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: AppSpace.s40),
                            child: Column(children: [
                              Icon(Symbols.inbox_rounded, size: 52, color: AppColors.iconMuted),
                              SizedBox(height: AppSpace.s8),
                              Text('quizResults.aunNadieHaRespondido'.tr,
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
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      accent: color,
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AttemptReviewScreen(attemptId: a.id)));
        _load();
      },
      child: Row(children: [
        PercentRing(percent: a.percent, passed: a.pendingReview ? null : a.passed, size: 54),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.athleteName ?? 'bc.atleta'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
            const SizedBox(height: AppSpace.s2),
            Text(
              'qr.puntos'.trParams({'a': formatPoints(a.score), 'b': formatPoints(a.maxScore)}) +
                  (d == null ? '' : ' · ${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        MacroTag(
          label: a.pendingReview ? 'quizResults.porCalificar'.tr : (a.passed ? 'quizResults.aprobo'.tr : 'quizResults.noAprobo'.tr),
          color: color,
          icon: a.pendingReview ? Symbols.edit_note_rounded : (a.passed ? Symbols.check_rounded : Symbols.close_rounded),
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
    showMacroSnack(context, 'quizResults.calificacionGuardadaAtletaRecibi'.tr, success: true);
  }

  @override
  Widget build(BuildContext context) {
    final a = _attempt;
    final hasOpen = a?.answers.any((x) => x.type == QuestionType.open) ?? false;
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(a?.athleteName ?? 'quizResults.respuestas'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      bottomNavigationBar: !hasOpen
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
                child: SizedBox(
                  height: 50,
                  child: AppButton.primary(onPressed: _saving ? null : _save, icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Symbols.save_rounded), child: Text('quizResults.guardarCalificacion'.tr, style: TextStyle(fontWeight: FontWeight.w800))),
                ),
              ),
            ),
      body: a == null
          ? Center(child: CircularProgressIndicator(color: AppColors.primary))
          : ResponsiveUtils.constrainedContainer(
              maxWidth: 860,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
                children: [
                  MacroCard(
                    child: Row(children: [
                      PercentRing(percent: a.percent, passed: a.pendingReview ? null : a.passed, size: 84),
                      const SizedBox(width: AppSpace.s16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.quizTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                          const SizedBox(height: AppSpace.s4),
                          Text('quizResults.puntosApruebaCon'.trParams({'a': '${formatPoints(a.score)}', 'b': '${formatPoints(a.maxScore)}', 'c': '${a.passPercent}'}),
                              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                          if (a.pendingReview)
                            Padding(
                              padding: EdgeInsets.only(top: AppSpace.s6),
                              child: Text('quizResults.calificaPreguntasAbiertasPara'.tr,
                                  style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w700)),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  for (final x in a.answers)
                    AnswerReviewCard(
                      answer: x,
                      selectedLabel: 'quizResults.respondio'.tr,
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
      padding: const EdgeInsets.all(AppSpace.s8),
      decoration: BoxDecoration(color: AppColors.chart4.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Symbols.grading_rounded, size: 18, color: AppColors.chart4),
          const SizedBox(width: AppSpace.s6),
          Text('quizResults.calificacion'.trParams({'a': '${formatPoints(value)}', 'b': '${formatPoints(x.maxPoints)}'}),
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.chart4Text)),
        ]),
        Slider(
          value: value.clamp(0, x.maxPoints).toDouble(),
          min: 0,
          max: x.maxPoints,
          divisions: (x.maxPoints * 2).round().clamp(1, 40),
          label: formatPoints(value),
          activeColor: AppColors.chart4,
          onChanged: (v) => setState(() => _points[x.itemId] = (v * 2).round() / 2),
        ),
        TextField(
          controller: _feedback[x.itemId],
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(hintText: 'quizResults.comentarioParaAtletaOpcional'.tr, isDense: true),
        ),
      ]),
    );
  }
}
