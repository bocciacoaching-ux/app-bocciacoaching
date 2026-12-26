import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/wellness_exceptions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../data/models/wellness.dart';
import '../../../data/providers/wellness_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../wellness_navigation.dart';
import '../widgets/athlete_readiness_view.dart';
import '../widgets/follow_up_widgets.dart';
import '../widgets/readiness_style.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
/// Resultado de un cuestionario: semaforo, diagnostico, alertas y
/// recomendaciones (todo el texto viene del backend).
class WellnessResultScreen extends StatefulWidget {
  final WellnessResultArgs args;
  const WellnessResultScreen({super.key, required this.args});

  @override
  State<WellnessResultScreen> createState() => _WellnessResultScreenState();
}

class _WellnessResultScreenState extends State<WellnessResultScreen> {
  late WellnessAssessment _assessment = widget.args.assessment;
  WellnessQuestionnaire? _questionnaire;

  @override
  void initState() {
    super.initState();
    _loadQuestionnaire();
    final notice = widget.args.notice;
    if (notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(notice));
      });
    }
  }

  Future<void> _loadQuestionnaire() async {
    try {
      final q = await context.read<WellnessProvider>().loadQuestionnaire();
      if (mounted) setState(() => _questionnaire = q);
    } on WellnessException {
      // Sin cuestionario se muestran los valores sin etiqueta.
    }
  }

  /// Solo el propio atleta corrige, y solo el registro de hoy.
  bool get _canEdit {
    if (_assessment.isLegacyScale) return false;
    if (!WellnessNavigation.isAthlete(context)) return false;
    final me = WellnessNavigation.currentUserId(context);
    if (me != null && me != _assessment.athleteId) return false;
    return _assessment.isOnDay(context.read<WellnessProvider>().localToday);
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).pushNamed(
      AppRoutes.wellnessQuestionnaire,
      arguments: WellnessQuestionnaireArgs.edit(_assessment),
    );
    if (updated is WellnessAssessment && mounted) {
      setState(() => _assessment = updated);
      ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar('bn.actualizadas'.tr));
    }
  }

  void _goHome() {
    if (widget.args.fromSubmission || !Navigator.of(context).canPop()) {
      Get.offAllNamed(NavigationHelper.dashboardRoute(context));
    } else {
      Navigator.of(context).pop();
    }
  }

  /// El propio atleta ve una versión visual y breve (sin puntaje); el
  /// entrenador, la completa.
  bool get _isOwnAthleteView {
    if (_assessment.isLegacyScale || !_assessment.hasReadiness) return false;
    if (!WellnessNavigation.isAthlete(context)) return false;
    final me = WellnessNavigation.currentUserId(context);
    return me == null || me == _assessment.athleteId;
  }

  @override
  Widget build(BuildContext context) {
    final a = _assessment;
    final feedback = a.feedback;
    final legacy = !a.hasReadiness;
    final goesHome =
        widget.args.fromSubmission || !Navigator.of(context).canPop();

    return PopScope(
      // Tras responder, "atras" equivale a ir al inicio.
      canPop: !widget.args.fromSubmission,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goHome();
      },
      child: AppScaffold(
        maxContentWidth: AppContentWidth.compact,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          automaticallyImplyLeading: !widget.args.fromSubmission,
          title: Text(
            a.athleteName != null && !WellnessNavigation.isAthlete(context)
                ? 'bn.bienestarDe'.trParams({'nombre': '${a.athleteName}'})
                : 'bn.tuDisponibilidad'.tr,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        body: SafeArea(
          child: _isOwnAthleteView
              ? AthleteReadinessView(
                  assessment: a,
                  questionnaire: _questionnaire,
                  canEdit: _canEdit,
                  onEdit: _edit,
                  onPrimary: _goHome,
                  primaryLabel: goesHome ? 'bn.irInicio'.tr : 'bn.volver'.tr,
                  primaryIcon:
                      goesHome ? Symbols.home_rounded : Symbols.arrow_back_rounded,
                )
              : ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
            children: [
              _Header(assessment: a, maxTotal: _questionnaire?.maxTotal ?? 25),
              if (!legacy && feedback != null) ...[
                // Alertas por item: encima de todo lo demas.
                for (final alert in feedback.itemAlerts) ...[
                  const SizedBox(height: AppSpace.s12),
                  _AlertCard(
                    alert: alert,
                    dimension: _questionnaire?.questionFor(alert.item)?.dimension,
                  ),
                ],
                if (a.followUp != null) ...[
                  const SizedBox(height: AppSpace.s12),
                  FollowUpSummaryCard(
                    followUp: a.followUp!,
                    title: WellnessNavigation.isAthlete(context)
                        ? 'bn.detalleTu'.tr
                        : 'bn.detalle'.tr,
                  ),
                ],
                if (feedback.diagnosis.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s16),
                  _Section(
                    child: Text(feedback.diagnosis,
                        style: TextStyle(
                            fontSize: AppType.bodyLg, height: 1.4,
                            color: AppColors.textPrimary)),
                  ),
                ],
                if (feedback.trainingActions.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s16),
                  _ActionList(
                    title: 'menu.entrenamiento'.tr,
                    icon: Symbols.fitness_center_rounded,
                    actions: feedback.trainingActions,
                    // En rojo el mensaje es directivo.
                    highlightFirst: a.readinessLevel == ReadinessLevel.red,
                    highlightColor: ReadinessStyle.red,
                  ),
                ],
                if (feedback.lifestyleActions.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s12),
                  _ActionList(
                    title: 'bn.estiloVida'.tr,
                    icon: Symbols.spa_rounded,
                    actions: feedback.lifestyleActions,
                  ),
                ],
              ],
              const SizedBox(height: AppSpace.s16),
              _AnswersDetail(assessment: a, questionnaire: _questionnaire),
              if ((a.observations ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: AppSpace.s12),
                _Section(
                  title: 'bn.observaciones'.tr,
                  child: Text(a.observations!.trim()),
                ),
              ],
              const SizedBox(height: AppSpace.s24),
              if (_canEdit) ...[
                SizedBox(
                  height: 52,
                  child: AppButton.secondary(onPressed: _edit, icon: const Icon(Symbols.edit_rounded), child: Text('bn.corregir'.tr)),
                ),
                const SizedBox(height: AppSpace.s8),
              ],
              SizedBox(
                height: 52,
                child: AppButton.primary(onPressed: _goHome, icon: Icon(widget.args.fromSubmission ||
                          !Navigator.of(context).canPop()
                      ? Symbols.home_rounded
                      : Symbols.arrow_back_rounded), child: Text(widget.args.fromSubmission ||
                          !Navigator.of(context).canPop()
                      ? 'bn.irInicio'.tr
                      : 'bn.volver'.tr)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatDay(DateTime? day) {
  if (day == null) return '';
  return '${day.day.toString().padLeft(2, '0')}/'
      '${day.month.toString().padLeft(2, '0')}/${day.year}';
}

class _Header extends StatelessWidget {
  final WellnessAssessment assessment;
  final int maxTotal;
  const _Header({required this.assessment, required this.maxTotal});

  @override
  Widget build(BuildContext context) {
    final a = assessment;
    final legacy = !a.hasReadiness;
    final style = ReadinessStyle.of(
        legacy ? ReadinessLevel.unknown : a.readinessLevel);
    final feedback = a.feedback;
    final fg = legacy ? AppColors.textPrimary : style.onColor;

    return Semantics(
      container: true,
      label: legacy
          ? 'wellnessResult.registroAnteriorEscalaDistinta'.trParams({'a': '${_formatDay(a.assessmentDate)}'})
          : 'wr.semaforoSem'.trParams({
              'a': style.semanticLabel,
              'b': feedback?.status ?? '',
              'c': feedback?.title ?? '',
              'd': '${a.totalScore}',
              'e': '$maxTotal',
            }),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s20),
        decoration: BoxDecoration(
          color: legacy ? AppColors.surfaceVariant : style.fill,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(style.icon, color: fg, size: 28),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      legacy
                          ? 'wellnessResult.registroAnteriorEscalaDistinta2'.tr
                          : (feedback?.status.isNotEmpty == true
                              ? feedback!.status
                              : style.semanticLabel),
                      style: TextStyle(
                          color: fg,
                          fontSize: AppType.titleSm,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(_formatDay(a.assessmentDate),
                      style: TextStyle(
                          color: fg.withValues(alpha: 0.85), fontSize: AppType.bodySm)),
                ],
              ),
              if (!legacy) ...[
                if (feedback?.title.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text(feedback!.title,
                      style: TextStyle(
                          color: fg,
                          fontSize: AppType.title,
                          fontWeight: FontWeight.w800)),
                ],
                const SizedBox(height: AppSpace.s12),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '${a.totalScore}',
                        style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            color: fg)),
                    TextSpan(
                        text: ' / $maxTotal',
                        style: TextStyle(
                            fontSize: AppType.titleSm,
                            fontWeight: FontWeight.w600,
                            color: fg.withValues(alpha: 0.85))),
                  ]),
                ),
                if (a.vetoApplied) ...[
                  const SizedBox(height: AppSpace.s8),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Symbols.info_rounded,
                            size: 20, color: AppColors.textPrimary),
                        SizedBox(width: AppSpace.s8),
                        Expanded(
                          child: Text(
                            'wellnessResult.tuPuntajeTotalEra'.tr,
                            style: TextStyle(
                                color: AppColors.textPrimary, fontSize: AppType.body),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final WellnessItemAlert alert;
  final String? dimension;
  const _AlertCard({required this.alert, this.dimension});

  @override
  Widget build(BuildContext context) {
    final name = dimension ?? alert.item;
    return Semantics(
      container: true,
      label: 'wellnessResult.alerta'.trParams({'a': '$name', 'b': '${alert.message}'}),
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: AppColors.warningContainer,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.readinessAmber, width: 1.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Symbols.warning_amber_rounded,
                  color: AppColors.readinessAmber, size: 26),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$name · ${alert.score}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: AppType.body,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: AppSpace.s4),
                    Text(alert.message,
                        style: TextStyle(
                            fontSize: AppType.body, color: AppColors.textPrimary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String? title;
  final IconData? icon;
  final Widget child;
  const _Section({this.title, this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Semantics(
              header: true,
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: AppColors.primary),
                    const SizedBox(width: AppSpace.s8),
                  ],
                  Text(title!,
                      style: const TextStyle(
                          fontSize: AppType.bodyLg, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.s8),
          ],
          child,
        ],
      ),
    );
  }
}

class _ActionList extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<String> actions;
  final bool highlightFirst;
  final Color? highlightColor;

  const _ActionList({
    required this.title,
    required this.icon,
    required this.actions,
    this.highlightFirst = false,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: title,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < actions.length; i++)
            if (i == 0 && highlightFirst)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpace.s8),
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: (highlightColor ?? AppColors.error)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                      color: highlightColor ?? AppColors.error, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('bn.recomendado'.tr,
                        style: TextStyle(
                            fontSize: AppType.label,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w900,
                            color: highlightColor ?? AppColors.error)),
                    const SizedBox(height: AppSpace.s4),
                    Text(actions[i],
                        style: const TextStyle(
                            fontSize: AppType.bodyLg, fontWeight: FontWeight.w700)),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: AppSpace.s6, right: AppSpace.s8),
                      child: Icon(Symbols.circle_rounded, fill: 1,
                          size: 7, color: AppColors.primary),
                    ),
                    Expanded(
                        child: Text(actions[i],
                            style: const TextStyle(fontSize: AppType.body))),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Las 5 respuestas con la etiqueta elegida (del cuestionario del backend).
