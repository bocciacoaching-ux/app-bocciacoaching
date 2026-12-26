import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/theory.dart';
import '../../../core/theme/app_dimens.dart';

/// Color e ícono de cada tipo de pregunta.
Color questionTypeColor(QuestionType t) => switch (t) {
      QuestionType.single => AppColors.primary,
      QuestionType.trueFalse => AppColors.chart2,
      QuestionType.multiple => AppColors.chart3,
      QuestionType.open => AppColors.chart4,
    };

IconData questionTypeIcon(QuestionType t) => switch (t) {
      QuestionType.single => Symbols.radio_button_checked_rounded,
      QuestionType.trueFalse => Symbols.rule_rounded,
      QuestionType.multiple => Symbols.checklist_rounded,
      QuestionType.open => Symbols.edit_note_rounded,
    };

/// Etiqueta pequeña con el tipo de pregunta.
class QuestionTypeTag extends StatelessWidget {
  final QuestionType type;
  const QuestionTypeTag(this.type, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = questionTypeColor(type);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(questionTypeIcon(type), size: 13, color: c),
        const SizedBox(width: AppSpace.s4),
        Text(type.label, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: c)),
      ]),
    );
  }
}

/// Referencia a la regla del reglamento ("Regla 10.16").
class RuleRefTag extends StatelessWidget {
  final String? ruleRef;
  const RuleRefTag(this.ruleRef, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = (ruleRef ?? '').trim();
    if (r.isEmpty) return const SizedBox.shrink();
    final isRule = RegExp(r'^\d').hasMatch(r);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Symbols.menu_book_rounded, size: 13, color: AppColors.iconMuted),
        const SizedBox(width: AppSpace.s4),
        Text(isRule ? 'theory.regla'.trParams({'a': '$r'}) : r,
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
      ]),
    );
  }
}

/// Anillo con el porcentaje obtenido.
class PercentRing extends StatelessWidget {
  final double percent;
  final bool? passed;
  final double size;
  final String? caption;
  const PercentRing({super.key, required this.percent, this.passed, this.size = 120, this.caption});

  @override
  Widget build(BuildContext context) {
    final color = passed == null
        ? AppColors.warning
        : passed!
            ? AppColors.success
            : AppColors.error;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (percent / 100).clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(
          painter: _RingPainter(v, color),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${(v * 100).round()} %',
                  style: TextStyle(fontSize: size * 0.22, fontWeight: FontWeight.w900, color: color)),
              if (caption != null)
                Text(caption!, style: TextStyle(fontSize: size * 0.1, color: AppColors.textSecondary)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  _RingPainter(this.value, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    canvas.drawArc(rect, 0, math.pi * 2, false,
        Paint()
          ..color = AppColors.surfaceVariant
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value || old.color != color;
}

/// Revisión de una respuesta: opciones marcadas, la correcta, puntos y explicación.
class AnswerReviewCard extends StatelessWidget {
  final AnswerResult answer;

  /// Calificación manual (entrenador): widget extra al final de la tarjeta.
  final Widget? footer;

  /// "Tu respuesta" (atleta) o "Respondió" (entrenador).
  final String? _selectedLabel;
  String get selectedLabel => _selectedLabel ?? 'tw.tuRespuesta'.tr;
  const AnswerReviewCard({super.key, required this.answer, this.footer, String? selectedLabel}) : _selectedLabel = selectedLabel;

  @override
  Widget build(BuildContext context) {
    final a = answer;
    final status = a.pending
        ? (AppColors.warning, Symbols.hourglass_top_rounded, 'theory.pendienteCalificar'.tr)
        : a.correct == true
            ? (AppColors.success, Symbols.check_circle_rounded, 'tw.correcta'.tr)
            : (a.points ?? 0) > 0
                ? (AppColors.warning, Symbols.adjust_rounded, 'tw.parcial'.tr)
                : (AppColors.error, Symbols.cancel_rounded, 'tw.incorrecta'.tr);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: status.$1.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 4, color: status.$1),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('theory.pregunta'.trParams({'a': '${a.order}'}),
                      style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                  const SizedBox(width: AppSpace.s8),
                  Icon(status.$2, size: 16, color: status.$1),
                  const SizedBox(width: AppSpace.s4),
                  Text(status.$3, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: status.$1)),
                  const Spacer(),
                  Text(
                    a.pending ? 'theory.pts'.trParams({'a': '${formatPoints(a.maxPoints)}'}) : 'theory.pts2'.trParams({'a': '${formatPoints(a.points ?? 0)}', 'b': '${formatPoints(a.maxPoints)}'}),
                    style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800),
                  ),
                ]),
                const SizedBox(height: AppSpace.s8),
                Text(a.text, style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, height: 1.3)),
                const SizedBox(height: AppSpace.s8),
                if (a.type == QuestionType.open) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpace.s8),
                    decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Text(
                      (a.textAnswer ?? '').isEmpty ? 'theory.sinRespuesta'.tr : a.textAnswer!,
                      style: TextStyle(
                        fontSize: AppType.bodySm,
                        fontStyle: (a.textAnswer ?? '').isEmpty ? FontStyle.italic : FontStyle.normal,
                      ),
                    ),
                  ),
                ] else
                  for (final o in a.options) _optionRow(o, a.selected.contains(o.id)),
                if ((a.explanation ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpace.s8),
                    decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(Symbols.lightbulb_outline_rounded, size: 16, color: AppColors.primary),
                        const SizedBox(width: AppSpace.s6),
                        Text(a.type == QuestionType.open ? 'theory.respuestaEsperada'.tr : 'theory.explicacion'.tr,
                            style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: AppColors.primary)),
                        const Spacer(),
                        RuleRefTag(a.ruleRef),
                      ]),
                      const SizedBox(height: AppSpace.s4),
                      Text(a.explanation!, style: const TextStyle(fontSize: AppType.bodySm, height: 1.35)),
                    ]),
                  ),
                ],
                if ((a.feedback ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Symbols.chat_bubble_outline_rounded, size: 15, color: AppColors.chart4),
                    const SizedBox(width: AppSpace.s6),
                    Expanded(
                      child: Text('theory.entrenador'.trParams({'a': '${a.feedback}'}),
                          style: TextStyle(fontSize: AppType.bodySm, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
                    ),
                  ]),
                ],
                if (footer != null) ...[const SizedBox(height: AppSpace.s8), footer!],
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _optionRow(QuestionOption o, bool selected) {
    final correct = o.correct;
    final color = correct
        ? AppColors.success
        : selected
            ? AppColors.error
            : AppColors.iconMuted;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Row(children: [
        Icon(
          correct
              ? Symbols.check_circle_rounded
              : selected
                  ? Symbols.cancel_rounded
                  : Symbols.radio_button_unchecked_rounded,
          size: 18,
          color: color,
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(o.text,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: correct || selected ? FontWeight.w700 : FontWeight.w400,
                color: correct ? AppColors.success : (selected ? AppColors.error : AppColors.textPrimary),
              )),
        ),
        if (selected)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Text(selectedLabel, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: color)),
          ),
      ]),
    );
  }
}
