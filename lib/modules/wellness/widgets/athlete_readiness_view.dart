import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../wellness_followup.dart';
import 'follow_up_widgets.dart';
import 'readiness_style.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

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
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24),
      children: [
        _Hero(assessment: a),
        const SizedBox(height: AppSpace.s12),
        _AnswersRow(assessment: a, questionnaire: questionnaire),
        const SizedBox(height: AppSpace.s12),
        _Recommendations(assessment: a, questionnaire: questionnaire),
        if (hasFollowUp || hasNotes) ...[
          const SizedBox(height: AppSpace.s12),
          _Details(assessment: a),
        ],
        const SizedBox(height: AppSpace.s20),
        SizedBox(
          height: 52,
          child: AppButton.primary(onPressed: onPrimary, icon: Icon(primaryIcon), child: Text(primaryLabel)),
        ),
        if (canEdit) ...[
          const SizedBox(height: AppSpace.s4),
          SizedBox(
            height: 48,
            child: TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Symbols.edit_rounded, size: 20),
              label: Text('bn.corregir'.tr),
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryStrong),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Estado del día ────────────────────────────────────────────────────────

/// Estado del día tal como lo ve el atleta. [blocked] = no debe entrenar:
/// semáforo rojo, o dolor con bandera roja (evaluación clínica), aunque el
/// semáforo no esté en rojo.
class AthleteDayStatus {
  final String headline;
  final String message;
  final IconData icon;
  final Color color;
  final Color background;
  final Color onColor;
  final bool blocked;

  const AthleteDayStatus._(this.headline, this.message, this.icon, this.color,
      this.background, this.onColor, this.blocked);

  static AthleteDayStatus of(WellnessAssessment a) {
    final style = ReadinessStyle.of(a.readinessLevel);
    final diagnosis = a.feedback?.diagnosis.trim() ?? '';
    final painRedFlag = a.followUp != null &&
        evaluatePainFlag(a.followUp) == FollowUpFlag.red;
    if (painRedFlag) {
      return AthleteDayStatus._(
        'athleteReadiness.hoyNoEntrenes'.tr,
        'athleteReadiness.tuDolorNecesitaEvaluacion'.tr,
        Symbols.do_not_disturb_on_rounded,
        ReadinessStyle.red,
        ReadinessStyle.red,
        Colors.white,
        true,
      );
    }
    return switch (a.readinessLevel) {
      ReadinessLevel.red => AthleteDayStatus._(
          'athleteReadiness.hoyNoEntrenes'.tr,
          'athleteReadiness.tuCuerpoNecesitaRecuperarse'.tr,
          Symbols.do_not_disturb_on_rounded,
          ReadinessStyle.red,
          ReadinessStyle.red,
          Colors.white,
          true,
        ),
      ReadinessLevel.yellow => AthleteDayStatus._('athleteReadiness.entrenaConAjustes'.tr,
          diagnosis, Symbols.tune_rounded, style.color, style.background,
          style.onColor, false),
      ReadinessLevel.green => AthleteDayStatus._('athleteReadiness.listoParaEntrenar'.tr,
          diagnosis, Symbols.sentiment_very_satisfied_rounded, style.color,
          style.background, style.onColor, false),
      ReadinessLevel.unknown => AthleteDayStatus._('ar.registroGuardado'.tr,
          diagnosis, Symbols.check_circle_rounded, style.color,
          style.background, style.onColor, false),
    };
  }
}

class _Hero extends StatelessWidget {
  final WellnessAssessment assessment;
  const _Hero({required this.assessment});

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final st = AthleteDayStatus.of(a);
    final date = a.assessmentDate;
    // Bloqueado: fondo rojo sólido con texto blanco (4,98:1), para que no
    // haya dudas. Si no, fondo suave con texto oscuro.
    final fg = st.blocked ? Colors.white : AppColors.textStrong;
    final fgSoft = st.blocked ? Colors.white : AppColors.textPrimary;

    return Semantics(
      container: true,
      header: true,
      liveRegion: st.blocked,
      label: '${st.headline}. ${st.message}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: st.background,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
              color: st.blocked
                  ? st.color
                  : st.color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: st.blocked ? Colors.white : st.color,
                shape: BoxShape.circle,
              ),
              child: Icon(st.icon,
                  size: st.blocked ? 44 : 36,
                  color: st.blocked ? st.color : st.onColor),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (date != null)
                    Text(
                      _dayLabel(date),
                      style: TextStyle(
                          fontSize: AppType.label,
                          color: st.blocked ? Colors.white : AppColors.textSecondary),
                    ),
                  Text(
                    st.headline,
                    style: TextStyle(
                      fontSize: st.blocked ? 26 : 22,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  if (st.message.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.s4),
                    Text(
                      st.message,
                      style: TextStyle(
                        fontSize: AppType.body,
                        height: 1.35,
                        fontWeight:
                            st.blocked ? FontWeight.w600 : FontWeight.w400,
                        color: fgSoft,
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
      return 'tablero.hoy'.tr;
    }
    return fechaCorta(d);
  }
}

// ── Respuestas como caritas ──────────────────────────────────────────────

class _AnswersRow extends StatelessWidget {
  final WellnessAssessment assessment;
  final WellnessQuestionnaire? questionnaire;
  const _AnswersRow({required this.assessment, required this.questionnaire});

  static IconData _face(int v) => switch (v) {
        <= 1 => Symbols.sentiment_very_dissatisfied_rounded,
        2 => Symbols.sentiment_dissatisfied_rounded,
        3 => Symbols.sentiment_neutral_rounded,
        4 => Symbols.sentiment_satisfied_rounded,
        _ => Symbols.sentiment_very_satisfied_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final items = <(String, String, int)>[
      ('fatigue', 'bn.dim.fatigue'.tr, a.fatigue),
      ('sleep', 'bn.dim.sleep'.tr, a.sleep),
      ('musclePain', 'ar.dolor'.tr, a.musclePain),
      ('stress', 'bn.dim.stress'.tr, a.stress),
      ('mood', 'bn.dim.mood'.tr, a.mood),
    ];
    final min = questionnaire?.minScore ?? 1;
    final max = questionnaire?.maxScore ?? 5;

    return _Card(
      title: 'bn.tusRespuestas'.tr,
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
    final text = option == null ? 'athleteReadiness.de'.trParams({'a': '$value', 'b': '$max'}) : 'athleteReadiness.de2'.trParams({'a': '$option', 'b': '$value', 'c': '$max'});
    // La cara cambia de forma según el valor: el color no es la única señal.
    return Tooltip(
      message: option ?? 'athleteReadiness.de'.trParams({'a': '$value', 'b': '$max'}),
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
              const SizedBox(height: AppSpace.s6),
              Text(
                short,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.label,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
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
    const training = Symbols.sports_handball_rounded;
    final items = <(IconData, Color, String)>[
      if (f.trainingActions.isNotEmpty)
        (training, AppColors.primaryStrong, f.trainingActions.first),
      for (final alert in f.itemAlerts)
        (Symbols.warning_amber_rounded, AppColors.warning, alert.message),
      for (final t in f.trainingActions.skip(1))
        (training, AppColors.primaryStrong, t),
      for (final l in f.lifestyleActions)
        (Symbols.spa_rounded, ReadinessStyle.green, l),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final shown = _expanded ? items : items.take(_visible).toList();
    final hidden = items.length - _visible;

    final blocked = AthleteDayStatus.of(widget.assessment).blocked;
    return _Card(
      title: blocked ? 'athleteReadiness.hacerHoyLugarEntrenar'.tr : 'athleteReadiness.hoyTeRecomendamos'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (icon, color, text) in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: ExcludeSemantics(
                        child: Icon(icon, size: 18, color: color)),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s6),
                      child: Text(
                        text,
                        style: TextStyle(
                          fontSize: AppType.body,
                          height: 1.35,
                          color: AppColors.textPrimary,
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
                  foregroundColor: AppColors.primaryStrong,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(_expanded ? 'athleteReadiness.verMenos'.tr : 'athleteReadiness.verMas'.trParams({'a': '$hidden'})),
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
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s2),
          childrenPadding: const EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
          title: Text(
            'profile.verDetalle'.tr,
            style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.w700,
                color: AppColors.textStrong),
          ),
          subtitle: flag == FollowUpFlag.none
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s4),
                  child: Row(
                    children: [
                      Icon(flagStyle.icon, size: 16, color: flagStyle.color),
                      const SizedBox(width: AppSpace.s6),
                      Flexible(
                        child: Text(
                          flagStyle.name,
                          style: TextStyle(
                              fontSize: AppType.bodySm,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
          children: [
            if (a.followUp != null)
              FollowUpSummaryCard(
                  followUp: a.followUp!, title: 'bn.detalleTu'.tr),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('athleteReadiness.tusObservaciones'.trParams({'a': '$notes'}),
                    style: TextStyle(
                        fontSize: AppType.body, color: AppColors.textPrimary)),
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
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.w700,
                color: AppColors.textStrong,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          child,
        ],
      ),
    );
  }
}
