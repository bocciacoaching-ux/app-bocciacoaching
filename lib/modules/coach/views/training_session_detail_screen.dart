import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/routes/app_routes.dart';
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

import '../../../shared/widgets/app_notice.dart';
import '../../../core/features/feature_keys.dart';
import '../../../shared/widgets/feature_lock.dart';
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
        backgroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.neutral3),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Detalle de la sesión',
          style: AppTextStyles.titleLarge.copyWith(fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.neutral5),
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined,
                        size: 18, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Editar sesión'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline,
                        size: 18, color: AppColors.error),
                    SizedBox(width: 8),
                    Text('Eliminar', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Consumer<TrainingSessionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          final session = provider.currentSession;
          if (session == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      size: 48, color: AppColors.neutral5),
                  const SizedBox(height: 16),
                  Text(
                    provider.errorMessage ?? 'Sesión no encontrada',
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
      helpText: 'Hora de la sesión',
      cancelText: session.scheduledTime == null ? 'Cancelar' : 'Quitar hora',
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.speed_rounded, size: 20, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Intensidad de la sesión', style: AppTextStyles.titleMedium.copyWith(fontSize: 15))),
          if (editable)
            TextButton.icon(
              onPressed: () async {
                final ok = await showPlannedRpeSheet(context, sessionId: widget.sessionId, current: session.plannedRpe);
                if (ok && mounted) await context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
              },
              icon: Icon(session.plannedRpe == null ? Icons.add_rounded : Icons.edit_outlined, size: 18),
              label: Text(session.plannedRpe == null ? 'Indicar' : 'Cambiar'),
            ),
        ]),
        const SizedBox(height: 10),
        IntensityVs(planned: session.plannedRpe, athlete: session.athleteRpe),
        if (editable && session.plannedRpe == null) ...[
          const SizedBox(height: 8),
          const Text('Indica qué tan dura esperas que sea antes de que el atleta entrene; al terminar la compararemos con su RPE.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ] else if (!editable && session.plannedRpe == null) ...[
          const SizedBox(height: 8),
          const Text('No se indicó la intensidad esperada antes de iniciar, así que esta sesión no cuenta en la calibración.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
      partName: part.name ?? 'Bloque ${part.order}',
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
        padding: const EdgeInsets.only(bottom: 16),
        child: Material(
          color: AppColors.successBg,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => LiveTrainingScreen(sessionId: widget.sessionId),
            )),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                LivePulse(size: 8),
                SizedBox(width: 8),
                Expanded(
                  child: Text('El atleta está entrenando ahora',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                Text('Ver en vivo', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.success)),
                Icon(Icons.chevron_right_rounded, color: AppColors.success),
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
              padding: const EdgeInsets.fromLTRB(20, 20, 10, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _summaryChildren(session, provider, paired: false),
              ),
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1, color: AppColors.neutral8),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 20, 24),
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
        padding: EdgeInsets.all(w >= _pairBreakpoint ? 20 : 16),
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
            const SizedBox(width: 16),
            Expanded(child: _buildThrowsSummary(session)),
          ]),
        )
      else ...[
        _buildSessionHeader(session),
        const SizedBox(height: 16),
        _buildThrowsSummary(session),
      ],
      const SizedBox(height: 16),
      _buildIntensityCard(session),
      const SizedBox(height: 16),
      _buildStatusSection(session, provider),
      const SizedBox(height: 20),
      if (_hasAthleteReport(session)) ...[
        _sectionTitle('Lo que reportó el atleta', Icons.forum_outlined),
        const SizedBox(height: 8),
        _buildAthleteReport(session),
        const SizedBox(height: 20),
      ],
      if (session.photoEvidences.isNotEmpty) ...[
        _sectionTitle('Evidencias Fotográficas', Icons.photo_library_outlined),
        const SizedBox(height: 8),
        _buildPhotoEvidences(session),
        const SizedBox(height: 20),
      ],
    ];
  }

  /// Bloques de la sesión con su botón para agregar.
  List<Widget> _blocksChildren(TrainingSession session) {
    return [
          Row(children: [
            Expanded(child: _sectionTitle('Bloques de la sesión', Icons.view_agenda_outlined)),
            PopupMenuButton<String>(
              tooltip: 'Agregar bloque',
              onSelected: (v) => v == 'theory' ? _addTheoryBlock(session) : _addBlock(session),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'practice',
                  child: ListTile(dense: true, leading: Icon(Icons.sports_handball_rounded), title: Text('Bloque práctico')),
                ),
                PopupMenuItem(
                  value: 'theory',
                  child: ListTile(
                      dense: true,
                      leading: Icon(Icons.menu_book_rounded, color: AppColors.accent4),
                      title: Text('Bloque teórico (cuestionario)')),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.add_rounded, size: 18, color: AppColors.primary),
                  SizedBox(width: 4),
                  Text('Agregar bloque', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          ...session.parts
              .asMap()
              .entries
              .map((entry) => _buildPartCard(entry.value, entry.key)),
          if (session.parts.isEmpty) _buildEmptyParts(),
          const SizedBox(height: 24),
    ];
  }

  // ── Header de la sesión ──────────────────────────────────────────

  Widget _buildSessionHeader(TrainingSession session) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.fitness_center,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.dayOfWeek ?? 'Sin día asignado',
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Duración: ${session.duration} minutos',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Hora programada (un atleta puede tener varias sesiones el mismo día).
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _isFinished(session) ? null : () => _editTime(session),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.schedule_rounded, size: 15, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Text(
                          session.scheduledTime == null ? 'Sin hora · asignar' : 'Hora: ${session.scheduledTime}',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                        if (!_isFinished(session)) ...[
                          const SizedBox(width: 2),
                          const Icon(Icons.edit_outlined, size: 13, color: AppColors.primary),
                        ],
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (session.startTime != null || session.endTime != null) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.neutral8),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if (session.startTime != null)
                  _infoChip(
                    Icons.play_arrow_outlined,
                    'Inicio: ${_formatDateTime(session.startTime!)}',
                    AppColors.success,
                  ),
                if (session.endTime != null)
                  _infoChip(
                    Icons.stop_outlined,
                    'Fin: ${_formatDateTime(session.endTime!)}',
                    AppColors.error,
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_baseball_outlined,
                  size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Lanzamientos',
                style: AppTextStyles.titleMedium.copyWith(fontSize: 15),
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
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: AppColors.neutral8,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress >= 1.0 ? AppColors.success : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _throwStat('Asignados', '$assigned', AppColors.primary),
              _throwStat('Máximo', '$max', AppColors.accent5),
              _throwStat(
                'Restantes',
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
            fontSize: 20,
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flag_outlined,
                  size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Estado de la Sesión',
                style: AppTextStyles.titleMedium.copyWith(fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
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
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? color.withValues(alpha: 0.15)
                        : AppColors.neutral9,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? color : AppColors.neutral7,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Text(
                    status.label,
                    style: TextStyle(
                      fontSize: 13,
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
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final url = session.photoEvidences[index];
          return ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 120,
              height: 120,
              color: AppColors.neutral8,
              // Evidencia como URL o base64.
              child: AppImage(
                source: url,
                width: 120,
                height: 120,
                fallback: const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.neutral5,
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
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Center(
        child: Column(
          children: [
            const Icon(Icons.view_agenda_outlined,
                size: 40, color: AppColors.neutral6),
            const SizedBox(height: 8),
            Text(
              'Sin partes registradas',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPartCard(SessionPart part, int index) {
    final partType = _resolvePartType(part.name);
    final color = _partColor(index);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(part.quizId != null ? Icons.menu_book_rounded : _partIcon(index), color: color, size: 20),
          ),
          title: Text(
            partType ?? part.name ?? 'Parte ${index + 1}',
            style: AppTextStyles.titleMedium.copyWith(fontSize: 15),
          ),
          subtitle: Text(
            '${part.sections.length} secciones · ${part.totalThrows} lanzamientos'
            '${_partSeconds(part) > 0 ? ' · ⏱ ${_fmt(_partSeconds(part))}' : ''}'
            '${_partHitsThrows(part) > 0 ? ' · ${(_partHits(part) * 100 / _partHitsThrows(part)).round()} % aciertos' : ''}',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (part.quizId == null)
                IconButton(
                  icon: Icon(Icons.add_circle_outline, color: color, size: 22),
                  tooltip: 'Agregar sección',
                  onPressed: () =>
                      _showAddSectionDialog(part.sessionPartId!, part.name),
                ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                tooltip: 'Opciones del bloque',
                icon: const Icon(Icons.more_vert, size: 20, color: AppColors.neutral5),
                onSelected: (v) {
                  if (v == 'rename') _renameBlock(part);
                  if (v == 'delete') _deleteBlock(part);
                  if (v == 'results' && part.quizId != null) {
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => QuizResultsScreen(quizId: part.quizId!, title: part.name ?? 'Cuestionario')));
                  }
                },
                itemBuilder: (_) => [
                  if (part.quizId != null)
                    const PopupMenuItem(value: 'results', child: Text('Ver resultados del cuestionario')),
                  const PopupMenuItem(value: 'rename', child: Text('Renombrar bloque')),
                  PopupMenuItem(
                      value: 'delete', child: Text('Eliminar bloque', style: TextStyle(color: AppColors.error))),
                ],
              ),
            ],
          ),
          children: [
            if (part.sections.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Sin secciones aún. Toca + para agregar.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              )
            else
              ...part.sections.asMap().entries.map(
                  (entry) => _buildSectionTile(entry.value, entry.key, color)),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTile(SessionSection section, int index, Color partColor) {
    final statusColor = _statusColor(section.status);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _quickEditSection(section),
      child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutral9,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 32,
                decoration: BoxDecoration(
                  color: partColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.name ?? 'Sección ${index + 1}',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sports_baseball,
                                size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              '${section.numberOfThrows} lanzamientos',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              section.isOwnDiagonal
                                  ? Icons.person
                                  : Icons.person_outline,
                              size: 13,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              targetLabel(section.isOwnDiagonal, section.setup),
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        if (section.hits != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.gps_fixed_rounded, size: 13, color: AppColors.success),
                              const SizedBox(width: 4),
                              Text(
                                '${section.hits}/${section.numberOfThrows} aciertos'
                                '${section.numberOfThrows > 0 ? ' (${(section.hits! * 100 / section.numberOfThrows).round()} %)' : ''}',
                                style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.success, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        if ((section.durationSeconds ?? 0) > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.timer_outlined, size: 13, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Text(_fmt(section.durationSeconds!),
                                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (section.status != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    section.status!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_vert,
                    size: 18, color: AppColors.neutral5),
                onSelected: (value) {
                  if (value == 'quick') {
                    _quickEditSection(section);
                  } else if (value == 'edit') {
                    _showEditSectionDialog(section);
                  } else if (value == 'delete') {
                    _confirmDeleteSection(section);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'quick',
                    child: Row(
                      children: [
                        Icon(Icons.bolt_rounded,
                            size: 16, color: AppColors.primary),
                        SizedBox(width: 8),
                        Text('Editar rápido'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined,
                            size: 16, color: AppColors.primary),
                        SizedBox(width: 8),
                        Text('Editar todo'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline,
                            size: 16, color: AppColors.error),
                        SizedBox(width: 8),
                        Text('Eliminar',
                            style: TextStyle(color: AppColors.error)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!section.setup.isEmpty) ...[
            const SizedBox(height: 8),
            SectionSetupChips(setup: section.setup, throws: section.numberOfThrows),
          ],
          if (section.observation != null &&
              section.observation!.isNotEmpty &&
              !_autoObservations.contains(section.observation)) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                section.observation!,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
    );
  }

  // ── Section Title helper ─────────────────────────────────────────

  // ── Edición rápida de una tanda ───────────────────────────────────

  static const _autoObservations = {'Diagonal propia', 'Con oponente', 'Con oponente a 3 m'};

  Future<void> _quickEditSection(SessionSection section) async {
    var throws = section.numberOfThrows;
    var own = section.isOwnDiagonal;
    var setup = section.setup;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        Future<void> save() async {
          setSheet(() => saving = true);
          // La observación automática sigue a la elección oponente / diagonal propia.
          final obs = section.observation == null || _autoObservations.contains(section.observation)
              ? (own ? 'Diagonal propia' : 'Con oponente')
              : section.observation;
          final updated = await context.read<TrainingSessionProvider>().updateSection(
                section.copyWith(numberOfThrows: throws, isOwnDiagonal: own, setup: setup, observation: obs),
              );
          if (!ctx.mounted) return;
          setSheet(() => saving = false);
          if (updated == null) {
            ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar('No se pudo guardar la tanda.', type: NoticeType.error));
            return;
          }
          Navigator.pop(ctx);
        }

        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  Text(section.name ?? 'Tanda', style: AppTextStyles.titleMedium.copyWith(fontSize: 17)),
                  const SizedBox(height: 4),
                  Text(targetLabel(own, setup),
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: 16),
                  Row(children: [
                    const Icon(Icons.sports_baseball_outlined, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Lanzamientos', style: TextStyle(fontWeight: FontWeight.w700))),
                    IconButton.filledTonal(
                      onPressed: throws > 1 ? () => setSheet(() => throws--) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text('$throws',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => setSheet(() => throws++),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  const Text('¿Contra quién se trabaja?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 8),
                  TargetModeSelector(ownDiagonal: own, onChanged: (v) => setSheet(() => own = v)),
                  const SizedBox(height: 18),
                  SectionSetupEditor(
                    value: setup,
                    throws: throws,
                    onChanged: (v) => setSheet(() => setup = v),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: saving ? null : save,
                      icon: saving
                          ? const SizedBox(
                              width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_outlined),
                      label: const Text('Guardar tanda', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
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
    const feelings = ['Mal', 'Regular', 'Normal', 'Bien', 'Excelente'];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (session.startFatigueRpe != null)
            _infoChip(
                Icons.battery_charging_full_rounded,
                'Fatiga al llegar ${session.startFatigueRpe}/10',
                session.startFatigueRpe! >= 7
                    ? AppColors.error
                    : (session.startFatigueRpe! >= 4 ? AppColors.warning : AppColors.success)),
          if (ht > 0)
            _infoChip(Icons.gps_fixed_rounded,
                '${_hits(session)}/$ht aciertos · ${(_hits(session) * 100 / ht).round()} %', AppColors.success),
          if (rpe != null)
            _infoChip(Icons.fitness_center_rounded, 'Esfuerzo $rpe/10',
                rpe >= 8 ? AppColors.error : (rpe >= 6 ? AppColors.warning : AppColors.success)),
          if (sat != null && sat >= 1 && sat <= 5)
            _infoChip(Icons.mood_rounded, '${faces[sat - 1]} ${feelings[sat - 1]}', AppColors.primary),
          if (session.startDistanceMeters != null)
            _infoChip(Icons.location_on_outlined,
                'Inició a ${session.startDistanceMeters!.round()} m del escenario', AppColors.accent6),
        ]),
        // RPE y foto de cada bloque.
        if (session.startTime != null ||
            session.parts.any((p) => p.athleteRpe != null || p.photoEvidence != null || p.coachRated)) ...[
          const SizedBox(height: 14),
          const Text('Cada bloque: lo que reportó el atleta y tu calificación',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          for (final part in [...session.parts]..sort((a, b) => a.order.compareTo(b.order)))
            if (part.quizId == null || part.athleteRpe != null || part.photoEvidence != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  if (part.photoEvidence != null)
                    GestureDetector(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => Dialog(
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: AppImage(
                            source: part.photoEvidence!,
                            width: 520,
                            height: 520,
                            fit: BoxFit.contain,
                            fallback: const SizedBox(
                                height: 200, child: Center(child: Icon(Icons.broken_image_outlined))),
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppImage(
                          source: part.photoEvidence!,
                          width: 56,
                          height: 56,
                          fallback: Container(
                            width: 56,
                            height: 56,
                            color: AppColors.neutral9,
                            child: const Icon(Icons.broken_image_outlined, color: AppColors.neutral5),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: AppColors.neutral9, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.view_agenda_outlined, color: AppColors.neutral5),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(part.name ?? 'Bloque ${part.order}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  ),
                  if (part.athleteRpe != null)
                    _infoChip(Icons.fitness_center_rounded, 'RPE ${part.athleteRpe}/10',
                        part.athleteRpe! >= 8 ? AppColors.error : (part.athleteRpe! >= 6 ? AppColors.warning : AppColors.success)),
                  if (part.quizId == null && session.startTime != null)
                    IconButton(
                      tooltip: part.coachRated ? 'Editar tu calificación' : 'Calificar bloque',
                      onPressed: () => _rateBlock(part),
                      icon: Icon(part.coachRated ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: part.coachRated ? AppColors.warning : AppColors.primary),
                    ),
                ]),
                if (part.coachRated || part.athleteScore != null) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 68),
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
                    padding: const EdgeInsets.only(left: 68, top: 4),
                    child: Text('Tu nota: ${part.coachNote}',
                        style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
                  ),
                ]),
              ),
        ],
        if ((session.athleteFeedback ?? '').isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.neutral9, borderRadius: BorderRadius.circular(10)),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Nombre del bloque',
              hintText: 'Ej.: Precisión al jack, Calentamiento técnico…',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in const ['Propulsión', 'SAREMAS+', '2x1', 'Escenarios de juego', 'Calentamiento', 'Vuelta a la calma'])
              ActionChip(label: Text(s, style: const TextStyle(fontSize: 12)), onPressed: () => ctrl.text = s),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Guardar')),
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

  Future<void> _addBlock(TrainingSession session) async {
    final id = session.trainingSessionId;
    if (id == null) return;
    final name = await _askBlockName(title: 'Nuevo bloque');
    if (name == null || !mounted) return;
    final r = await TrainingRulesService.instance.addBlock(id, name);
    if (mounted) _showResult(r, 'Bloque "$name" creado. Agrégale tandas con +.');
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
    _showResult(RulesResult(data: r.ok ? true : null, error: r.error), 'Bloque teórico agregado: ${quiz.title}');
  }

  Future<void> _renameBlock(SessionPart part) async {
    final id = part.sessionPartId;
    if (id == null) return;
    final name = await _askBlockName(initial: part.name ?? '', title: 'Renombrar bloque');
    if (name == null || !mounted) return;
    final r = await TrainingRulesService.instance.updateBlock(id, name: name);
    if (mounted) _showResult(r, 'Bloque renombrado');
  }

  Future<void> _deleteBlock(SessionPart part) async {
    final id = part.sessionPartId;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar bloque'),
        content: Text('Se eliminará "${part.name ?? 'el bloque'}" con sus ${part.sections.length} tandas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await TrainingRulesService.instance.deleteBlock(id);
    if (mounted) _showResult(r, 'Bloque eliminado');
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: color),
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
        Navigator.of(context).pushNamed(
          AppRoutes.trainingSessionForm,
          arguments: {
            'session': session,
            'microcycleId': session.microcycleId,
          },
        ).then((_) {
          provider.loadFullSession(widget.sessionId);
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Eliminar sesión'),
        content: const Text(
            '¿Estás seguro de que deseas eliminar esta sesión de entrenamiento?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final success =
                  await provider.deleteSession(session.trainingSessionId!);
              if (!mounted) return;
              if (success) {
                Navigator.of(context).pop(); // Volver a la lista
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  AppNotice.snackBar('Error al eliminar la sesión', type: NoticeType.error),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  // ── Sección: navegación para agregar/editar/eliminar ──────────────

  void _showAddSectionDialog(String sessionPartId, String? partName) async {
    final result = await Navigator.of(context).pushNamed(
      AppRoutes.sectionForm,
      arguments: {
        'sessionPartId': sessionPartId,
        'partName': partName,
      },
    );
    // Recargar la sesión si se guardó algo
    if (!mounted) return;
    if (result == true) {
      context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
    }
  }

  void _showEditSectionDialog(SessionSection section) async {
    final result = await Navigator.of(context).pushNamed(
      AppRoutes.sectionForm,
      arguments: {
        'sessionPartId': section.sessionPartId,
        'section': section,
      },
    );
    if (!mounted) return;
    if (result == true) {
      context.read<TrainingSessionProvider>().loadFullSession(widget.sessionId);
    }
  }

  void _confirmDeleteSection(SessionSection section) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Eliminar sección'),
        content: Text('¿Eliminar "${section.name ?? 'esta sección'}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final provider = context.read<TrainingSessionProvider>();
              await provider.deleteSection(section.sessionSectionId!);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────

  Color _statusColor(String? status) {
    switch (status) {
      case 'Programada':
        return AppColors.accent2;
      case 'EnProceso':
        return AppColors.accent3;
      case 'Terminada':
        return AppColors.accent5;
      case 'Finalizada':
        return AppColors.success;
      case 'Cancelada':
        return AppColors.error;
      default:
        return AppColors.neutral5;
    }
  }

  Color _partColor(int index) {
    const colors = [
      AppColors.primary,
      AppColors.accent5,
      AppColors.accent6,
      AppColors.accent4,
    ];
    return colors[index % colors.length];
  }

  IconData _partIcon(int index) {
    const icons = [
      Icons.rocket_launch_outlined, // Propulsión
      Icons.sports_outlined, // Saremas
      Icons.group_outlined, // 2x1
      Icons.stadium_outlined, // Escenarios de juego
    ];
    return icons[index % icons.length];
  }

  String? _resolvePartType(String? name) {
    if (name == null) return null;
    for (final type in SessionPartType.values) {
      if (type.label.toLowerCase() == name.toLowerCase()) return type.label;
    }
    return name;
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
