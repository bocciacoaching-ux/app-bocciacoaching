import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/theory_service.dart';
import '../../../core/services/training_rules_service.dart';
import '../../../data/models/theory.dart';
import 'quiz_results_screen.dart';
import 'quizzes_screen.dart';
import '../../../data/models/training_session.dart';
import '../../../data/providers/training_session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/section_setup_widgets.dart';
import '../widgets/live_training_widgets.dart';
import '../widgets/intensity_widgets.dart';
import '../../../core/services/live_training_service.dart';
import 'live_training_screen.dart';
import 'micro_planner_screen.dart';
import '../widgets/macrocycle_style.dart';

import '../../../shared/widgets/app_notice.dart';
import '../widgets/session_schedule_sheet.dart';
import '../../../core/features/feature_keys.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../data/providers/feature_provider.dart';
/// Abre el detalle de una sesión sin perder la pantalla de origen: en
/// escritorio como ventana amplia (con sus dos paneles), en el celular y la
/// tablet vertical como pantalla completa.
Future<void> openSessionDetail(BuildContext context, String sessionId) =>
    openAdaptive<void>(context, (_) => TrainingSessionDetailScreen(sessionId: sessionId),
        maxWidth: 1180, breakpoint: 1000);

/// Pantalla de detalle de una sesión de entrenamiento.
///
/// Muestra la información completa de la sesión, sus 4 partes
/// (Propulsion, Saremas, 2x1, Escenarios de juego) y las secciones
/// dentro de cada parte, con opción de agregar/editar secciones
/// y cambiar el estado de la sesión.
class TrainingSessionDetailScreen extends StatefulWidget {
  final String sessionId;

  const TrainingSessionDetailScreen({super.key, required this.sessionId});

  @override
  State<TrainingSessionDetailScreen> createState() =>
      _TrainingSessionDetailScreenState();
}