class _AnswersDetail extends StatelessWidget {
  final WellnessAssessment assessment;
  final WellnessQuestionnaire? questionnaire;
  const _AnswersDetail({required this.assessment, this.questionnaire});

  @override
  Widget build(BuildContext context) {
    final q = questionnaire;
    final legacy = assessment.isLegacyScale;
    return _Section(
      title: 'bn.tusRespuestas'.tr,
      icon: Symbols.checklist_rounded,
      child: q == null
          ? Text('bn.cargandoDetalle'.tr,
              style: TextStyle(color: AppColors.textSecondary))
          : Column(
              children: [
                for (final item in q.items)
                  if ((assessment.scoreFor(item.field) ?? 0) > 0)
                    _AnswerRow(
                      dimension: item.dimension,
                      value: assessment.scoreFor(item.field)!,
                      // En la escala anterior las etiquetas no aplican.
                      label: legacy
                          ? null
                          : item.labelFor(assessment.scoreFor(item.field)!),
                      max: legacy ? null : q.maxScore,
                      color: legacy
                          ? AppColors.iconMuted
                          : ReadinessStyle.forScore(
                              assessment.scoreFor(item.field)!,
                              min: q.minScore,
                              max: q.maxScore),
                    ),
              ],
            ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  final String dimension;
  final int value;
  final String? label;
  final int? max;
  final Color color;

  const _AnswerRow({
    required this.dimension,
    required this.value,
    required this.label,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final valueText = max == null ? '$value' : '$value/$max';
    return Semantics(
      label: '$dimension: ${label ?? ''} $valueText',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(valueText,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: color, fontSize: AppType.bodySm)),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dimension,
                      style: TextStyle(
                          fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  if (label != null)
                    Text(label!,
                        style: const TextStyle(
                            fontSize: AppType.body, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
