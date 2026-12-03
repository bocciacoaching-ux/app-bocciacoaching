import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../wellness_followup.dart';
import 'follow_up_widgets.dart';
import 'readiness_style.dart';

/// Resultado del cuestionario pensado para el propio atleta: visual y
/// breve, para leerlo sin recorrer la pantalla.
///
/// - Estado del día con un icono grande y una frase (sin puntaje: el
///   «12/25» es una métrica para el entrenador).
/// - Las 5 respuestas como caritas en una fila.
/// - «Hoy te recomendamos»: las 3 primeras acciones; el resto, plegado.
/// - Detalle del dolor y observaciones plegados en «Ver detalle».
class AthleteReadinessView extends StatelessWidget {
  final WellnessAssessment assessment;
  final WellnessQuestionnaire? questionnaire;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onPrimary;
  final String primaryLabel;
  final IconData primaryIcon;

  const AthleteReadinessView({
    super.key,
    required this.assessment,
    required this.questionnaire,
    required this.canEdit,
    required this.onEdit,
    required this.onPrimary,
    required this.primaryLabel,
    required this.primaryIcon,
  });

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final hasFollowUp = a.followUp != null;
    final hasNotes = (a.observations ?? '').trim().isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _Hero(assessment: a),
        const SizedBox(height: 12),
        _AnswersRow(assessment: a, questionnaire: questionnaire),
        const SizedBox(height: 12),
        _Recommendations(assessment: a, questionnaire: questionnaire),
        if (hasFollowUp || hasNotes) ...[
          const SizedBox(height: 12),
          _Details(assessment: a),
        ],
        const SizedBox(height: 20),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: onPrimary,
            icon: Icon(primaryIcon),
            label: Text(primaryLabel),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.headerGradientTop,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        if (canEdit) ...[
          const SizedBox(height: 4),
          SizedBox(
            height: 48,
            child: TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
              label: const Text('Corregir respuestas'),
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.headerGradientTop),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Estado del día ────────────────────────────────────────────────────────

class _Hero extends StatelessWidget {
  final WellnessAssessment assessment;
  const _Hero({required this.assessment});

  static (String, IconData) _headline(ReadinessLevel level) => switch (level) {
        ReadinessLevel.green => (
            'Listo para entrenar',
            Icons.sentiment_very_satisfied_rounded
          ),
        ReadinessLevel.yellow => (
            'Entrena con ajustes',
            Icons.tune_rounded
          ),
        ReadinessLevel.red => (
            'Prioriza recuperarte',
            Icons.bedtime_rounded
          ),
        ReadinessLevel.unknown => (
            'Registro guardado',
            Icons.check_circle_outline_rounded
          ),
      };

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final style = ReadinessStyle.of(a.readinessLevel);
    final (headline, icon) = _headline(a.readinessLevel);
    final diagnosis = a.feedback?.diagnosis.trim() ?? '';
    final date = a.assessmentDate;

    return Semantics(
      container: true,
      header: true,
      label: '$headline. ${style.semanticLabel}. $diagnosis',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: style.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: style.color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: style.color,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: style.onColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (date != null)
                    Text(
                      _dayLabel(date),
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.neutral3),
                    ),
                  Text(
                    headline,
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                  ),
                  if (diagnosis.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      diagnosis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: AppColors.neutral1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _dayLabel(DateTime d) {
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return 'Hoy';
    }
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

// ── Respuestas como caritas ──────────────────────────────────────────────

class _AnswersRow extends StatelessWidget {
  final WellnessAssessment assessment;
  final WellnessQuestionnaire? questionnaire;
  const _AnswersRow({required this.assessment, required this.questionnaire});

  static IconData _face(int v) => switch (v) {
        <= 1 => Icons.sentiment_very_dissatisfied_rounded,
        2 => Icons.sentiment_dissatisfied_rounded,
        3 => Icons.sentiment_neutral_rounded,
        4 => Icons.sentiment_satisfied_rounded,
        _ => Icons.sentiment_very_satisfied_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final items = <(String, String, int)>[
      ('fatigue', 'Fatiga', a.fatigue),
      ('sleep', 'Sueño', a.sleep),
      ('musclePain', 'Dolor', a.musclePain),
      ('stress', 'Estrés', a.stress),
      ('mood', 'Ánimo', a.mood),
    ];
    final min = questionnaire?.minScore ?? 1;
    final max = questionnaire?.maxScore ?? 5;

    return _Card(
      title: 'Tus respuestas',
      child: Row(
        children: [
          for (final (field, short, value) in items)
            Expanded(
              child: _AnswerTile(
                short: short,
                dimension:
                    questionnaire?.questionFor(field)?.dimension ?? short,
                option: _optionLabel(field, value, min),
                value: value,
                max: max,
                face: _face(value),
                color: ReadinessStyle.forScore(value, min: min, max: max),
              ),
            ),
        ],
      ),
    );
  }

  String? _optionLabel(String field, int value, int min) {
    final options = questionnaire?.questionFor(field)?.options ?? const [];
    final i = value - min;
    return i >= 0 && i < options.length ? options[i] : null;
  }
}

class _AnswerTile extends StatelessWidget {
  final String short;
  final String dimension;
  final String? option;
  final int value;
  final int max;
  final IconData face;
  final Color color;

  const _AnswerTile({
    required this.short,
    required this.dimension,
    required this.option,
    required this.value,
    required this.max,
    required this.face,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final text = option == null ? '$value de $max' : '$option, $value de $max';
    // La cara cambia de forma según el valor: el color no es la única señal.
    return Tooltip(
      message: option ?? '$value de $max',
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: '$dimension: $text',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 1.5),
                ),
                child: Icon(face, color: color, size: 28),
              ),
              const SizedBox(height: 6),
              Text(
                short,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.neutral1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Recomendaciones ──────────────────────────────────────────────────────

class _Recommendations extends StatefulWidget {
  final WellnessAssessment assessment;
  final WellnessQuestionnaire? questionnaire;
  const _Recommendations(
      {required this.assessment, required this.questionnaire});

  @override
  State<_Recommendations> createState() => _RecommendationsState();
}

class _RecommendationsState extends State<_Recommendations> {
  static const _visible = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.assessment.feedback;
    if (f == null) return const SizedBox.shrink();
    // Primero la acción principal de entrenamiento (en rojo es la directiva
    // de descanso activo), luego las alertas y después el resto.
    const training = Icons.sports_handball_rounded;
    final items = <(IconData, Color, String)>[
      if (f.trainingActions.isNotEmpty)
        (training, AppColors.headerGradientTop, f.trainingActions.first),
      for (final alert in f.itemAlerts)
        (Icons.warning_amber_rounded, AppColors.warning, alert.message),
      for (final t in f.trainingActions.skip(1))
        (training, AppColors.headerGradientTop, t),
      for (final l in f.lifestyleActions)
        (Icons.spa_outlined, ReadinessStyle.green, l),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final shown = _expanded ? items : items.take(_visible).toList();
    final hidden = items.length - _visible;

    return _Card(
      title: 'Hoy te recomendamos',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (icon, color, text) in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ExcludeSemantics(
                        child: Icon(icon, size: 18, color: color)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        text,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          color: AppColors.neutral1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (hidden > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.headerGradientTop,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(_expanded ? 'Ver menos' : 'Ver más ($hidden)'),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Detalle plegado ──────────────────────────────────────────────────────

class _Details extends StatelessWidget {
  final WellnessAssessment assessment;
  const _Details({required this.assessment});

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final flag = a.followUp == null
        ? FollowUpFlag.none
        : evaluatePainFlag(a.followUp);
    final flagStyle = FollowUpFlagStyle.of(flag);
    final notes = (a.observations ?? '').trim();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: const Text(
            'Ver detalle',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.black),
          ),
          subtitle: flag == FollowUpFlag.none
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(flagStyle.icon, size: 16, color: flagStyle.color),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          flagStyle.name,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.neutral1),
                        ),
                      ),
                    ],
                  ),
                ),
          children: [
            if (a.followUp != null)
              FollowUpSummaryCard(
                  followUp: a.followUp!, title: 'Detalle de tu reporte'),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Tus observaciones: $notes',
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.neutral1)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final Widget child;
  const _Card({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