class _TrainingSessionDetailScreenState
    extends State<TrainingSessionDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: Icon(Symbols.arrow_back_rounded, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'trainingSessionDetail.detalleSesion'.tr,
          style: AppTextStyles.titleLarge.copyWith(fontSize: AppType.titleSm),
        ),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Symbols.more_vert_rounded, color: AppColors.iconMuted),
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Symbols.edit_rounded,
                        size: 18, color: AppColors.primary),
                    SizedBox(width: AppSpace.s8),
                    Text('trainingSessionDetail.editarPlanificador'.tr),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'copy',
                child: Row(
                  children: [
                    Icon(Symbols.copy_all_rounded, size: 18, color: AppColors.primary),
                    SizedBox(width: AppSpace.s8),
                    Text('microcycleOverview.copiarOtroDia'.tr),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'move',
                child: Row(
                  children: [
                    Icon(Symbols.event_repeat_rounded, size: 18, color: AppColors.primary),
                    SizedBox(width: AppSpace.s8),
                    Text('microcycleOverview.moverOtraFecha'.tr),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Symbols.delete_outline_rounded,
                        size: 18, color: AppColors.error),
                    SizedBox(width: AppSpace.s8),
                    Text('privacySecurity.eliminar'.tr, style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpace.s4),
        ],
      ),
      body: Consumer<TrainingSessionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          final session = provider.currentSession;
          if (session == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Symbols.error_rounded,
                      size: 48, color: AppColors.iconMuted),
                  const SizedBox(height: AppSpace.s16),
                  Text(
                    provider.errorMessage ?? 'trainingSessionDetail.sesionNoEncontrada'.tr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }

          return _buildBody(context, session, provider);
        },
      ),
    );
  }

  /// Ancho desde el que se usan dos paneles (tablet horizontal y escritorio).
  static const double _twoPaneBreakpoint = 900;

  /// Ancho desde el que el encabezado y los lanzamientos van lado a lado.
  static const double _pairBreakpoint = 620;

  bool _hasAthleteReport(TrainingSession session) =>
      session.feedbackAt != null ||
      session.startDistanceMeters != null ||
      session.startFatigueRpe != null ||
      session.startTime != null ||
      session.parts.any((p) => p.athleteRpe != null || p.photoEvidence != null || p.coachRated) ||
      _hitsThrows(session) > 0;

  bool _isFinished(TrainingSession s) {
    final st = (s.status ?? '').toLowerCase();
    return st == 'finalizada' || st == 'terminada' || st == 'cancelada';
  }

  /// Hora programada de la sesión (ordena varias sesiones del mismo día).
  Future<void> _editTime(TrainingSession session) async {
    final parts = (session.scheduledTime ?? '').split(':');
    final initial = parts.length == 2
        ? TimeOfDay(hour: int.tryParse(parts[0]) ?? 8, minute: int.tryParse(parts[1]) ?? 0)
        : const TimeOfDay(hour: 8, minute: 0);
    final t = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'microPlanner.horaSesion'.tr,
      cancelText: session.scheduledTime == null ? 'comun.cancelar'.tr : 'trainingSessionDetail.quitarHora'.tr,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (!mounted) return;
    // "Quitar hora" (cancelar con hora asignada) la borra.
    if (t == null && session.scheduledTime == null) return;
    final value = t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final r = await LiveTrainingService.instance.setTime(widget.sessionId, value);
    if (!mounted) return;
    if (!r.ok) {
      AppNotice.error(context, r.error!);
      return;
    }
    await context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
  }

  bool _notStarted(TrainingSession s) =>
      s.startTime == null && (s.status ?? 'programada').toLowerCase() == 'programada';

  /// Intensidad que esperaba el entrenador frente al RPE del atleta.
  Widget _buildIntensityCard(TrainingSession session) {
    final editable = _notStarted(session);
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Symbols.speed_rounded, size: 20, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text('trainingSessionDetail.intensidadSesion'.tr, style: AppTextStyles.titleMedium.copyWith(fontSize: AppType.body))),
          if (editable)
            TextButton.icon(
              onPressed: () async {
                final ok = await showPlannedRpeSheet(context, sessionId: widget.sessionId, current: session.plannedRpe);
                if (ok && mounted) await context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
              },
              icon: Icon(session.plannedRpe == null ? Symbols.add_rounded : Symbols.edit_rounded, size: 18),
              label: Text(session.plannedRpe == null ? 'trainingSessionDetail.indicar'.tr : 'comun.cambiar'.tr),
            ),
        ]),
        const SizedBox(height: AppSpace.s8),
        IntensityVs(planned: session.plannedRpe, athlete: session.athleteRpe),
        if (editable && session.plannedRpe == null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('trainingSessionDetail.indicaTanDuraEsperas'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ] else if (!editable && session.plannedRpe == null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('trainingSessionDetail.noIndicoIntensidadEsperada'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }

  bool _isLive(TrainingSession s) => (s.status ?? '').toLowerCase().replaceAll('_', '') == 'enproceso';

  /// Calificación del entrenador de un bloque (RPE observado, calidad y nota).
  Future<void> _rateBlock(SessionPart part) async {
    final id = part.sessionPartId;
    if (id == null) return;
    final saved = await showCoachRatingSheet(
      context,
      partId: id,
      partName: part.name ?? 'trainingSessionDetail.bloque'.trParams({'a': '${part.order}'}),
      athleteRpe: part.athleteRpe,
      athleteScore: part.athleteScore,
      coachRpe: part.coachRpe,
      coachScore: part.coachScore,
      coachNote: part.coachNote,
    );
    if (saved != null && mounted) {
      await context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
    }
  }

  Widget _liveBanner(TrainingSession session) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s16),
        child: Material(
          color: AppColors.inProgressBg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => LiveTrainingScreen(sessionId: widget.sessionId),
            )),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
              child: Row(children: [
                LivePulse(size: 8),
                SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text('trainingSessionDetail.atletaEstaEntrenandoAhora'.tr,
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                Text('liveTraining.verVivo'.tr, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.inProgress)),
                Icon(Symbols.chevron_right_rounded, color: AppColors.inProgress),
              ]),
            ),
          ),
        ),
      );

  Widget _buildBody(
    BuildContext context,
    TrainingSession session,
    TrainingSessionProvider provider,
  ) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;

      // Tablet horizontal y escritorio: resumen a la izquierda (fijo) y
      // bloques a la derecha, cada panel con su propio desplazamiento.
      if (w >= _twoPaneBreakpoint) {
        final side = (w * 0.36).clamp(340.0, 440.0);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: side,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s8, AppSpace.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _summaryChildren(session, provider, paired: false),
              ),
            ),
          ),
          VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s20, AppSpace.s20, AppSpace.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _blocksChildren(session),
              ),
            ),
          ),
        ]);
      }

      // Teléfono y tablet vertical: una columna; en tablet el encabezado y
      // los lanzamientos comparten fila.
      return SingleChildScrollView(
        padding: EdgeInsets.all(w >= _pairBreakpoint ? AppSpace.s20 : AppSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ..._summaryChildren(session, provider, paired: w >= _pairBreakpoint),
            ..._blocksChildren(session),
          ],
        ),
      );
    });
  }

  /// Resumen: encabezado, lanzamientos, estado, lo que reportó el atleta y fotos.
  List<Widget> _summaryChildren(
    TrainingSession session,
    TrainingSessionProvider provider, {
    required bool paired,
  }) {
    return [
      if (_isLive(session)) _liveBanner(session),
      if (paired)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _buildSessionHeader(session)),
            const SizedBox(width: AppSpace.s16),
            Expanded(child: _buildThrowsSummary(session)),
          ]),
        )
      else ...[
        _buildSessionHeader(session),
        const SizedBox(height: AppSpace.s16),
        _buildThrowsSummary(session),
      ],
      const SizedBox(height: AppSpace.s12),
      _editActions(session),
      const SizedBox(height: AppSpace.s16),
      _buildIntensityCard(session),
      const SizedBox(height: AppSpace.s16),
      _buildStatusSection(session, provider),
      const SizedBox(height: AppSpace.s20),
      if (_hasAthleteReport(session)) ...[
        _sectionTitle('trainingSessionDetail.loReportoAtleta'.tr, Symbols.forum_rounded),
        const SizedBox(height: AppSpace.s8),
        _buildAthleteReport(session),
        const SizedBox(height: AppSpace.s20),
      ],
      if (session.photoEvidences.isNotEmpty) ...[
        _sectionTitle('trainingSessionDetail.evidenciasFotograficas'.tr, Symbols.photo_library_rounded),
        const SizedBox(height: AppSpace.s8),
        _buildPhotoEvidences(session),
        const SizedBox(height: AppSpace.s20),
      ],
    ];
  }

  /// Componentes con el mismo formato del planificador (y su avance).
  List<Widget> _blocksChildren(TrainingSession session) {
    return [
      Row(children: [
        Expanded(child: _sectionTitle('trainingSessionDetail.componentes'.tr, Symbols.view_agenda_rounded)),
        if (_isScheduled(session) && !context.watch<FeatureProvider>().isHidden(FeatureKeys.coachTheory))
          TextButton.icon(
            onPressed: () => _addTheoryBlock(session),
            icon: Icon(Symbols.menu_book_rounded, size: 18, color: AppColors.chart4),
            label: Text('trainingPlayer.bloqueTeorico'.tr, style: TextStyle(fontWeight: FontWeight.w600)),
          ),
      ]),
      Padding(
        padding: EdgeInsets.only(bottom: AppSpace.s8),
        child: Text('trainingSessionDetail.igualPlanificadorCadaEjercicio'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      ),
      for (final part in session.parts)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: part.quizId != null ? _theoryCard(part) : _componentCard(session, part),
        ),
      if (session.parts.isEmpty) _buildEmptyParts(),
      const SizedBox(height: AppSpace.s24),
    ];
  }

  /// La sesión todavía no empieza: se puede editar en el planificador.
  static bool _isScheduled(TrainingSession s) {
    final st = (s.status ?? '').trim().toLowerCase();
    return st.isEmpty || st == 'programada' || st == 'pendiente';
  }

  /// Editar en el planificador o, si ya empezó, el aviso de que no se puede.
  Widget _editActions(TrainingSession session) {
    if (_isScheduled(session)) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: AppButton.primary(onPressed: () => _editInPlanner(session), icon: const Icon(Symbols.edit_rounded, size: 20), child: Text('trainingSessionDetail.editarPlanificador'.tr, style: TextStyle(fontWeight: FontWeight.w700))),
      );
    }
    final done = _isFinished(session);
    final color = done ? AppColors.success : AppColors.warning;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Symbols.lock_outline_rounded, size: 18, color: color),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text(
            done
                ? 'trainingSessionDetail.sesionCerradaAtletaYa'.tr
                : 'trainingSessionDetail.sesionYaEmpezoNo'.tr,
            style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary),
          ),
        ),
      ]),
    );
  }

  Future<void> _editInPlanner(TrainingSession session) async {
    final id = session.trainingSessionId;
    if (id == null) return;
    final day = MicroPlannerScreen.dayKey(session.dayOfWeek);
    if (day == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('trainingSessionDetail.noReconoceDiaSesion'.tr, type: NoticeType.error));
      return;
    }
    final provider = context.read<TrainingSessionProvider>();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MicroPlannerScreen(
        microcycleId: session.microcycleId,
        initialDay: day,
        sessionId: id,
        title: 'microPlanner.editarSesion'.tr,
      ),
    ));
    if (mounted) await provider.loadFullSession(widget.sessionId);
  }

  // ── Header de la sesión ──────────────────────────────────────────

  Widget _buildSessionHeader(TrainingSession session) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.s8),
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Symbols.fitness_center_rounded,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.dayOfWeek ?? 'trainingSessionDetail.sinDiaAsignado'.tr,
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: AppSpace.s4),
                    Text(
                      'trainingSessionDetail.duracionMinutos'.trParams({'a': '${session.duration}'}),
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s6),
                    // Hora programada (un atleta puede tener varias sesiones el mismo día).
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      onTap: _isFinished(session) ? null : () => _editTime(session),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Symbols.schedule_rounded, size: 15, color: AppColors.primary),
                        const SizedBox(width: AppSpace.s4),
                        Text(
                          session.scheduledTime == null ? 'trainingSessionDetail.sinHoraAsignar'.tr : 'trainingSessionDetail.hora'.trParams({'a': '${session.scheduledTime}'}),
                          style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                        if (!_isFinished(session)) ...[
                          const SizedBox(width: AppSpace.s2),
                          Icon(Symbols.edit_rounded, size: 13, color: AppColors.primary),
                        ],
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (session.startTime != null || session.endTime != null) ...[
            const SizedBox(height: AppSpace.s12),
            Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpace.s12),
            Wrap(
              spacing: AppSpace.s12,
              runSpacing: AppSpace.s8,
              children: [
                if (session.startTime != null)
                  _infoChip(
                    Symbols.play_arrow_rounded,
                    'td.inicio'.trParams({'a': _formatDateTime(session.startTime!)}),
                    AppColors.primary,
                  ),
                if (session.endTime != null)
                  _infoChip(
                    Symbols.stop_rounded,
                    'td.fin'.trParams({'a': _formatDateTime(session.endTime!)}),
                    AppColors.textSecondary,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── Resumen de lanzamientos ──────────────────────────────────────

  Widget _buildThrowsSummary(TrainingSession session) {
    final assigned = session.assignedThrows;
    final max = session.maxThrows;
    final remaining = session.remainingThrows;
    final progress = max > 0 ? (assigned / max).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Symbols.sports_baseball_rounded,
                  size: 20, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Text(
                'sx.lanzamientos'.tr,
                style: AppTextStyles.titleMedium.copyWith(fontSize: AppType.body),
              ),
              const Spacer(),
              Text(
                '${session.throwPercentage.toStringAsFixed(0)}%',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress >= 1.0 ? AppColors.success : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _throwStat('td.asignados'.tr, '$assigned', AppColors.primary),
              _throwStat('trainingPlayer.maximo'.tr, '$max', AppColors.chart2),
              _throwStat(
                'td.restantes'.tr,
                '$remaining',
                remaining < 0 ? AppColors.error : AppColors.success,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _throwStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyles.headlineMedium.copyWith(
            color: color,
            fontSize: AppType.title,
          ),
        ),
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  // ── Estado de la sesión ──────────────────────────────────────────

  Widget _buildStatusSection(
      TrainingSession session, TrainingSessionProvider provider) {
    final currentStatus = session.status ?? 'Programada';
    const statuses = TrainingSessionStatus.values;

    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Symbols.flag_rounded,
                  size: 20, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Text(
                'trainingSessionDetail.estadoSesion'.tr,
                style: AppTextStyles.titleMedium.copyWith(fontSize: AppType.body),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: statuses.map((status) {
              final isSelected = status.label == currentStatus;
              final color = _statusColor(status.label);
              return GestureDetector(
                onTap: isSelected
                    ? null
                    : () => _changeStatus(
                          session.trainingSessionId!,
                          status.label,
                          provider,
                        ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? color.withValues(alpha: 0.15)
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    border: Border.all(
                      color: isSelected ? color : AppColors.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Text(
                    sessionStatusText(status.label),
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? color : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Evidencias fotográficas ──────────────────────────────────────

  Widget _buildPhotoEvidences(TrainingSession session) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: session.photoEvidences.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.s8),
        itemBuilder: (context, index) {
          final url = session.photoEvidences[index];
          return ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              width: 120,
              height: 120,
              color: AppColors.surfaceVariant,
              // Evidencia como URL o base64.
              child: AppImage(
                source: url,
                width: 120,
                height: 120,
                fallback: Center(
                  child: Icon(
                    Symbols.broken_image_rounded,
                    color: AppColors.iconMuted,
                    size: 32,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Partes de la sesión ──────────────────────────────────────────

  Widget _buildEmptyParts() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(Symbols.view_agenda_rounded,
                size: 40, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s8),
            Text(
              'trainingSessionDetail.sinPartesRegistradas'.tr,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Componentes (formato del planificador) ────────────────────────

  /// Componente del catálogo por el nombre del bloque (null = bloque propio).
  static String? _componentKey(String? name) {
    final n = (name ?? '').toLowerCase().replaceAll('ó', 'o').replaceAll('+', '').trim();
    if (n.startsWith('propulsi')) return 'propulsion';
    if (n.startsWith('saremas')) return 'saremas';
    if (n == '2x1' || n.startsWith('2 x 1')) return '2x1';
    if (n.startsWith('escenario')) return 'escenarios';
    return null;
  }

  static Color _componentColor(String? key) => switch (key) {
        'propulsion' => AppColors.primary,
        'saremas' => AppColors.chart3,
        '2x1' => AppColors.chart2,
        'escenarios' => AppColors.chart5,
        _ => AppColors.iconMuted,
      };

  static IconData _componentIcon(String? key) => switch (key) {
        'propulsion' => Symbols.sports_handball_rounded,
        'saremas' => Symbols.track_changes_rounded,
        '2x1' => Symbols.compare_arrows_rounded,
        'escenarios' => Symbols.sports_esports_rounded,
        _ => Symbols.view_agenda_rounded,
      };

  /// La sesión ya empezó: se muestra el avance de cada ejercicio.
  bool _showProgress(TrainingSession s) => !_isScheduled(s);

  Widget _componentCard(TrainingSession session, SessionPart part) {
    final key = _componentKey(part.name);
    final color = _componentColor(key);
    final total = session.parts.where((p) => p.quizId == null).fold<int>(0, (a, p) => a + p.totalThrows);
    final share = total == 0 ? 0 : (part.totalThrows * 100 / total).round();
    final exercises = SessionExercise.of(part.sections);
    final seconds = _partSeconds(part);
    final hitThrows = _partHitsThrows(part);
    return MacroCard(
      accent: color,
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s8),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          initiallyExpanded: true,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(_componentIcon(key), color: color, size: 19),
          ),
          title: Text(part.name ?? 'st.bloque'.tr,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
          subtitle: Text(
            'td.lanzShare'.trParams({'a': '${part.totalThrows}', 'b': '$share'}) +
                (seconds > 0 ? ' · ⏱ ${_fmt(seconds)}' : '') +
                (hitThrows > 0 ? ' · ${'liveTraining.aciertos'.trParams({'a': '${(_partHits(part) * 100 / hitThrows).round()}'})}' : ''),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
          children: [
            if (exercises.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s8),
                child: Text('trainingSessionDetail.sinEjercicios'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
              )
            else
              for (var i = 0; i < exercises.length; i++) ...[
                if (i > 0) Divider(height: 1, color: AppColors.border),
                _exerciseRow(exercises[i], color, progress: _showProgress(session)),
              ],
            const SizedBox(height: AppSpace.s4),
          ],
        ),
      ),
    );
  }

  Widget _exerciseRow(SessionExercise e, Color color, {required bool progress}) {
    final pct = e.hitThrows > 0 ? (e.hits * 100 / e.hitThrows).round() : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 46,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Text(e.code.isEmpty ? '•' : e.code,
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: color)),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.name, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600)),
            if (targetLabel(e.setup) case final where?)
              Text(where, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            if (e.goalLabel != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Symbols.flag_rounded, size: 12, color: AppColors.success),
                  const SizedBox(width: AppSpace.s2),
                  Text(e.goalLabel!,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.success, fontWeight: FontWeight.w700)),
                ]),
              ),
            if (!e.setup.isEmpty) ...[
              const SizedBox(height: AppSpace.s2),
              SectionSetupChips(setup: e.setup, throws: e.throws),
            ],
            if (progress) ...[
              const SizedBox(height: AppSpace.s6),
              Row(children: [
                for (var i = 0; i < e.sets.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.s2),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                        color: e.isDone(e.sets[i])
                            ? color
                            : e.isSkipped(e.sets[i])
                                ? AppColors.error.withValues(alpha: 0.30)
                                : AppColors.surfaceVariant,
                      ),
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: AppSpace.s4),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${e.doneSets}/${e.setCount} ${e.setCount == 1 ? 'tanda' : 'tandas'}'),
                  if (pct != null) ...[
                    const TextSpan(text: ' · '),
                    TextSpan(text: '${e.hits}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                    TextSpan(text: e.isOpenGoal ? 'trainingSessionDetail.aciertosLanzamientos'.trParams({'a': '${e.hitThrows}', 'b': '$pct'}) : 'trainingSessionDetail.aciertos'.trParams({'a': '$pct'})),
                  ],
                  if (e.goalLabel != null && e.doneSets > 0)
                    TextSpan(
                      text: e.isOpenGoal
                          ? (e.setsOnGoal > 0 ? 'td.metaLograda'.tr : 'trainingSessionDetail.sinLograrMeta'.tr)
                          : 'trainingSessionDetail.meta'.trParams({'a': '${e.setsOnGoal}', 'b': '${e.doneSets}'}),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: e.setsOnGoal == e.doneSets ? AppColors.success : AppColors.warning),
                    ),
                ]),
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            ],
          ]),
        ),
        const SizedBox(width: AppSpace.s8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${e.throws}', style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800)),
          Text(e.isOpenGoal ? 'trainingSessionDetail.volumenAbierto'.tr : e.setCount > 1 ? e.splitLabel : 'teamTrainingSettings.sinDividir'.tr,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }

  /// Bloque teórico: el cuestionario del reglamento.
  Widget _theoryCard(SessionPart part) {
    final color = AppColors.chart4;
    return MacroCard(
      accent: color,
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s6, AppSpace.s8),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Icon(Symbols.menu_book_rounded, color: color, size: 19),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(part.name ?? 'trainingPlayer.bloqueTeorico'.tr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
            Text('trainingSessionDetail.cuestionarioReglamento'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        PopupMenuButton<String>(
          tooltip: 'trainingSessionDetail.opcionesBloque'.tr,
          icon: Icon(Symbols.more_vert_rounded, size: 20, color: AppColors.iconMuted),
          onSelected: (v) {
            if (v == 'rename') _renameBlock(part);
            if (v == 'delete') _deleteBlock(part);
            if (v == 'results' && part.quizId != null) {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => QuizResultsScreen(quizId: part.quizId!, title: part.name ?? 'trainingSessionDetail.cuestionario'.tr)));
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'results', child: Text('trainingSessionDetail.verResultadosCuestionario'.tr)),
            PopupMenuItem(value: 'rename', child: Text('trainingSessionDetail.renombrarBloque'.tr)),
            PopupMenuItem(
                value: 'delete', child: Text('trainingSessionDetail.eliminarBloque'.tr, style: TextStyle(color: AppColors.error))),
          ],
        ),
      ]),
    );
  }

  // ── Reporte del atleta: aciertos, retroalimentación y ubicación ──

  static int _hitsThrows(TrainingSession s) => s.parts.fold(0, (a, p) => a + _partHitsThrows(p));
  static int _hits(TrainingSession s) => s.parts.fold(0, (a, p) => a + _partHits(p));
  static int _partHits(SessionPart p) => p.sections.where((x) => x.hits != null).fold(0, (a, x) => a + x.hits!);
  static int _partHitsThrows(SessionPart p) =>
      p.sections.where((x) => x.hits != null).fold(0, (a, x) => a + x.numberOfThrows);
  static int _partSeconds(SessionPart p) => p.sections.fold(0, (a, x) => a + (x.durationSeconds ?? 0));

  static String _fmt(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  Widget _buildAthleteReport(TrainingSession session) {
    final ht = _hitsThrows(session);
    final rpe = session.athleteRpe;
    final sat = session.athleteSatisfaction;
    const faces = ['😣', '😕', '😐', '🙂', '🤩'];
    final feelings = ['tp.mal'.tr, 'tp.regular'.tr, 'tp.normal'.tr, 'tp.bien'.tr, 'tp.excelente'.tr];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          if (session.startFatigueRpe != null)
            _infoChip(
                Symbols.battery_charging_full_rounded,
                'trainingSessionDetail.fatigaLlegar10'.trParams({'a': '${session.startFatigueRpe}'}),
                session.startFatigueRpe! >= 7
                    ? AppColors.error
                    : (session.startFatigueRpe! >= 4 ? AppColors.warning : AppColors.success)),
          if (ht > 0)
            _infoChip(Symbols.gps_fixed_rounded,
                'td.aciertosPct'.trParams({'a': '${_hits(session)}/$ht', 'b': '${(_hits(session) * 100 / ht).round()}'}), AppColors.success),
          if (rpe != null)
            _infoChip(Symbols.fitness_center_rounded, 'lw.esfuerzo'.trParams({'a': '$rpe'}),
                rpe >= 8 ? AppColors.error : (rpe >= 6 ? AppColors.warning : AppColors.success)),
          if (sat != null && sat >= 1 && sat <= 5)
            _infoChip(Symbols.mood_rounded, '${faces[sat - 1]} ${feelings[sat - 1]}', AppColors.primary),
          if (session.startDistanceMeters != null)
            _infoChip(Symbols.location_on_rounded,
                'trainingSessionDetail.inicioMEscenario'.trParams({'a': '${session.startDistanceMeters!.round()}'}), AppColors.chart3),
        ]),
        // RPE y foto de cada bloque.
        if (session.startTime != null ||
            session.parts.any((p) => p.athleteRpe != null || p.photoEvidence != null || p.coachRated)) ...[
          const SizedBox(height: AppSpace.s12),
          Text('trainingSessionDetail.cadaBloqueLoReporto'.tr,
              style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: AppSpace.s8),
          for (final part in [...session.parts]..sort((a, b) => a.order.compareTo(b.order)))
            if (part.quizId == null || part.athleteRpe != null || part.photoEvidence != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  if (part.photoEvidence != null)
                    GestureDetector(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => Dialog(
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                          child: AppImage(
                            source: part.photoEvidence!,
                            width: 520,
                            height: 520,
                            fit: BoxFit.contain,
                            fallback: const SizedBox(
                                height: 200, child: Center(child: Icon(Symbols.broken_image_rounded))),
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: AppImage(
                          source: part.photoEvidence!,
                          semanticLabel: 'liveTraining.verFotoEvidencia'.tr,
                          width: 56,
                          height: 56,
                          fallback: Container(
                            width: 56,
                            height: 56,
                            color: AppColors.background,
                            child: Icon(Symbols.broken_image_rounded, color: AppColors.iconMuted),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
                      child: Icon(Symbols.view_agenda_rounded, color: AppColors.iconMuted),
                    ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text(part.name ?? 'trainingSessionDetail.bloque'.trParams({'a': '${part.order}'}),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                  ),
                  if (part.athleteRpe != null)
                    _infoChip(Symbols.fitness_center_rounded, 'RPE ${part.athleteRpe}/10',
                        part.athleteRpe! >= 8 ? AppColors.error : (part.athleteRpe! >= 6 ? AppColors.warning : AppColors.success)),
                  if (part.quizId == null && session.startTime != null)
                    IconButton(
                      tooltip: part.coachRated ? 'liveTraining.editarTuCalificacion'.tr : 'liveTraining.calificarBloque'.tr,
                      onPressed: () => _rateBlock(part),
                      icon: Icon(part.coachRated ? Symbols.star_rounded : Symbols.star_rounded, fill: part.coachRated ? 1 : 0,
                          color: part.coachRated ? AppColors.rating : AppColors.primary),
                    ),
                ]),
                if (part.coachRated || part.athleteScore != null) ...[
                  const SizedBox(height: AppSpace.s6),
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s64),
                    child: RatingCompare(
                      athleteRpe: part.athleteRpe,
                      coachRpe: part.coachRpe,
                      athleteScore: part.athleteScore,
                      coachScore: part.coachScore,
                    ),
                  ),
                ],
                if (part.coachNote != null)
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s64, top: AppSpace.s4),
                    child: Text('liveTraining.tuNota'.trParams({'a': '${part.coachNote}'}),
                        style: TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
                  ),
                ]),
              ),
        ],
        if ((session.athleteFeedback ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpace.s12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Text('“${session.athleteFeedback}”',
                style: AppTextStyles.bodyMedium.copyWith(fontStyle: FontStyle.italic)),
          ),
        ],
      ]),
    );
  }

  // ── Bloques: crear, renombrar y eliminar ──────────────────────────

  Future<String?> _askBlockName({String initial = '', required String title}) async {
    final ctrl = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 80,
            decoration: InputDecoration(
              labelText: 'microPlanner.nombreBloque'.tr,
              hintText: 'trainingSessionDetail.ejPrecisionJackCalentamiento'.tr,
              border: OutlineInputBorder(),
            ),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          const SizedBox(height: AppSpace.s4),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (final s in ['bankExerciseForm.propulsion'.tr, 'SAREMAS+', '2x1', 'trainingSessionDetail.escenariosJuego'.tr, 'td.calentamiento'.tr, 'trainingSessionDetail.vueltaCalma'.tr])
              ActionChip(label: Text(s, style: const TextStyle(fontSize: AppType.label)), onPressed: () => ctrl.text = s),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text('comun.guardar'.tr)),
        ],
      ),
    );
    ctrl.dispose();
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  void _showResult(RulesResult<bool> r, String ok) {
    ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(r.ok ? ok : r.error!, type: NoticeType.fromColor(r.ok ? AppColors.success : AppColors.error)));
    if (r.ok) context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
  }

  /// Agrega un bloque teórico con un cuestionario del reglamento.
  Future<void> _addTheoryBlock(TrainingSession session) async {
    final id = session.trainingSessionId;
    if (id == null) return;
    if (!FeatureGate.check(context, FeatureKeys.coachTheory)) return;
    final quiz = await Navigator.of(context).push<QuizSummary>(
      MaterialPageRoute(builder: (_) => const QuizzesScreen(pickMode: true)),
    );
    if (quiz == null || !mounted) return;
    final r = await TheoryService.instance.attachToSession(id, quiz.id);
    if (!mounted) return;
    _showResult(RulesResult(data: r.ok ? true : null, error: r.error), 'trainingSessionDetail.bloqueTeoricoAgregado'.trParams({'a': '${quiz.title}'}));
  }

  Future<void> _renameBlock(SessionPart part) async {
    final id = part.sessionPartId;
    if (id == null) return;
    final name = await _askBlockName(initial: part.name ?? '', title: 'trainingSessionDetail.renombrarBloque'.tr);
    if (name == null || !mounted) return;
    final r = await TrainingRulesService.instance.updateBlock(id, name: name);
    if (mounted) _showResult(r, 'td.renombrado'.tr);
  }

  Future<void> _deleteBlock(SessionPart part) async {
    final id = part.sessionPartId;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('trainingSessionDetail.eliminarBloque'.tr),
        content: Text('td.seEliminara'.trParams({'a': part.name ?? 'td.elBloque'.tr, 'b': '${part.sections.length}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: Text('privacySecurity.eliminar'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await TrainingRulesService.instance.deleteBlock(id);
    if (mounted) _showResult(r, 'td.eliminado'.tr);
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: AppSpace.s8),
        Text(
          title,
          style: AppTextStyles.titleMedium.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _infoChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpace.s4),
          Text(
            text,
            style: TextStyle(
                fontSize: AppType.label, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  // ── Acciones ─────────────────────────────────────────────────────

  void _handleMenuAction(String action) {
    final provider = context.read<TrainingSessionProvider>();
    final session = provider.currentSession;
    if (session == null) return;

    switch (action) {
      case 'edit':
        if (_isScheduled(session)) {
          _editInPlanner(session);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(
              'trainingSessionDetail.sesionYaEmpezoNo2'.tr, type: NoticeType.warning));
        }
        break;
      case 'copy':
        showSessionScheduleSheet(context, session.trainingSessionId!, SessionScheduleMode.copy);
        break;
      case 'move':
        if (!_isScheduled(session)) {
          ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(
              'trainingSessionDetail.sesionYaEmpezoNo3'.tr, type: NoticeType.warning));
          break;
        }
        showSessionScheduleSheet(context, session.trainingSessionId!, SessionScheduleMode.move).then((moved) {
          if (moved && mounted) provider.loadFullSession(session.trainingSessionId!);
        });
        break;
      case 'delete':
        _confirmDeleteSession(session, provider);
        break;
    }
  }

  Future<void> _changeStatus(
      String sessionId, String newStatus, TrainingSessionProvider provider) async {
    final error = await provider.updateSessionStatus(sessionId, newStatus);
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(error, type: NoticeType.error),
      );
    }
  }

  void _confirmDeleteSession(
      TrainingSession session, TrainingSessionProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('trainingSessionDetail.eliminarSesion'.tr),
        content: Text(
            'trainingSessionDetail.estasSeguroDeseasEliminar'.tr),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('comun.cancelar'.tr),
          ),
          AppButton.danger(onPressed: () async {
              Navigator.of(ctx).pop();
              final success =
                  await provider.deleteSession(session.trainingSessionId!);
              if (!mounted) return;
              if (success) {
                Navigator.of(context).pop(); // Volver a la lista
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  AppNotice.snackBar('trainingSessionDetail.errorEliminarSesion'.tr, type: NoticeType.error),
                );
              }
            }, expand: true, child: Text('privacySecurity.eliminar'.tr)),
        ],
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────

  Color _statusColor(String? status) {
    switch (status) {
      case 'Programada':
        return AppColors.chart5;
      case 'EnProceso':
        return AppColors.chart6;
      case 'Terminada':
        return AppColors.chart2;
      case 'Finalizada':
        return AppColors.success;
      case 'Cancelada':
        return AppColors.error;
      default:
        return AppColors.iconMuted;
    }
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
