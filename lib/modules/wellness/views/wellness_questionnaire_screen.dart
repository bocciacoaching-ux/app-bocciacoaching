import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/wellness_exceptions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/wellness.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/wellness_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../wellness_followup.dart';
import '../wellness_navigation.dart';
import '../widgets/wellness_follow_up_sheet.dart';
import '../widgets/wellness_question_card.dart';
import '../../../core/theme/app_dimens.dart';

/// Cuestionario diario de bienestar. Las preguntas y opciones vienen de
/// `GET /wellness/questionnaire` (nada fijo en la app).
///
/// Modos ([WellnessQuestionnaireArgs]):
/// - propio (`POST /wellness/me`), obligatorio o no;
/// - correccion (`PUT /wellness/{id}`), precargado;
/// - asistido por el entrenador (`POST /wellness`), con fecha.
class WellnessQuestionnaireScreen extends StatefulWidget {
  final WellnessQuestionnaireArgs args;

  const WellnessQuestionnaireScreen({
    super.key,
    this.args = const WellnessQuestionnaireArgs.self(),
  });

  @override
  State<WellnessQuestionnaireScreen> createState() =>
      _WellnessQuestionnaireScreenState();
}

class _WellnessQuestionnaireScreenState
    extends State<WellnessQuestionnaireScreen> {
  static const int _maxObservations = 1000;

  WellnessQuestionnaire? _questionnaire;
  String? _loadError;
  bool _loading = true;

  final Map<String, int> _scores = {};
  final _observationsCtrl = TextEditingController();
  late DateTime _assessmentDate;

  bool _submitting = false;
  bool _askingFollowUp = false;
  String? _submitError;

  /// Respuestas de seguimiento (se conservan si el atleta cierra la hoja
  /// para cambiar algo y vuelve a continuar).
  WellnessFollowUp? _followUp;
  WellnessValidation? _validation;

  WellnessQuestionnaireArgs get _args => widget.args;
  bool get _isAssisted => _args.mode == WellnessQuestionnaireMode.assisted;
  bool get _isEdit => _args.mode == WellnessQuestionnaireMode.edit;

  @override
  void initState() {
    super.initState();
    final today = context.read<WellnessProvider>().localToday;
    _assessmentDate = _args.initialDate ?? today;
    final existing = _args.existing;
    if (existing != null) {
      _observationsCtrl.text = existing.observations ?? '';
      _followUp = existing.followUp;
    }
    _load();
  }

  @override
  void dispose() {
    _observationsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final q = await context.read<WellnessProvider>().loadQuestionnaire();
      if (!mounted) return;
      final existing = _args.existing;
      setState(() {
        _questionnaire = q;
        if (existing != null && _scores.isEmpty) {
          _scores.addAll(existing.scoresFor(q));
        }
        _loading = false;
      });
    } on WellnessException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    }
  }

  bool get _isComplete {
    final q = _questionnaire;
    return q != null && q.items.every((i) => (_scores[i.field] ?? 0) > 0);
  }

  int get _answeredCount =>
      _questionnaire?.items.where((i) => (_scores[i.field] ?? 0) > 0).length ??
      0;

  // ── Envio ────────────────────────────────────────────────────────────

  /// Ramificaciones: si alguna respuesta las dispara, se preguntan antes de
  /// enviar. Devuelve `false` si el atleta cerró la hoja (no se envía).
  ///
  /// En el registro asistido por el entrenador no se preguntan (las
  /// responde el atleta en su propio registro).
  Future<bool> _askFollowUp() async {
    if (_isAssisted) return true;
    final branches = followUpBranchesForScores(_scores);
    if (branches.isEmpty) {
      _followUp = null;
      return true;
    }
    setState(() => _askingFollowUp = true);
    final result = await askWellnessFollowUp(context,
        branches: branches, initial: _followUp);
    if (!mounted) return false;
    setState(() => _askingFollowUp = false);
    if (result == null) return false;
    _followUp = result.isEmpty ? null : result;
    return true;
  }

  Future<void> _continue() async {
    if (_submitting || _askingFollowUp || !_isComplete) return;
    if (!await _askFollowUp()) return;
    if (!mounted) return;
    await _submit();
  }

  Future<void> _submit() async {
    if (_submitting || !_isComplete) return; // Evita el doble envio.
    setState(() {
      _submitting = true;
      _submitError = null;
      _validation = null;
    });

    final answers = WellnessAnswers(
      scores: Map.of(_scores),
      observations: _observationsCtrl.text,
      followUp: _isAssisted ? null : _followUp,
    );
    final provider = context.read<WellnessProvider>();

    try {
      switch (_args.mode) {
        case WellnessQuestionnaireMode.self:
          final teamId = context.read<TeamProvider>().selectedTeam?.teamId;
          final result = await provider.submitToday(answers, teamId: teamId);
          if (!mounted) return;
          _goToResult(WellnessResultArgs(
            result.assessment,
            notice: result.alreadyExisted ? result.message : null,
            fromSubmission: true,
          ));
        case WellnessQuestionnaireMode.edit:
          final updated = await provider.updateAssessment(
              _args.existing!.dailyWellnessId, answers);
          if (!mounted) return;
          Navigator.of(context).pop(updated);
        case WellnessQuestionnaireMode.assisted:
          final created = await provider.service.submitForAthlete(
            athleteId: _args.athleteId!,
            teamId: _args.teamId,
            assessmentDate: _assessmentDate,
            answers: answers,
          );
          if (!mounted) return;
          Navigator.of(context).pushReplacementNamed(
            AppRoutes.wellnessResult,
            arguments: WellnessResultArgs(created),
          );
      }
    } on WellnessValidation catch (e) {
      if (!mounted) return;
      setState(() {
        _validation = e;
        _submitError = e.message;
      });
    } on WellnessException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _goToResult(WellnessResultArgs args) {
    if (_args.mandatory) {
      // Tras el gate no hay a donde volver: el resultado reemplaza la pila.
      Get.offAllNamed(AppRoutes.wellnessResult, arguments: args);
    } else {
      Navigator.of(context)
          .pushReplacementNamed(AppRoutes.wellnessResult, arguments: args);
    }
  }

  Future<void> _logout() async {
    final teamProvider = context.read<TeamProvider>();
    await AuthService.instance.logout(navigate: false);
    teamProvider.clear();
    Get.offAllNamed(AppRoutes.login);
  }

  Future<void> _pickDate() async {
    final today = context.read<WellnessProvider>().localToday;
    final picked = await showDatePicker(
      context: context,
      initialDate: _assessmentDate,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today, // Un dia futuro devuelve 400.
      helpText: 'Fecha del registro',
    );
    if (picked != null) setState(() => _assessmentDate = picked);
  }

  // ── UI ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final title = switch (_args.mode) {
      WellnessQuestionnaireMode.self => 'Bienestar de hoy',
      WellnessQuestionnaireMode.edit => 'Corregir respuestas',
      WellnessQuestionnaireMode.assisted => 'Registrar por el atleta',
    };

    return PopScope(
      // Gate diario: no se puede cerrar ni volver atras.
      canPop: !_args.mandatory,
      child: AppScaffold(
        maxContentWidth: AppContentWidth.compact,
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          automaticallyImplyLeading: !_args.mandatory,
          title: Text(title,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          actions: [
            if (_args.mandatory)
              TextButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded, size: 20),
                label: const Text('Cerrar sesión'),
              ),
          ],
        ),
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
          child: CircularProgressIndicator(color: AppColors.primary));
    }
    final q = _questionnaire;
    if (q == null) {
      return _LoadError(
          message: _loadError ?? 'No se pudo cargar el cuestionario.',
          onRetry: _load);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
      children: [
        if (_isAssisted) ...[
          _buildAssistedHeader(),
          _ProgressHeader(answered: _answeredCount, total: q.items.length),
          const SizedBox(height: AppSpace.s16),
        ] else ...[
          // Encabezado del diseño (Figma «Inicio-Atleta-escala»).
          Semantics(
            header: true,
            child: Text(
              '¿Cómo te sientes hoy?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppType.title,
                height: 24 / 20,
                fontWeight: FontWeight.w600,
                color: AppColors.textStrong,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s6),
          Text(
            'Es importante que puedas responder esta escala antes de tu '
            'actividad diariamente.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: AppType.body, height: 20 / 14, color: AppColors.textStrong),
          ),
          const SizedBox(height: AppSpace.s16),
        ],
        for (var i = 0; i < q.items.length; i++) ...[
          WellnessQuestionCard(
            question: q.items[i],
            index: i,
            total: q.items.length,
            minScore: q.minScore,
            maxScore: q.maxScore,
            value: _scores[q.items[i].field],
            enabled: !_submitting,
            errors: _validation?.errorsFor(q.items[i].field) ?? const [],
            onChanged: (v) => setState(() => _scores[q.items[i].field] = v),
          ),
          const SizedBox(height: AppSpace.s8),
        ],
        _buildObservations(),
        const SizedBox(height: AppSpace.s16),
        if (_submitError != null) ...[
          Semantics(
            liveRegion: true,
            child: _InfoBanner(
              icon: Icons.error_outline_rounded,
              text: _submitError!,
              isError: true,
            ),
          ),
        ],
        SizedBox(
          height: 44,
          child: FilledButton(
            onPressed: _isComplete && !_submitting && !_askingFollowUp
                ? _continue
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              // Deshabilitado como en el diseño (gris #E6E6E6).
              disabledBackgroundColor: AppColors.border,
              disabledForegroundColor: AppColors.borderStrong.withAlpha(0xB3),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _submitting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  )
                : Text(
                    _isEdit ? 'Guardar cambios' : 'Continuar',
                    style: const TextStyle(
                        fontSize: AppType.body, fontWeight: FontWeight.w600),
                  ),
          ),
        ),
        if (!_isComplete)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text(
              'Responde las ${q.items.length} preguntas para continuar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: AppType.bodySm, color: AppColors.textSecondary),
            ),
          ),
      ],
    );
  }

  Widget _buildAssistedHeader() {
    final date = _assessmentDate;
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Atleta: ${_args.athleteName ?? ''}',
              style: const TextStyle(
                  fontSize: AppType.bodyLg, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.s8),
          OutlinedButton.icon(
            onPressed: _submitting ? null : _pickDate,
            icon: const Icon(Icons.event_rounded),
            label: Text('Fecha: $dateText'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ],
      ),
    );
  }

  Widget _buildObservations() {
    final hasError =
        _validation?.errorsFor('observations').isNotEmpty ?? false;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _observationsCtrl,
        enabled: !_submitting,
        maxLength: _maxObservations,
        minLines: 2,
        maxLines: 5,
        decoration: InputDecoration(
          labelText: 'Observaciones (opcional)',
          border: const OutlineInputBorder(),
          errorText: hasError
              ? _validation!.errorsFor('observations').join('\n')
              : null,
        ),
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  final int answered;
  final int total;
  const _ProgressHeader({required this.answered, required this.total});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$answered de $total preguntas respondidas',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$answered de $total respondidas',
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : answered / total,
              minHeight: 8,
              backgroundColor: AppColors.surfaceVariant,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isError;
  const _InfoBanner(
      {required this.icon, required this.text, this.isError = false});

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : AppColors.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: AppSpace.s8),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: AppType.body, color: AppColors.textPrimary))),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 48, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: AppColors.primaryFill),
            ),
          ],
        ),
      ),
    );
  }
}
