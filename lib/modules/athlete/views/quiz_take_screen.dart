import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/theory_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/theory.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../coach/widgets/theory_widgets.dart';
import '../../../core/theme/app_dimens.dart';

/// El atleta responde el cuestionario del bloque teórico: una pregunta por
/// pantalla y, al enviar, ve su nota, las correctas y la explicación con la
/// regla del reglamento. Devuelve true si envió sus respuestas.
class QuizTakeScreen extends StatefulWidget {
  final String partId;
  const QuizTakeScreen({super.key, required this.partId});

  @override
  State<QuizTakeScreen> createState() => _QuizTakeScreenState();
}

class _QuizTakeScreenState extends State<QuizTakeScreen> {
  final _pages = PageController();
  TakeQuiz? _quiz;
  QuizAttempt? _result;
  String? _error;
  bool _sending = false;
  bool _started = false;
  int _index = 0;
  final Map<String, Set<String>> _selected = {};
  final Map<String, TextEditingController> _texts = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final r = await TheoryService.instance.take(widget.partId);
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _quiz = r.data;
        _result = r.data!.attempt;
        for (final i in r.data!.items) {
          if (i.type == QuestionType.open) _texts[i.itemId!] = TextEditingController();
        }
      } else {
        _error = r.error;
      }
    });
  }

  bool _answered(QuizItem i) => i.type == QuestionType.open
      ? (_texts[i.itemId]?.text.trim().isNotEmpty ?? false)
      : (_selected[i.itemId]?.isNotEmpty ?? false);

  void _toggle(QuizItem i, String optionId) {
    HapticFeedback.selectionClick();
    setState(() {
      final set = _selected.putIfAbsent(i.itemId!, () => <String>{});
      if (i.type == QuestionType.multiple) {
        set.contains(optionId) ? set.remove(optionId) : set.add(optionId);
      } else {
        set
          ..clear()
          ..add(optionId);
      }
    });
  }

  void _go(int i) {
    _pages.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  Future<void> _submit() async {
    final q = _quiz!;
    final missing = q.items.where((i) => !_answered(i)).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar respuestas'),
        content: Text(missing == 0
            ? 'Respondiste todas las preguntas. Después de enviar no podrás cambiarlas.'
            : 'Te faltan $missing ${missing == 1 ? 'pregunta' : 'preguntas'} sin responder; contarán como incorrectas. ¿Enviar de todas formas?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Revisar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enviar')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _sending = true);
    final r = await TheoryService.instance.submit(widget.partId, {
      for (final i in q.items)
        i.itemId!: (selected: (_selected[i.itemId] ?? const <String>{}).toList(), text: _texts[i.itemId]?.text.trim()),
    });
    if (!mounted) return;
    setState(() => _sending = false);
    if (!r.ok) {
      AppNotice.error(context, r.error!);
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() => _result = r.data);
  }

  @override
  Widget build(BuildContext context) {
    final q = _quiz;
    return PopScope(
      canPop: _result != null || !_started,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('¿Salir del cuestionario?'),
            content: const Text('Tus respuestas no se guardarán hasta que lo envíes.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salir')),
            ],
          ),
        );
        if (leave == true && context.mounted) Navigator.of(context).pop(false);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _error != null
                  ? _errorView()
                  : q == null
                      ? Center(child: CircularProgressIndicator(color: AppColors.primary))
                      : _result != null
                          ? _resultView(q, _result!)
                          : !_started
                              ? _intro(q)
                              : _questions(q),
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorView() => Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.primary),
          const SizedBox(height: AppSpace.s8),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s12),
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Volver')),
        ]),
      );

  // ── Antes de empezar ─────────────────────────────────────────────

  Widget _intro(TakeQuiz q) => Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).pop(false)),
          ),
          const Spacer(),
          Container(
            width: 110,
            height: 110,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom]),
            ),
            child: const Icon(Icons.menu_book_rounded, size: 54, color: AppColors.white),
          ),
          const SizedBox(height: AppSpace.s20),
          Text(q.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900)),
          const SizedBox(height: AppSpace.s6),
          Text('Reglamento World Boccia', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          if ((q.description ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            Text(q.description!, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.body, height: 1.4)),
          ],
          const SizedBox(height: AppSpace.s20),
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
            _pill(Icons.help_outline_rounded, '${q.items.length} preguntas'),
            _pill(Icons.star_outline_rounded, '${formatPoints(q.maxScore)} puntos'),
            _pill(Icons.emoji_events_outlined, 'Apruebas con ${q.passPercent} %'),
          ]),
          const Spacer(),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: () => setState(() => _started = true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryFill,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w900),
              ),
              child: const Text('EMPEZAR'),
            ),
          ),
        ]),
      );

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
        decoration: BoxDecoration(
            color: AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );

  // ── Preguntas ────────────────────────────────────────────────────

  Widget _questions(TakeQuiz q) {
    final total = q.items.length;
    final answered = q.items.where(_answered).length;
    final last = _index == total - 1;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s8, AppSpace.s16, 0),
        child: Row(children: [
          IconButton(tooltip: 'Cerrar', icon: Icon(Icons.close_rounded, color: AppColors.iconMuted), onPressed: () => Navigator.maybePop(context)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : answered / total,
                minHeight: 10,
                backgroundColor: AppColors.surfaceVariant,
                valueColor: AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Text('$answered/$total', style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      ),
      // Navegación rápida por número de pregunta.
      SizedBox(
        height: 46,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s6),
          itemCount: total,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpace.s6),
          itemBuilder: (_, i) {
            final current = i == _index;
            final done = _answered(q.items[i]);
            return InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: () => _go(i),
              child: Container(
                width: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: current ? AppColors.primaryFill : (done ? AppColors.primary10 : AppColors.surface),
                  border: Border.all(color: current || done ? AppColors.primary : AppColors.border),
                ),
                child: Text('${i + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: AppType.label,
                      color: current ? AppColors.white : AppColors.textPrimary,
                    )),
              ),
            );
          },
        ),
      ),
      Expanded(
        child: PageView.builder(
          controller: _pages,
          itemCount: total,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => _questionPage(q.items[i], i + 1, total),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s6, AppSpace.s16, AppSpace.s16),
        child: Row(children: [
          if (_index > 0)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _go(_index - 1),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Anterior'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
              ),
            ),
          if (_index > 0) const SizedBox(width: AppSpace.s8),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: _sending ? null : (last ? _submit : () => _go(_index + 1)),
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(last ? Icons.send_rounded : Icons.arrow_forward_rounded),
              label: Text(last ? 'Enviar respuestas' : 'Siguiente', style: const TextStyle(fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                backgroundColor: AppColors.primaryFill,
              ),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _questionPage(QuizItem item, int n, int total) {
    final selected = _selected[item.itemId] ?? const <String>{};
    final color = questionTypeColor(item.type);
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s12),
      children: [
        Row(children: [
          Text('Pregunta $n de $total',
              style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
          const Spacer(),
          Text('${formatPoints(item.points)} ${item.points == 1 ? 'punto' : 'puntos'}',
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: color)),
        ]),
        const SizedBox(height: AppSpace.s8),
        Text(item.text, style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: AppSpace.s6),
        Text(
          switch (item.type) {
            QuestionType.single => 'Elige una respuesta',
            QuestionType.trueFalse => '¿Verdadero o falso?',
            QuestionType.multiple => 'Elige todas las respuestas correctas',
            QuestionType.open => 'Escribe tu respuesta',
          },
          style: TextStyle(fontSize: AppType.bodySm, color: color, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpace.s16),
        if (item.type == QuestionType.open)
          TextField(
            controller: _texts[item.itemId],
            minLines: 5,
            maxLines: 12,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Responde con tus palabras…',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          )
        else if (item.type == QuestionType.trueFalse)
          Row(children: [
            for (final o in item.options) ...[
              Expanded(child: _tfButton(item, o, selected.contains(o.id))),
              if (o != item.options.last) const SizedBox(width: AppSpace.s12),
            ],
          ])
        else
          for (var i = 0; i < item.options.length; i++)
            _optionTile(item, item.options[i], i, selected.contains(item.options[i].id)),
      ],
    );
  }

  Widget _tfButton(QuizItem item, QuestionOption o, bool selected) {
    final isTrue = o.id == 'v';
    final c = AppColors.primaryFill;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _toggle(item, o.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 120,
        decoration: BoxDecoration(
          color: selected ? c : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? c : AppColors.border, width: 2),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(isTrue ? Icons.check_rounded : Icons.close_rounded, size: 40, color: selected ? AppColors.white : AppColors.primary),
          const SizedBox(height: AppSpace.s6),
          Text(o.text,
              style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w900, color: selected ? AppColors.white : AppColors.textPrimary)),
        ]),
      ),
    );
  }

  Widget _optionTile(QuizItem item, QuestionOption o, int i, bool selected) {
    final multi = item.type == QuestionType.multiple;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _toggle(item, o.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary10 : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 2 : 1),
          ),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryFill : AppColors.background,
                shape: multi ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: multi ? BorderRadius.circular(8) : null,
              ),
              child: selected
                  ? const Icon(Icons.check_rounded, size: 18, color: AppColors.white)
                  : Text(String.fromCharCode(65 + i),
                      style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Text(o.text,
                  style: TextStyle(fontSize: AppType.body, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, height: 1.3)),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Resultado ────────────────────────────────────────────────────

  Widget _resultView(TakeQuiz q, QuizAttempt r) {
    final pending = r.pendingReview;
    final title = pending
        ? '¡Respuestas enviadas!'
        : r.passed
            ? '¡Aprobaste!'
            : 'Sigue practicando';
    final correct = r.answers.where((a) => a.correct == true).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).pop(true)),
        ),
        Center(child: PercentRing(percent: r.percent, passed: pending ? null : r.passed, size: 150, caption: 'tu nota')),
        const SizedBox(height: AppSpace.s12),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.w900)),
        const SizedBox(height: AppSpace.s6),
        Text(
          pending
              ? 'Tu entrenador calificará las preguntas abiertas; te llegará una notificación con tu nota final.'
              : '$correct de ${r.answers.length} correctas · ${formatPoints(r.score)} de ${formatPoints(r.maxScore)} puntos · '
                  'se aprueba con ${r.passPercent} %',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: AppSpace.s16),
        Row(children: [
          Icon(Icons.fact_check_outlined, color: AppColors.primary, size: 20),
          SizedBox(width: AppSpace.s8),
          Text('Revisa tus respuestas', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
        ]),
        const SizedBox(height: AppSpace.s8),
        for (final a in r.answers) AnswerReviewCard(answer: a),
        const SizedBox(height: AppSpace.s8),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodyLg)),
            child: const Text('CONTINUAR'),
          ),
        ),
      ],
    );
  }
}
